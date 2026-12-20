"""Backend-owned OCR/QR/selfie worker.

Two modes:
* one-shot (legacy): a single JSON request on stdin, one JSON response on stdout;
* ``--serve``: a long-lived process that reads one JSON request per line. The
  backend keeps a small pool of these warm so OpenCV, Tesseract bindings and the
  UIDAI certificates are loaded once instead of on every verification.
"""

from __future__ import annotations

import base64
import binascii
import json
import sys
from io import BytesIO

from PIL import Image

MAX_REQUEST_BYTES = 44 * 1024 * 1024


def image(value: str) -> bytes:
    try:
        return base64.b64decode(value, validate=True)
    except (binascii.Error, ValueError) as exc:
        raise ValueError("Invalid image encoding.") from exc


def run(request: dict) -> dict:
    from verification import (VerificationError, compare_printed_with_qr,
                              decode_pan_qr, decode_pan_qr_from_scanned, decode_signed_qr,
                              local_ocr, match_live_selfie, match_live_selfie_photo,
                              read_bar_code)

    operation = request.get("operation")
    try:
        if operation == "ping":
            return {"pong": True}
        if operation == "ocr":
            return local_ocr(image(request["imageBase64"]), request.get("side", ""))
        if operation == "barCode":
            return read_bar_code(image(request["imageBase64"]))
        if operation == "aadhaarQr":
            qr = decode_signed_qr(image(request["imageBase64"]))
            mismatches = compare_printed_with_qr(
                request["printedData"], qr.data, request["maskedDocumentNumber"])
            with Image.open(BytesIO(qr.photo)) as photo:
                converted = BytesIO()
                photo.convert("RGB").save(converted, format="JPEG", quality=90)
                photo_base64 = base64.b64encode(converted.getvalue()).decode("ascii")
            return {"verified": True, "data": qr.data, "photoAvailable": True,
                    "photoBase64": photo_base64, "version": qr.version,
                    "certificate": qr.certificate_name, "mismatchFields": mismatches,
                    "printedMismatch": bool(mismatches), "rawText": qr.raw_text}
        if operation == "panQr":
            qr = decode_pan_qr(image(request["imageBase64"]))
            photo_base64 = base64.b64encode(qr.photo).decode("ascii") if qr.photo else ""
            return {"verified": bool(qr.signature_verified), "data": qr.data,
                    "photoAvailable": bool(qr.photo), "photoBase64": photo_base64,
                    "version": qr.version, "signatureVerified": bool(qr.signature_verified),
                    "rawText": qr.raw_text}
        if operation == "panQrText":
            qr = decode_pan_qr_from_scanned(request["qrText"].strip())
            photo_base64 = base64.b64encode(qr.photo).decode("ascii") if qr.photo else ""
            return {"verified": bool(qr.signature_verified), "data": qr.data,
                    "photoAvailable": bool(qr.photo), "photoBase64": photo_base64,
                    "version": qr.version, "signatureVerified": bool(qr.signature_verified),
                    "rawText": qr.raw_text}
        if operation == "selfie":
            qr = decode_signed_qr(image(request["qrImageBase64"]))
            frames = [image(frame) for frame in request["framesBase64"]]
            return match_live_selfie(qr, frames, request["expectedTurn"])
        if operation == "selfiePhoto":
            frames = [image(frame) for frame in request["framesBase64"]]
            return match_live_selfie_photo(image(request["photoBase64"]), frames,
                                           request["expectedTurn"])
        raise ValueError("Unsupported verification operation.")
    except (VerificationError, ValueError, KeyError, TypeError) as exc:
        reason = str(exc) if isinstance(exc, VerificationError) else "Invalid verification request."
        if operation == "ocr":
            return {"ocrText": "", "confidence": 0.0, "reason": reason}
        if operation == "barCode":
            return {"codeText": "", "reason": reason}
        if operation in ("aadhaarQr", "panQr", "panQrText"):
            return {"verified": False, "reason": reason}
        return {"matched": False, "livenessPassed": False, "reason": reason}


def serialize_result(result: dict) -> str:
    # ASCII-safe JSON survives Windows pipes configured with a legacy code page.
    # Java's JSON parser restores the original Hindi/English Unicode text.
    return json.dumps(result, ensure_ascii=True, separators=(",", ":"))


def _execute(request) -> dict:
    try:
        return run(request) if isinstance(request, dict) else {"error": "Invalid verification request."}
    except ModuleNotFoundError as exc:
        return {"error": f"Python module {exc.name} is missing. Install backend/verification/requirements.txt."}
    except ImportError:
        return {"error": "A Python verification dependency could not load. Check the backend Python installation."}
    except Exception as exc:
        return {"error": f"Backend verification worker failed: {type(exc).__name__}."}


def _write(result: dict) -> None:
    sys.stdout.write(serialize_result(result) + "\n")
    sys.stdout.flush()


def serve() -> None:
    _limit_opencv_threads()
    try:
        from verification import warmup
        warmup()
    except Exception:
        # A missing dependency is reported per request with a clear error.
        pass
    while True:
        line = sys.stdin.buffer.readline()
        if not line:
            break
        if not line.strip():
            continue
        if len(line) > MAX_REQUEST_BYTES:
            _write({"error": "Verification request exceeds the size limit."})
            continue
        try:
            request = json.loads(line)
        except (ValueError, UnicodeDecodeError):
            _write({"error": "Invalid verification request."})
            continue
        _write(_execute(request))


def _limit_opencv_threads() -> None:
    # Several worker processes may run at once; let each use one core instead of
    # each trying to take the whole machine.
    try:
        import cv2
        cv2.setNumThreads(1)
    except Exception:
        pass


def main() -> None:
    if "--serve" in sys.argv:
        serve()
        return
    _limit_opencv_threads()
    try:
        raw = sys.stdin.buffer.read(MAX_REQUEST_BYTES + 1)
        if len(raw) > MAX_REQUEST_BYTES:
            result = {"error": "Verification request exceeds the size limit."}
        else:
            result = _execute(json.loads(raw))
    except (ValueError, UnicodeDecodeError):
        result = {"error": "Invalid verification request."}
    _write(result)


if __name__ == "__main__":
    main()
