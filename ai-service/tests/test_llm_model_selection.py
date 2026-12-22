import os
import unittest
from unittest.mock import patch

from src.llm_router import _gemini_models_for_key, _groq_models_for_key, _unique_models


class Model:
    def __init__(self, *, name=None, model_id=None, supported_actions=None):
        self.name = name
        self.id = model_id
        self.supported_actions = supported_actions


class GeminiModels:
    def list(self):
        return [
            Model(name="models/gemini-3.8-flash", supported_actions=["generateContent"]),
            Model(name="models/gemini-2.5-flash", supported_actions=["generateContent"]),
            Model(name="models/not-for-generation", supported_actions=["embedContent"]),
        ]


class GeminiClient:
    models = GeminiModels()


class GroqModels:
    def list(self):
        return type("Response", (), {"data": [
            Model(model_id="openai/gpt-oss-20b"),
            Model(model_id="qwen/qwen3.8-27b"),
        ]})()


class GroqClient:
    models = GroqModels()


class ModelSelectionTests(unittest.TestCase):
    def test_unique_models_normalizes_prefix_and_deduplicates(self):
        self.assertEqual(
            _unique_models(("models/example", "example", "", "other")),
            ("example", "other"),
        )

    def _without_model_overrides(self):
        return patch.dict(os.environ, {"GEMINI_MODEL": "", "GROQ_MODEL": ""})

    def test_gemini_uses_only_models_available_to_the_key(self):
        with self._without_model_overrides():
            self.assertEqual(
                _gemini_models_for_key(GeminiClient()),
                ("gemini-3.8-flash", "gemini-2.5-flash"),
            )

    def test_groq_uses_only_models_available_to_the_key(self):
        with self._without_model_overrides():
            self.assertEqual(
                _groq_models_for_key(GroqClient()),
                ("openai/gpt-oss-20b", "qwen/qwen3.8-27b"),
            )

    def test_env_override_is_tried_before_default_preferences(self):
        with patch.dict(
            os.environ,
            {"GEMINI_MODEL": "gemini-2.5-flash", "GROQ_MODEL": "qwen/qwen3.8-27b"},
        ):
            self.assertEqual(
                _gemini_models_for_key(GeminiClient()),
                ("gemini-2.5-flash", "gemini-3.8-flash"),
            )
            self.assertEqual(
                _groq_models_for_key(GroqClient()),
                ("qwen/qwen3.8-27b", "openai/gpt-oss-20b"),
            )


if __name__ == "__main__":
    unittest.main()
