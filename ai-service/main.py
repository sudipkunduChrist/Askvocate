from __future__ import annotations

from contextlib import asynccontextmanager
from functools import lru_cache
import logging
import os
import threading

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from src.llm_router import provider_configuration
from src.legal_assistant import chat as legal_assistant_chat
from src.legal_assistant import provider_configuration as assistant_provider_configuration
from src.recommender import CASES_FILE, LAWYERS_FILE, RecommendationEngine


logger = logging.getLogger(__name__)

_ENGINE_LOCK = threading.Lock()
_ENGINE_READY = threading.Event()


@lru_cache(maxsize=1)
def _create_engine() -> RecommendationEngine:
    return RecommendationEngine()


def get_engine() -> RecommendationEngine:
    """Build the engine once. The lock prevents two requests from loading the
    ~470 MB embedding model at the same time."""
    with _ENGINE_LOCK:
        engine = _create_engine()
    _ENGINE_READY.set()
    return engine


def _warmup_enabled() -> bool:
    value = os.getenv("AI_WARMUP_ON_START", "true").strip().lower()
    return value not in {"0", "false", "no", "off"}


def _warm_up() -> None:
    try:
        logger.info("Preloading the recommendation engine. "
                    "The first run may download the embedding model once.")
        get_engine()
        logger.info("Recommendation engine is ready.")
    except Exception:
        logger.exception("AI warm-up failed; the first matching request will retry.")


@asynccontextmanager
async def lifespan(_: FastAPI):
    # Warm up in the background so the HTTP server starts immediately and the
    # health endpoint is available while the model loads.
    if _warmup_enabled():
        threading.Thread(target=_warm_up, name="ai-warmup", daemon=True).start()
    yield


app = FastAPI(
    title="Askvocate AI Matching API",
    version="1.1.0",
    lifespan=lifespan,
)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)


class RecommendationRequest(BaseModel):
    query: str = Field(min_length=8, max_length=2000)
    top_k: int = Field(default=10, ge=1, le=50)


class AssistantMessage(BaseModel):
    role: str = Field(pattern="^(user|assistant)$")
    content: str = Field(min_length=1, max_length=4000)


class LegalAssistantRequest(BaseModel):
    messages: list[AssistantMessage] = Field(min_length=1, max_length=20)


@app.get("/health")
def health() -> dict:
    missing = [str(path) for path in (CASES_FILE, LAWYERS_FILE) if not path.exists()]
    return {
        "status": "degraded" if missing else "ready",
        "missing_files": missing,
        "model_ready": _ENGINE_READY.is_set(),
        "llm_providers": provider_configuration(),
        "legal_assistant": assistant_provider_configuration(),
    }


@app.post("/legal-assistant/chat")
def legal_assistant(request: LegalAssistantRequest) -> dict:
    try:
        return legal_assistant_chat([message.model_dump() for message in request.messages])
    except TimeoutError as error:
        raise HTTPException(status_code=504, detail=str(error)) from error
    except RuntimeError as error:
        raise HTTPException(status_code=503, detail=str(error)) from error
    except ValueError:
        logger.warning("Legal assistant returned malformed structured output")
        return {
            "status": "gathering",
            "reply": "I couldn't format that response correctly. Your conversation is still available, so please send your last answer once more.",
            "follow_up_question": "Could you briefly restate your last answer?",
            "case_summary": "",
            "lawyer_matching_requested": False,
            "recommendation_query": "",
            "suggested_actions": [],
            "disclaimer": "This is general legal information, not legal advice.",
            "provider": "fallback",
        }
    except Exception as error:
        logger.exception("Legal assistant failed")
        raise HTTPException(status_code=500, detail="Legal assistant failed. Please try again.") from error


@app.post("/recommend")
def recommend(request: RecommendationRequest) -> dict:
    try:
        return get_engine().recommend(request.query, request.top_k)
    except FileNotFoundError as error:
        raise HTTPException(status_code=503, detail=str(error)) from error
    except Exception as error:
        logger.exception("Recommendation failed for query: %r", request.query)
        raise HTTPException(status_code=500, detail=f"Recommendation failed: {error}") from error


@app.get("/lawyers/{record_id}")
def lawyer_profile(record_id: str) -> dict:
    try:
        return get_engine().get_lawyer_profile(record_id)
    except KeyError as error:
        raise HTTPException(status_code=404, detail="Advocate not found") from error
    except FileNotFoundError as error:
        raise HTTPException(status_code=503, detail=str(error)) from error
