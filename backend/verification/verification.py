"""Local, fail-closed Aadhaar QR and face verification.

The QR payload layout and RSA signature follow UIDAI's Secure QR specification.
Only signed demographics leave this module; the QR photo stays in memory.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone
from io import BytesIO
from pathlib import Path
import base64
import os
import re
import threading
import time
import unicodedata
import zlib

import cv2
import numpy as np
from cryptography import x509
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec, padding
from cryptography.hazmat.primitives.asymmetric.utils import encode_dss_signature
from PIL import Image
import pytesseract
from pytesseract import Output


ROOT = Path(__file__).resolve().parent
CERTIFICATES = (
    ROOT / "certs/uidai_offline_publickey_2026.cer",
    ROOT / "certs/uidai_secure_qr_2018.cer",
)
YUNET_MODEL = ROOT / "models/face_detection_yunet_2023mar.onnx"
SFACE_MODEL = ROOT / "models/face_recognition_sface_2021dec.onnx"
PAD_MODEL = ROOT / "models/minifasnet_v2.onnx"
FACE_THRESHOLD = 0.363  # OpenCV Zoo SFace cosine baseline; calibrate on real QR photos.
PAD_THRESHOLD = 0.5  # MiniFASNet live-class probability; calibrate on real spoof samples.
PAD_CROP_SCALE = 2.7  # Matches the 2.7_80x80 training crop.
MIN_FACE_RATIO = 0.12
MIN_FACE_PIXELS = 80
MIN_BLUR_VARIANCE = 30.0
MIN_BRIGHTNESS = 40.0
MAX_BRIGHTNESS = 220.0
MAX_IMAGE_BYTES = 10 * 1024 * 1024
MAX_QR_BYTES = 128 * 1024
TESSDATA = ROOT / "tessdata"
# Downscale before OCR: a 12 MP phone photo adds no accuracy over ~2200 px but
# costs several times the memory and CPU.
MAX_OCR_DIMENSION = 2200
# Total time budget for optional extra OCR passes on one image.
OCR_PASS_BUDGET_SECONDS = 25.0


def _card_crop(image):
    """Find the largest card-shaped quadrilateral and perspective-warp it."""
    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    blur = cv2.GaussianBlur(gray, (5, 5), 0)
    edges = cv2.Canny(blur, 50, 150)
    contours, _ = cv2.findContours(edges, cv2.RETR_LIST, cv2.CHAIN_APPROX_SIMPLE)
    height, width = gray.shape
    best = None
    best_area = 0.0
    for contour in contours:
        perimeter = cv2.arcLength(contour, True)
        approx = cv2.approxPolyDP(contour, 0.02 * perimeter, True)
        if len(approx) != 4:
            continue
        area = cv2.contourArea(approx)
        if area < 0.15 * width * height:
            continue
        rect = cv2.minAreaRect(approx)
        rw, rh = rect[1]
        if rw == 0 or rh == 0:
            continue
        ratio = max(rw, rh) / min(rw, rh)
        if not 1.3 <= ratio <= 1.9:
            continue
        if area > best_area:
            best_area = area
            best = approx
    if best is None:
        return None
    points = best.reshape(4, 2).astype("float32")
    sums = points.sum(axis=1)
    diffs = np.diff(points, axis=1).reshape(-1)
    ordered = np.array([
        points[np.argmin(sums)],
        points[np.argmin(diffs)],
        points[np.argmax(sums)],
        points[np.argmax(diffs)],
    ], dtype="float32")
    target = np.array([[0, 0], [1400, 0], [1400, 882], [0, 882]], dtype="float32")
    matrix = cv2.getPerspectiveTransform(ordered, target)
    return cv2.warpPerspective(image, matrix, (1400, 882))


def _confident_text(data: dict, threshold: float = 30.0) -> str:
    """Rebuild text from word-level results, dropping low-confidence garbage."""
    required = ("text", "conf", "block_num", "par_num", "line_num")
    if not all(key in data for key in required):
        return ""
    lines: dict[tuple[int, int, int], list[str]] = {}
    for index, word in enumerate(data["text"]):
        word = (word or "").strip()
        if not word:
            continue
        try:
            confidence = float(data["conf"][index])
        except (TypeError, ValueError):
            continue
        if confidence < threshold:
            continue
        key = (data["block_num"][index], data["par_num"][index], data["line_num"][index])
        lines.setdefault(key, []).append(word)
    return "\n".join(" ".join(words) for _, words in sorted(lines.items()))


def local_ocr(image_bytes: bytes, side: str = "") -> dict:
    """Run free, English-only on-device OCR; never submit bytes to an OCR vendor."""
    if not os.environ.get("TESSERACT_CMD") and os.name == "nt":
        installed = Path(r"C:\Program Files\Tesseract-OCR\tesseract.exe")
        if installed.is_file():
            pytesseract.pytesseract.tesseract_cmd = str(installed)
    elif os.environ.get("TESSERACT_CMD"):
        pytesseract.pytesseract.tesseract_cmd = os.environ["TESSERACT_CMD"]
    image = _image(image_bytes)
    rgb = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
    os.environ["TESSDATA_PREFIX"] = str(TESSDATA)
    priority_texts = []
    name_candidate = ""
    deadline = time.monotonic() + OCR_PASS_BUDGET_SECONDS
    try:
        candidates = [(rgb, "--psm 6",
                       pytesseract.image_to_string(rgb, lang="eng", config="--psm 6", timeout=8))]
        if side in ("front", "back", "pan", "certificate"):
            gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
            base_enhanced = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8)).apply(gray)
            enhanced = base_enhanced
            min_width = 1800 if side == "certificate" else 1400
            if enhanced.shape[1] < min_width:
                scale = min(2.5 if side == "certificate" else 2.0, min_width / enhanced.shape[1])
                enhanced = cv2.resize(enhanced, None, fx=scale, fy=scale,
                                      interpolation=cv2.INTER_CUBIC)
            if side == "certificate":
                enhanced = _deskew(enhanced)
            configs = (("--psm 6", "--psm 4")
                       if side == "certificate"
                       else ("--psm 6", "--psm 4", "--psm 11") if side in ("back", "pan")
                       else ("--psm 6", "--psm 11"))
            for config in configs:
                if time.monotonic() > deadline:
                    break
                try:
                    candidates.append((enhanced, config,
                                       pytesseract.image_to_string(enhanced, lang="eng",
                                                                   config=config, timeout=8)))
                except (pytesseract.TesseractError, RuntimeError):
                    pass
            if side == "certificate":
                try:
                    threshold = cv2.adaptiveThreshold(
                        gray, 255, cv2.ADAPTIVE_THRESH_GAUSSIAN_C, cv2.THRESH_BINARY, 35, 15)
                    candidates.append((threshold, "--psm 6",
                                       pytesseract.image_to_string(threshold, lang="eng",
                                                                   config="--psm 6", timeout=8)))
                except (pytesseract.TesseractError, RuntimeError):
                    pass
                try:
                    _, otsu = cv2.threshold(enhanced, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
                    candidates.append((otsu, "--psm 6",
                                       pytesseract.image_to_string(otsu, lang="eng",
                                                                   config="--psm 6", timeout=8)))
                except (pytesseract.TesseractError, RuntimeError):
                    pass
            if side == "pan":
                try:
                    threshold = cv2.adaptiveThreshold(
                        gray, 255, cv2.ADAPTIVE_THRESH_GAUSSIAN_C, cv2.THRESH_BINARY, 31, 15)
                    candidates.append((threshold, "--psm 6",
                                       pytesseract.image_to_string(threshold, lang="eng",
                                                                   config="--psm 6", timeout=8)))
                except (pytesseract.TesseractError, RuntimeError):
                    pass
                cropped = _card_crop(image)
                if cropped is not None:
                    cropped_gray = cv2.cvtColor(cropped, cv2.COLOR_BGR2GRAY)
                    cropped_enhanced = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8)).apply(cropped_gray)
                    try:
                        candidates.append((cropped_enhanced, "--psm 6",
                                           pytesseract.image_to_string(cropped_enhanced, lang="eng",
                                                                       config="--psm 6", timeout=8)))
                    except (pytesseract.TesseractError, RuntimeError):
                        pass
            # Name/degree block in the middle of the page. Use the original-scale
            # enhanced image: pre-resizing before the crop loses the large name.
            crop_source = _deskew(base_enhanced) if side == "certificate" else base_enhanced
            enhanced_height, enhanced_width = crop_source.shape[:2]
            name_crop = crop_source[int(enhanced_height * 0.25):int(enhanced_height * 0.60),
                                    int(enhanced_width * 0.05):int(enhanced_width * 0.95)]
            if name_crop.size:
                if name_crop.shape[1] < 1800:
                    scale = min(2.5, 1800 / name_crop.shape[1])
                    name_crop = cv2.resize(name_crop, None, fx=scale, fy=scale,
                                           interpolation=cv2.INTER_CUBIC)
                for config in ("--psm 6", "--psm 4"):
                    try:
                        crop_data = pytesseract.image_to_data(name_crop, lang="eng", config=config,
                                                              output_type=Output.DICT, timeout=8)
                        crop_large = _large_text_candidate(crop_data)
                        if crop_large:
                            candidates.append((name_crop, config, crop_large))
                            priority_texts.append(crop_large)
                        crop_name = _name_candidate(crop_data, name_crop.shape[1])
                        if crop_name:
                            if not name_candidate:
                                name_candidate = crop_name
                            candidates.append((name_crop, config, crop_name))
                            priority_texts.append(crop_name)
                    except (pytesseract.TesseractError, RuntimeError):
                        pass
        if side == "certificate":
            # KSLU and other university certificates place identity and award text
            # in the middle, while registration, college, class and date sit near
            # the bottom. These overlapping reads recover small print without
            # letting repeated letterhead dominate the full-page OCR candidate.
            region_height, region_width = enhanced.shape[:2]
            for top, bottom in ((0.02, 0.30), (0.55, 0.98)):
                if time.monotonic() > deadline:
                    break
                y1, y2 = int(region_height * top), int(region_height * bottom)
                x1, x2 = int(region_width * 0.03), int(region_width * 0.97)
                region = enhanced[y1:y2, x1:x2]
                if region.size == 0:
                    continue
                if region.shape[1] < 1800:
                    scale = min(2.0, 1800 / region.shape[1])
                    region = cv2.resize(region, None, fx=scale, fy=scale,
                                        interpolation=cv2.INTER_CUBIC)
                try:
                    region_text = pytesseract.image_to_string(
                        region, lang="eng", config="--psm 6", timeout=5).strip()
                    if region_text:
                        candidates.append((region, "--psm 6", region_text))
                        priority_texts.append(region_text)
                except (pytesseract.TesseractError, RuntimeError):
                    pass

        rank = (_address_read_quality if side == "back" else _front_read_quality if side == "front"
                else _pan_read_quality if side == "pan"
                else _certificate_read_quality if side == "certificate"
                else _general_read_quality)
        if side == "pan" and max(rank(entry[2]) for entry in candidates) < 40:
            # Poor first read: try polarity, global threshold, rotation, and upscaling.
            extras = [cv2.bitwise_not(enhanced)]
            _, otsu = cv2.threshold(gray, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
            extras.append(otsu)
            for code in (cv2.ROTATE_90_CLOCKWISE, cv2.ROTATE_180, cv2.ROTATE_90_COUNTERCLOCKWISE):
                extras.append(cv2.rotate(enhanced, code))
            if enhanced.shape[1] < 2400:
                extras.append(cv2.resize(enhanced, None, fx=2, fy=2, interpolation=cv2.INTER_CUBIC))
            for extra in extras:
                if time.monotonic() > deadline:
                    break
                try:
                    candidates.append((extra, "--psm 6",
                                       pytesseract.image_to_string(extra, lang="eng",
                                                                   config="--psm 6", timeout=8)))
                except (pytesseract.TesseractError, RuntimeError):
                    pass
        if side == "certificate" and max(rank(entry[2]) for entry in candidates) < 60:
            # Rotated/skewed scans: try polarity and quarter turns before giving up.
            extras = [cv2.bitwise_not(enhanced)]
            for code in (cv2.ROTATE_90_CLOCKWISE, cv2.ROTATE_180, cv2.ROTATE_90_COUNTERCLOCKWISE):
                extras.append(cv2.rotate(enhanced, code))
            if enhanced.shape[1] < 2400:
                extras.append(cv2.resize(enhanced, None, fx=1.5, fy=1.5, interpolation=cv2.INTER_CUBIC))
            for extra in extras:
                if time.monotonic() > deadline:
                    break
                try:
                    candidates.append((extra, "--psm 6",
                                       pytesseract.image_to_string(extra, lang="eng",
                                                                   config="--psm 6", timeout=8)))
                except (pytesseract.TesseractError, RuntimeError):
                    pass
        selected_image, selected_config, text = max(candidates, key=lambda entry: rank(entry[2]))
        data = pytesseract.image_to_data(selected_image, lang="eng", config=selected_config,
                                         output_type=Output.DICT, timeout=8)
    except (pytesseract.TesseractError, pytesseract.TesseractNotFoundError, RuntimeError) as exc:
        raise VerificationError("Local Tesseract OCR is unavailable.") from exc
    large_text = _large_text_candidate(data) if side == "certificate" else ""
    if side == "certificate" and large_text and rank(large_text) > rank(text):
        text = large_text
    confidences = [float(value) for value in data["conf"] if float(value) >= 0]
    confidence = sum(confidences) / len(confidences) / 100 if confidences else 0.0
    candidate_texts = []
    for value in priority_texts + ([large_text] if large_text else []):
        value = value.strip()
        if value and value not in candidate_texts:
            candidate_texts.append(value)
    for _, _, candidate in sorted(candidates, key=lambda entry: rank(entry[2]), reverse=True)[:10]:
        candidate = candidate.strip()
        if candidate and candidate not in candidate_texts:
            candidate_texts.append(candidate)
    filtered = _confident_text(data)
    if filtered and filtered not in candidate_texts:
        candidate_texts.append(filtered)
    return {"ocrText": text, "candidates": candidate_texts, "confidence": round(confidence, 4),
            "nameCandidate": name_candidate}


def _deskew(gray):
    """Rotate away small scan skew; leave large angles for the rotation pass."""
    try:
        inverted = cv2.bitwise_not(gray)
        _, binary = cv2.threshold(inverted, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
        coords = cv2.findNonZero(binary)
        if coords is None:
            return gray
        angle = cv2.minAreaRect(coords)[-1]
        angle = -(90 + angle) if angle < -45 else -angle
        if abs(angle) < 0.3 or abs(angle) > 15:
            return gray
        height, width = gray.shape[:2]
        matrix = cv2.getRotationMatrix2D((width / 2, height / 2), angle, 1.0)
        return cv2.warpAffine(gray, matrix, (width, height),
                              flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
    except Exception:
        return gray


def _certificate_read_quality(text: str) -> float:
    """Prefer the read that contains real certificate fields, not watermark noise."""
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    score = 0.0
    signals = (
        (r"certif(?:y|ies|ied)\s+that", 30),
        (r"has\s+been\s+duly\s+admitted", 25),
        (r"Bachelor\s+of\s+(?:Arts\s+and\s+)?(?:Bachelor\s+of\s+)?Laws", 35),
        (r"\bLL\.?\s*B\b", 25),
        (r"\bLL\.?\s*M\b|Master\s+of\s+Laws", 20),
        (r"\b(?:Final|Provisional)\b", 12),
        (r"\bUniversity\b", 12),
        (r"\b(?:College|Institute|Vidyalaya)\b", 8),
        (r"\b(?:AIBE|All\s+India\s+Bar\s+Examination)\b", 20),
        (r"\b(?:Bar\s+Council|Enrolment|Enrollment)\b", 15),
        (r"Examination\s+Registration\s+Number", 18),
        (r"College\s+Name", 15),
        (r"Given\s+under\s+the\s+seal", 12),
        (r"Vice[-\s]?Chancellor", 12),
        (r"\b(?:Marksheet|Consolidated|Semester|Transcript)\b", 8),
        (r"\b(?:Diploma|Distance\s+Learning|Correspondence)\b", 8),
        (r"\b(?:19|20)\d{2}\b", 6),
        (r"(?im)^\s*(?:Name|Student\s+Name|Candidate\s+Name)\s*[:/-]", 10),
    )
    for pattern, weight in signals:
        if re.search(pattern, text, re.I):
            score += weight

    meaningful = 0
    for line in lines:
        letters = len(re.findall(r"[A-Za-z]", line))
        if letters >= 8 and letters / max(len(line), 1) >= 0.55 and len(line) <= 140:
            meaningful += 1
    score += min(meaningful, 20) * 2

    # The certificate is printed on a repeating university watermark. A read that
    # reproduces that watermark dozens of times is the wrong candidate.
    university_repeats = len(re.findall(r"University", text, re.I))
    if university_repeats > 3:
        score -= (university_repeats - 3) * 8
    short_lines = sum(1 for line in lines if len(line) <= 3)
    score -= short_lines * 1.5
    score -= text.count("�") * 4
    score -= len(re.findall(r"[\\|~_]{1,}", text)) * 1.5
    score -= len(re.findall(r"[^\x00-\x7F]", text)) * 0.2
    return score


def _large_text_candidate(data) -> str:
    """Reconstruct certificate lines from large, confident words only.

    The watermark is printed in a small font; the title, holder name and degree
    line are much taller. Filtering by word height removes most watermark noise.
    Adjacent fragments (e.g. "Ayu" + "shi") are re-joined when the gap is tiny.
    """
    words = []
    heights = []
    texts = data.get("text", [])
    for index in range(len(texts)):
        value = (texts[index] or "").strip(" \t|.,;:-_�")
        if not value:
            continue
        try:
            confidence = float(data["conf"][index])
            height = int(data["height"][index])
            width = int(data["width"][index])
            left = int(data["left"][index])
            top = int(data["top"][index])
        except (ValueError, TypeError, KeyError):
            continue
        if confidence < 35 or height <= 0 or width <= 0:
            continue
        words.append((left, top, value, height, width,
                      int(data["block_num"][index]), int(data["par_num"][index]),
                      int(data["line_num"][index])))
        heights.append(height)
    if not words:
        return ""
    heights.sort()
    threshold = max(18, heights[int(len(heights) * 0.55)])
    lines = {}
    for left, top, value, height, width, block, paragraph, line in words:
        if height < threshold:
            continue
        lines.setdefault((block, paragraph, line), []).append((left, top, value, height, width))
    ordered = sorted(lines.values(),
                     key=lambda items: (min(top for _, top, _, _, _ in items),
                                        min(left for left, _, _, _, _ in items)))
    reconstructed = []
    for items in ordered:
        items.sort(key=lambda item: item[0])
        parts = []
        previous_right = None
        for left, _, value, height, width in items:
            if previous_right is not None:
                gap = left - previous_right
                parts.append(("" if gap <= max(3, int(height * 0.12)) else " ") + value)
            else:
                parts.append(value)
            previous_right = left + width
        line = "".join(parts).strip()
        if line:
            reconstructed.append(line)
    return "\n".join(reconstructed)


_NAME_STOP_WORDS = {
    "university", "college", "institute", "school", "board", "examination", "registration",
    "degree", "bachelor", "master", "diploma", "certificate", "class", "date", "bar", "council",
    "name", "address", "father", "mother", "signature", "registrar", "chancellor", "seal",
    "state", "law", "laws", "karnataka", "hubballi", "photograph", "certifies", "that", "given",
    "under", "vice", "very", "good", "arts", "science", "commerce", "marks", "marksheet",
    "semester", "transcript", "provisional", "final", "awarded", "admitted", "this",
    "recognition", "fulfilment", "requirements", "said", "number", "roll", "exam",
    "config", "tha", "cot", "tew", "con", "com", "unive", "oop", "cooh",
}


def _name_candidate(data, width: int) -> str:
    """Pick the large, centred mixed-case word line — usually the holder's name."""
    words = []
    heights = []
    for index, raw in enumerate(data.get("text", [])):
        value = (raw or "").strip(" \t|.,;:-_�")
        if not value:
            continue
        try:
            confidence = float(data["conf"][index])
            height = int(data["height"][index])
            word_width = int(data["width"][index])
            left = int(data["left"][index])
            top = int(data["top"][index])
        except (ValueError, TypeError, KeyError):
            continue
        if confidence < 40 or height <= 0 or word_width <= 0:
            continue
        words.append((left, top, value, height, word_width, confidence,
                      int(data["block_num"][index]), int(data["par_num"][index]),
                      int(data["line_num"][index])))
        heights.append(height)
    if not words or width <= 0:
        return ""
    heights.sort()
    min_height = max(42, int(heights[len(heights) // 2] * 1.15))
    lines = {}
    for left, top, value, height, word_width, confidence, block, paragraph, line in words:
        if height < min_height:
            continue
        centre = (left + word_width / 2) / width
        if not 0.30 <= centre <= 0.70:
            continue
        letters = re.sub(r"[^A-Za-z]", "", value)
        if len(letters) < 2:
            continue
        lower = letters.lower()
        if lower in _NAME_STOP_WORDS or value.upper() == value:
            continue
        lines.setdefault((block, paragraph, line), []).append(
            (left, height, word_width, value, confidence))
    for items in sorted(lines.values(), key=lambda entries: min(entry[0] for entry in entries)):
        mixed = [item for item in items if any(ch.isupper() for ch in item[3])]
        if not mixed:
            continue
        items.sort(key=lambda item: item[0])
        parts = []
        previous_right = None
        for left, height, word_width, value, _ in items:
            if previous_right is not None:
                gap = left - previous_right
                parts.append(("" if gap <= max(3, int(height * 0.15)) else " ") + value)
            else:
                parts.append(value)
            previous_right = left + word_width
        candidate = "".join(parts).strip()
        if 5 <= len(candidate) <= 80 and candidate[0].isupper():
            return candidate
    return ""


def _general_read_quality(text: str) -> float:
    return len(re.findall(r"[A-Za-z]{2,}", text))


def _front_read_quality(text: str) -> float:
    score = _general_read_quality(text) * 0.1
    if re.search(r"\b[2-9]\d{3}[\s-]*\d{4}[\s-]*\d{4}\b", text):
        score += 20
    if re.search(r"\b(?:DOB|Date\s*of\s*Birth)\s*[:/-]?\s*\d{1,2}[/.-]\d{1,2}[/.-]\d{4}\b", text, re.I):
        score += 20
    if re.search(r"\b(?:Male|Female|Transgender)\b", text, re.I):
        score += 10
    if re.search(r"(?im)^\s*Name\s*[:/-]?\s*[A-Za-z]{2,}", text):
        score += 10
    lines = text.splitlines()
    birth_line = next((index for index, line in enumerate(lines)
                       if re.search(r"\b(?:DOB|Date\s*of\s*Birth)\s*[:/-]?\s*\d{1,2}[/.-]\d{1,2}[/.-]\d{4}\b",
                                    line, re.I)), -1)
    if birth_line >= 0:
        name_scores = []
        for index in range(max(0, birth_line - 8), birth_line):
            line = lines[index].strip()
            if not re.fullmatch(r"[A-Za-z][A-Za-z .'-]{2,60}", line):
                continue
            if re.search(r"\b(?:name|address|dob|yob|gender|male|female|india|government|authority|"
                         r"uidai|aadhaar|enrolment|issue|print|year|birth|date|father|mother|"
                         r"photo|signature|valid|vid)\b", line, re.I):
                continue
            words = line.split()
            if len(words) >= 2:
                name_scores.append(min(len(line), 40) * 0.5 + min(len(words), 4) * 3
                                   - (birth_line - index) * 0.5)
        score += max(name_scores, default=0)
    return score


_PAN_DOB_LABEL = re.compile(
    r"\b(?:D[.\s]?[O0][.\s]?B\.?|Date\s*of\s*B[i1l]rth|Birth\s*Date)\b", re.I)
_PAN_DOB_VALUE = re.compile(
    r"\b(?:D[.\s]?[O0][.\s]?B\.?|Date\s*of\s*B[i1l]rth|Birth\s*Date)\b\s*[:/-]?\s*"
    r"\d{1,2}\s*[/.-]\s*\d{1,2}\s*[/.-]\s*\d{4}", re.I)


def _pan_read_quality(text: str) -> float:
    """Prefer the English OCR pass with a PAN number and all labeled identity rows."""
    score = _general_read_quality(text) * 0.1
    if re.search(r"\b[A-Z]{5}[\s-]*\d{4}[\s-]*[A-Z]\b", text, re.I):
        score += 30
    if re.search(r"(?im)^\s*Name\s*[:/-]?\s*[A-Za-z]{2,}", text):
        score += 15
    if re.search(r"(?im)^\s*Father'?s?\s+Name\s*[:/-]?\s*[A-Za-z]{2,}", text):
        score += 15
    if _PAN_DOB_VALUE.search(text):
        score += 25
    elif _PAN_DOB_LABEL.search(text):
        score += 5
    lines = text.splitlines()
    pan_line = next((i for i, line in enumerate(lines)
                     if re.search(r"\b[A-Z]{5}[\s-]*\d{4}[\s-]*[A-Z]\b", line, re.I)), -1)
    dob_line = next((i for i in range(pan_line + 1, len(lines))
                     if re.search(r"\b(?:DOB|Date\s*of\s*Birth)\b", lines[i], re.I)), len(lines))
    if pan_line >= 0:
        names = [line.strip() for line in lines[pan_line + 1:min(dob_line, pan_line + 12)]
                 if re.fullmatch(r"[A-Za-z][A-Za-z .'-]{2,70}", line.strip())
                 and not re.search(r"\b(?:name|father|income|tax|department|india|signature)\b", line, re.I)]
        score += min(len(names), 2) * 8
    return score


def _address_read_quality(text: str) -> float:
    """Favor complete address markers without rewarding extra OCR garbage words."""
    lines = text.splitlines()
    for index, line in enumerate(lines):
        label = re.match(r"^\s*Address\s*[:/-]?\s*(.*)$", line, re.IGNORECASE)
        if not label:
            continue
        content = label.group(1)
        for following in lines[index + 1:index + 7]:
            if re.match(r"^\s*(?:Address|VID|UIDAI|Aadhaar|www\.|1947)\b", following, re.IGNORECASE):
                break
            content += " " + following
            if re.search(r"\b[1-9]\d{5}\b", following):
                break
        pin = re.search(r"\b[1-9]\d{5}\b", content)
        if pin:
            content = content[:pin.end()]
        words = re.findall(r"[A-Za-z]+", content)
        if not words:
            return 0.0
        markers = sum(bool(re.search(pattern, content, re.I)) for pattern in (
            r"\b(?:S/O|D/O|C/O|W/O)\b", r"\b(?:PO|P\.O\.)\s*:",
            r"\b(?:DIST|DISTRICT)\s*:", r"\bSECTOR\b",
            r"\b(?:ROAD|STREET|NAGAR|VIHAR|VILLAGE|COLONY|BLOCK|LANE)\b",
        ))
        short_fragments = sum(len(word) <= 2 and word.upper() not in {"SO", "DO", "CO", "WO", "PO", "NO"}
                              for word in words)
        strange = len(re.findall(r"[~|§�]", content))
        return (10 + (25 if pin else 0) + 7 * markers
                + min(len(words), 16) * 0.4 - max(len(words) - 16, 0) * 1.2
                - 2 * short_fragments - 4 * strange)
    return 0.0


class VerificationError(ValueError):
    pass


@dataclass(frozen=True)
class SignedQr:
    data: dict[str, str]
    photo: bytes
    certificate_name: str
    raw_text: str = ""
    version: str = ""


def _image(raw: bytes) -> np.ndarray:
    if not raw or len(raw) > MAX_IMAGE_BYTES:
        raise VerificationError("Image is empty or exceeds the 10 MB limit.")
    try:
        with Image.open(BytesIO(raw)) as preview:
            if preview.width * preview.height > 24_000_000:
                raise VerificationError("Image dimensions are too large.")
    except VerificationError:
        raise
    except (OSError, ValueError) as exc:
        raise VerificationError("Image could not be decoded.") from exc
    image = cv2.imdecode(np.frombuffer(raw, dtype=np.uint8), cv2.IMREAD_COLOR)
    if image is None:
        raise VerificationError("Image could not be decoded.")
    return _downscale(image)


def _downscale(image: np.ndarray, limit: int = MAX_OCR_DIMENSION) -> np.ndarray:
    longest = max(image.shape[:2])
    if longest <= limit:
        return image
    scale = limit / float(longest)
    return cv2.resize(image, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)


def read_bar_code(image_bytes: bytes) -> dict:
    """Decode a Bar Council ID card barcode or QR into its raw payload."""
    image = _image(image_bytes)
    variants = [image]
    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    variants.append(gray)
    if image.shape[1] < 2200:
        variants.append(cv2.resize(image, None, fx=2, fy=2, interpolation=cv2.INTER_CUBIC))
    try:
        import zxingcpp
    except ImportError as exc:
        raise VerificationError("Barcode decoding is unavailable.") from exc
    for variant in variants:
        try:
            for barcode in zxingcpp.read_barcodes(variant):
                text = (barcode.text or "").strip()
                if text:
                    return {"codeText": text, "format": str(barcode.format)}
        except Exception:
            continue
    raise VerificationError("No barcode or QR code was found on the card.")


def read_qr_text(image_bytes: bytes) -> str:
    image = _image(image_bytes)
    try:
        import zxingcpp
        for barcode in zxingcpp.read_barcodes(image):
            text = barcode.text.strip()
            if text.isascii() and text.isdecimal():
                return text
    except ImportError:
        pass
    detector = cv2.QRCodeDetector()
    for candidate in (image, cv2.resize(image, None, fx=2, fy=2)):
        text, _, _ = detector.detectAndDecode(candidate)
        if text.isascii() and text.isdecimal():
            return text
    raise VerificationError("No readable Aadhaar Secure QR code was found.")


def _decompress(decimal_text: str) -> bytes:
    if not decimal_text or len(decimal_text) > 10000 or not decimal_text.isascii() or not decimal_text.isdecimal():
        raise VerificationError("Invalid Secure QR payload.")
    compressed = int(decimal_text).to_bytes((int(decimal_text).bit_length() + 7) // 8, "big")
    try:
        stream = zlib.decompressobj(16 + zlib.MAX_WBITS)
        decoded = stream.decompress(compressed, MAX_QR_BYTES + 1)
        if len(decoded) > MAX_QR_BYTES or not stream.eof or stream.unused_data:
            raise VerificationError("Secure QR payload is incomplete or too large.")
        return decoded
    except zlib.error as exc:
        raise VerificationError("Secure QR payload is not valid gzip data.") from exc


def _split_qr_fields(signed: bytes, count: int) -> tuple[list[str], int]:
    fields: list[str] = []
    cursor = 0
    for _ in range(count):
        end = signed.find(b"\xff", cursor)
        if end < 0:
            raise VerificationError("Secure QR demographic fields are incomplete.")
        fields.append(signed[cursor:end].decode("utf-8"))
        cursor = end + 1
    return fields, cursor


def _qr_version(signed: bytes) -> str | None:
    marker = signed[:2]
    if marker in (b"V2", b"V3", b"V4"):
        return marker.decode("ascii")
    return None


def _jpeg2000_end(signed: bytes, start: int) -> int:
    end = signed.find(b"\xff\xd9", start)
    return end + 2 if end >= 0 else len(signed)


def _clean_flag(value: str) -> str:
    return value.strip().strip("\x00﻿ ").strip()


def _version_and_payload(signed: bytes) -> tuple[str | None, bytes]:
    probe = signed.lstrip(b"\x00 \t\r\n")
    marker = probe[:2]
    if marker[:1] == b"V" and marker[1:2].isdigit():
        return marker.decode("ascii"), probe
    return None, probe


def _first_field(payload: bytes) -> str:
    head = payload.split(b"\xff", 1)[0]
    return _clean_flag(head.decode("utf-8", "replace"))[:40]


def _parse_versioned_qr(payload: bytes):
    fields, photo_start = _split_qr_fields(payload, 18)
    flag = _clean_flag(fields[1])
    if flag not in ("0", "1", "2", "3"):
        raise VerificationError(f"unsupported contact flag {flag!r}")
    reference, name, dob, gender = fields[2:6]
    address_fields = fields[6:17]
    photo_end = _jpeg2000_end(payload, photo_start)
    photo = payload[photo_start:photo_end]
    address_parts = [address_fields[i].strip() for i in (0, 3, 8, 2, 4, 10, 9, 1, 7)]
    pincode = address_fields[5].strip()
    return reference, name, dob, gender, photo, address_parts, pincode


def _parse_legacy_qr(payload: bytes):
    fields, photo_start = _split_qr_fields(payload, 16)
    flag = _clean_flag(fields[0])
    if flag not in ("0", "1", "2", "3"):
        raise VerificationError(f"unsupported contact flag {flag!r}")
    reference, name, dob, gender = fields[1:5]
    contact_bytes = (32 if flag in "13" else 0) + (32 if flag in "23" else 0)
    photo_end = len(payload) - contact_bytes
    if photo_end <= photo_start:
        raise VerificationError("Secure QR photograph is missing.")
    photo = payload[photo_start:photo_end]
    address_parts = [fields[i].strip() for i in (5, 8, 13, 7, 9, 15, 14, 6, 12)]
    pincode = fields[10].strip()
    return reference, name, dob, gender, photo, address_parts, pincode


_CERT_LOCK = threading.Lock()
_CERT_CACHE: dict[Path, x509.Certificate] = {}


def _certificate(path: Path) -> x509.Certificate:
    """Parse a UIDAI certificate once per worker process."""
    with _CERT_LOCK:
        cached = _CERT_CACHE.get(path)
    if cached is not None:
        return cached
    certificate = x509.load_pem_x509_certificate(path.read_bytes())
    with _CERT_LOCK:
        _CERT_CACHE[path] = certificate
    return certificate


def warmup() -> None:
    """Preload cheap, reusable state at worker startup."""
    for path in CERTIFICATES:
        if path.is_file():
            try:
                _certificate(path)
            except Exception:
                pass


def verify_qr_payload(decimal_text: str, certificates: tuple[Path, ...] = CERTIFICATES) -> SignedQr:
    payload = _decompress(decimal_text)
    if len(payload) < 300:
        raise VerificationError("Secure QR payload is incomplete.")
    signed, signature = payload[:-256], payload[-256:]
    matched_certificate = None
    for path in certificates:
        if not path.is_file():
            continue
        certificate = _certificate(path)
        if "UNIQUE IDENTIFICATION AUTHORITY OF INDIA" not in certificate.subject.rfc4514_string().upper():
            continue
        try:
            certificate.public_key().verify(signature, signed, padding.PKCS1v15(), hashes.SHA256())
            matched_certificate = path.name
            break
        except InvalidSignature:
            continue
    if matched_certificate is None:
        raise VerificationError("UIDAI Secure QR signature could not be verified with configured certificates.")

    version, parse_payload = _version_and_payload(signed)
    # Try the layout implied by the version first, then the other layout. The signature is
    # already verified, so retrying cannot invent data; it only tolerates payload variants.
    layouts = (True, False) if version is not None else (False, True)
    parsed = None
    failures: list[str] = []
    for versioned in layouts:
        try:
            parsed = (_parse_versioned_qr if versioned else _parse_legacy_qr)(parse_payload)
            break
        except VerificationError as exc:
            failures.append(f"{'versioned' if versioned else 'legacy'} layout: {exc}")
    if parsed is None:
        first = _first_field(parse_payload)
        raise VerificationError(
            f"Unsupported Secure QR payload (version={version or 'none'}, first field={first!r}; "
            + "; ".join(failures) + ")")
    reference, name, dob, gender, photo, address_parts, pincode = parsed

    if len(reference) < 4 or not reference[:4].isdigit() or not name.strip() or not dob.strip():
        raise VerificationError("Secure QR identity fields are incomplete.")
    if not photo:
        raise VerificationError("Secure QR photograph is missing.")
    try:
        with Image.open(BytesIO(photo)) as image:
            image.verify()
    except Exception as exc:
        raise VerificationError("Secure QR photograph cannot be decoded.") from exc
    data = {
        "aadhaarLast4": reference[:4],
        "name": name.strip(),
        "dob": dob.strip(),
        "gender": gender.strip(),
        "address": ", ".join(part for part in address_parts if part),
        "pincode": pincode,
    }
    return SignedQr(data, photo, matched_certificate, decimal_text, version or "")


def decode_signed_qr(image_bytes: bytes) -> SignedQr:
    return verify_qr_payload(read_qr_text(image_bytes))


# ── PAN Enhanced 2.0 Secure QR ───────────────────────────────────────
# Reference: incometax-pan-qr (MIT/Apache-2.0), which documents the wire
# format: a numeric QR string -> 13-bit chunks -> zlib PII/WebP image
# blobs -> P-384/SHA-384 ECDSA signature.

PAN_ECC_KEY_1 = "AwEAA0VDQ1UAAAABAAwxLjMuMTMyLjAuMzQAYwRhBI1vbBVnA1KE/T1UpdQYzG6LLot++cuCP5DdEdeKtedw5G8RKAhU0KbNXVUwym8CSwUyzdAPC98DAgvkJGOZA/x+cnJOWhVvYTqJvy+IlcOgjSe9kqs0O7zEBy26UmvlIw=="
PAN_ECC_KEY_2 = "AwEAA0VDQ1UAAAABAAwxLjMuMTMyLjAuMzQAYwRhBJ+fsFQNaIohp5JnCmGArWA5i25WAKHqFYnOEpRYsVmxK/O2W7iIy2T9x3vkZHaZm661w93VNc/99coCSzL92c1x9y5zxQPJCUztH2kT/EwGphLgvKKe2tK/rKMjNDMpSA=="
PAN_VERSION_KEY_1 = {0x1E, 0x20}
PAN_VERSION_KEY_2 = {0x1F, 0x21}
PAN_WHITELISTED_VERSIONS = {0x9990, 0x998F, 0x1E, 0x20, 0x998E, 0x998D, 0x1F, 0x21}
PAN_SCBLOB_PII = 0x0302
PAN_SCBLOB_IMAGE = 0x0102
PAN_STRUCTURE = re.compile(r"^[A-Z]{3}[PCHFATBLJG][A-Z][0-9]{4}[A-Z]$")


@dataclass(frozen=True)
class PanQr:
    data: dict[str, str]
    photo: bytes | None
    version: int
    signature_verified: bool
    raw_text: str


class _PanCursor:
    def __init__(self, data: bytes):
        self.data = data
        self.pos = 0

    def take(self, count: int) -> bytes:
        if self.pos + count > len(self.data):
            raise VerificationError("PAN Secure QR payload is incomplete.")
        value = self.data[self.pos:self.pos + count]
        self.pos += count
        return value

    def u8(self) -> int:
        return self.take(1)[0]

    def u16(self) -> int:
        return int.from_bytes(self.take(2), "big")

    def u32(self) -> int:
        return int.from_bytes(self.take(4), "big")


def read_pan_qr_text(image_bytes: bytes) -> str:
    image = _image(image_bytes)

    def usable(text: str) -> bool:
        text = text.strip()
        return bool(text) and text.isascii() and text.isdecimal() and len(text) % 4 == 0

    variants = [image]
    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    variants.append(gray)
    _, otsu = cv2.threshold(gray, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    variants.append(otsu)
    variants.append(cv2.bitwise_not(gray))
    if image.shape[1] < 2200:
        variants.append(cv2.resize(image, None, fx=2, fy=2, interpolation=cv2.INTER_CUBIC))
    if image.shape[1] > 600:
        variants.append(cv2.resize(image, None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA))

    other_text = None
    try:
        import zxingcpp
        for variant in variants:
            try:
                for barcode in zxingcpp.read_barcodes(variant):
                    text = (barcode.text or "").strip()
                    if usable(text):
                        return text
                    if text:
                        other_text = other_text or text
            except Exception:
                continue
        for variant in variants[:2]:
            try:
                for barcode in zxingcpp.read_barcodes(variant, is_pure=True):
                    text = (barcode.text or "").strip()
                    if usable(text):
                        return text
                    if text:
                        other_text = other_text or text
            except Exception:
                continue
    except ImportError:
        pass

    detector = cv2.QRCodeDetector()
    for variant in variants:
        try:
            text, _, _ = detector.detectAndDecode(variant)
        except Exception:
            continue
        text = (text or "").strip()
        if usable(text):
            return text
        if text:
            other_text = other_text or text
    if other_text:
        raise VerificationError("Scanned QR is not the signed Enhanced PAN QR.")
    raise VerificationError("No readable PAN Secure QR code was found.")


def _pan_unpack(scanned: str) -> bytes:
    if not scanned or len(scanned) % 4 or not scanned.isascii() or not scanned.isdecimal():
        raise VerificationError("Invalid PAN Secure QR payload.")
    output = bytearray()
    carry = 0
    carry_bits = 0
    for index in range(0, len(scanned), 4):
        chunk = int(scanned[index:index + 4])
        if chunk > 8191:
            raise VerificationError("Invalid PAN Secure QR chunk.")
        value = chunk & 0x1FFF
        remaining = 13
        if carry_bits > 0 and carry_bits + remaining >= 8:
            combined = (carry | (value << carry_bits)) & 0xFF
            carry = combined
            value >>= 8 - carry_bits
            remaining -= 8 - carry_bits
            output.append(combined)
            carry = 0
            carry_bits = 0
        while remaining // 8 > 0:
            output.append(value & 0xFF)
            value >>= 8
            remaining -= 8
        if remaining > 0:
            carry = ((value << carry_bits) | carry) & 0xFF
            carry_bits += remaining
    return bytes(output)


def _pan_block(cursor: _PanCursor) -> tuple[int, bytes]:
    metadata = cursor.u8()
    control_type = (((metadata >> 0) & 1) << 2) | (((metadata >> 1) & 1) << 1) | ((metadata >> 2) & 1)
    exceed_length = bool((metadata >> 3) & 1)
    length = cursor.u16() if exceed_length else cursor.u8()
    return control_type, cursor.take(length)


def _pan_outer(unpacked: bytes) -> tuple[int, list[tuple[int, bytes]], bytes, bytes]:
    cursor = _PanCursor(unpacked)
    cursor.u8()  # code_type
    cursor.u8()  # reserved_0
    version = cursor.u32()  # reserved_1
    cursor.u8()  # reserved_2
    reserved_3 = cursor.u16()
    if version not in PAN_WHITELISTED_VERSIONS or reserved_3 > 6:
        raise VerificationError("Unsupported PAN Secure QR version.")
    blocks = []
    for _ in range(cursor.u8()):
        blocks.append(_pan_block(cursor))
    for _ in range(cursor.u8()):
        blocks.append(_pan_block(cursor))
    message = unpacked[:cursor.pos]
    if cursor.u8() != 1:
        raise VerificationError("Invalid PAN Secure QR signature header.")
    cursor.u8()  # signature_scheme
    cursor.take(2)  # padding
    signature = cursor.take(cursor.u16())
    if any(cursor.data[cursor.pos:]):
        raise VerificationError("Invalid PAN Secure QR trailing data.")
    return version, blocks, message, signature


def _pan_inflate(payload: bytes) -> bytes:
    try:
        stream = zlib.decompressobj()
        inflated = stream.decompress(payload, MAX_QR_BYTES + 1)
        if len(inflated) > MAX_QR_BYTES or not stream.eof or stream.unused_data:
            raise VerificationError("PAN Secure QR PII is incomplete or too large.")
        return inflated
    except zlib.error as exc:
        raise VerificationError("PAN Secure QR PII is not valid zlib data.") from exc


def _pan_pii(data: bytes) -> dict[str, str]:
    payloads: list[str] = []
    index = 0
    while index + 2 < len(data):
        if data[index] == 0x08 and data[index + 1] == 0x02:
            length = data[index + 2]
            start = index + 3
            end = start + length
            if end > len(data):
                raise VerificationError("PAN Secure QR PII is incomplete.")
            payloads.append(data[start:end].decode("utf-8", "replace"))
            index = end
        else:
            index += 1
    if len(payloads) >= 4:
        pan, name, father, dob = (value.strip() for value in payloads[:4])
        return {
            "pan": pan, "name": name, "fatherName": father, "dob": dob,
            "panType": "Individual", "panValid": "true" if PAN_STRUCTURE.fullmatch(pan.upper()) else "false",
        }
    if len(payloads) == 3:
        pan, name, incorporation = (value.strip() for value in payloads)
        return {
            "pan": pan, "name": name, "dateOfIncorporation": incorporation,
            "panType": "Organization", "panValid": "true" if PAN_STRUCTURE.fullmatch(pan.upper()) else "false",
        }
    raise VerificationError("PAN Secure QR PII is incomplete.")


def _pan_photo(data: bytes) -> bytes | None:
    if len(data) < 16:
        return None
    fixed = b"RIFF" + data[2:6] + b"WEBP" + b"VP8 " + data[16:]
    try:
        with Image.open(BytesIO(fixed)) as image:
            image.load()
            converted = BytesIO()
            image.convert("RGB").save(converted, format="JPEG", quality=90)
            return converted.getvalue()
    except Exception:
        return None


def _pan_verify(version: int, message: bytes, signature: bytes) -> bool:
    key_b64 = PAN_ECC_KEY_1 if version in PAN_VERSION_KEY_1 else (
        PAN_ECC_KEY_2 if version in PAN_VERSION_KEY_2 else None)
    if not key_b64 or len(signature) != 96:
        return False
    try:
        key_data = base64.b64decode(key_b64)
        cursor = _PanCursor(key_data)
        if cursor.take(2) != b"\x03\x01":
            return False
        cursor.take(2)
        if cursor.take(3) != b"ECC":
            return False
        cursor.take(5)
        cursor.take(cursor.u16())  # curve OID
        key = cursor.take(cursor.u16())
        public_key = ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP384R1(), key[2:])
        r = int.from_bytes(signature[:48], "big")
        s = int.from_bytes(signature[48:], "big")
        public_key.verify(encode_dss_signature(r, s), message, ec.ECDSA(hashes.SHA384()))
        return True
    except (InvalidSignature, ValueError, TypeError):
        return False


def decode_pan_qr_from_scanned(scanned: str) -> PanQr:
    unpacked = _pan_unpack(scanned)
    version, blocks, message, signature = _pan_outer(unpacked)
    pii = None
    photo = None
    for control_type, block in blocks:
        if control_type != 5:
            continue
        cursor = _PanCursor(block)
        identifier = cursor.u16()
        payload = block[cursor.pos:]
        if identifier == PAN_SCBLOB_PII:
            pii = _pan_pii(_pan_inflate(payload))
        elif identifier == PAN_SCBLOB_IMAGE:
            photo = _pan_photo(payload)
    if pii is None:
        raise VerificationError("PAN Secure QR does not contain PII.")
    return PanQr(pii, photo, version, _pan_verify(version, message, signature), scanned)


def decode_pan_qr(image_bytes: bytes) -> PanQr:
    return decode_pan_qr_from_scanned(read_pan_qr_text(image_bytes))


def _normal(value: str) -> str:
    value = unicodedata.normalize("NFKD", value).casefold()
    return " ".join(re.findall(r"[\w]+", value, flags=re.UNICODE))


def _date(value: str) -> str:
    for fmt in ("%d/%m/%Y", "%d-%m-%Y", "%d.%m.%Y", "%Y-%m-%d"):
        try:
            return datetime.strptime(value.strip(), fmt).date().isoformat()
        except ValueError:
            pass
    return ""


_PRINTED_IDENTITY_FIELDS = ("name", "dob", "yearOfBirth", "gender", "pincode", "address")


def compare_printed_with_qr(printed: dict[str, str], qr: dict[str, str], masked_number: str) -> list[str]:
    # A QR-only upload (e-Aadhaar / secure QR photo) has no printed identity fields
    # for OCR to read. With nothing printed to compare, every field would look like
    # a mismatch; report no differences instead of flagging the whole card.
    if not any((printed.get(key) or "").strip() for key in _PRINTED_IDENTITY_FIELDS):
        return []
    mismatches = []
    if _normal(printed.get("name", "")) != _normal(qr["name"]):
        mismatches.append("name")
    if printed.get("dob"):
        if not _date(printed["dob"]) or _date(printed["dob"]) != _date(qr["dob"]):
            mismatches.append("dob")
    elif printed.get("yearOfBirth"):
        if printed["yearOfBirth"] != (_date(qr["dob"])[:4] if _date(qr["dob"]) else qr["dob"]):
            mismatches.append("yearOfBirth")
    else:
        mismatches.append("dob")
    gender = {"m": "male", "f": "female", "t": "transgender",
              "पुरुष": "male", "महिला": "female"}
    if gender.get(_normal(qr["gender"]), _normal(qr["gender"])) != gender.get(
            _normal(printed.get("gender", "")), _normal(printed.get("gender", ""))):
        mismatches.append("gender")
    if printed.get("pincode") != qr["pincode"]:
        mismatches.append("pincode")
    printed_tokens = set(_normal(printed.get("address", "")).split())
    qr_tokens = set(_normal(qr["address"]).split())
    useful = {word for word in qr_tokens if len(word) > 2 and not word.isdigit()}
    if not useful or len(printed_tokens & useful) / len(useful) < 0.7:
        mismatches.append("address")
    # Only flag the number when OCR actually read a printed last-4 to compare.
    if masked_number and not masked_number.endswith(qr["aadhaarLast4"]):
        mismatches.append("aadhaarNumber")
    return mismatches


def _reference_image(photo: bytes) -> np.ndarray:
    """Decode the signed-QR photograph (JPEG or JPEG2000) with PIL."""
    with Image.open(BytesIO(photo)) as image:
        rgb = np.asarray(image.convert("RGB"))
    return _face_size(cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR))


def _qr_photo(qr: SignedQr) -> np.ndarray:
    return _reference_image(qr.photo)


def _face_size(image: np.ndarray) -> np.ndarray:
    longest = max(image.shape[:2])
    target = max(640, min(1280, longest))
    if target == longest:
        return image
    return cv2.resize(image, None, fx=target / longest, fy=target / longest)


def _single_face(image: np.ndarray, detector: cv2.FaceDetectorYN) -> np.ndarray:
    detector.setInputSize((image.shape[1], image.shape[0]))
    _, faces = detector.detect(image)
    if faces is None or len(faces) != 1:
        raise VerificationError("Exactly one clearly visible face is required in each image.")
    return faces[0]


def _yaw(face: np.ndarray) -> float:
    # YuNet eye and nose landmarks; ratio is a simple head-turn challenge,
    # not a certified presentation-attack detector.
    eye_a = np.array(face[4:6])
    eye_b = np.array(face[6:8])
    nose = np.array(face[8:10])
    span = float(np.linalg.norm(eye_a - eye_b))
    if span < 1:
        raise VerificationError("Eye landmarks are too small for liveness check.")
    midpoint = (eye_a + eye_b) / 2
    return float((nose[0] - midpoint[0]) / span)


def _quality_reason(image: np.ndarray) -> str | None:
    """Reject obviously unusable captures before face/liveness work."""
    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    brightness = float(gray.mean())
    if brightness < MIN_BRIGHTNESS:
        return "The selfie is too dark. Move to a brighter place."
    if brightness > MAX_BRIGHTNESS:
        return "The selfie is too bright. Avoid strong light or glare."
    sharpness = float(cv2.Laplacian(gray, cv2.CV_64F).var())
    if sharpness < MIN_BLUR_VARIANCE:
        return "The selfie is blurry. Hold the phone steady."
    return None


def _face_size_reason(image: np.ndarray, face: np.ndarray) -> str | None:
    height, width = image.shape[:2]
    side = min(float(face[2]), float(face[3]))
    required = max(MIN_FACE_PIXELS, MIN_FACE_RATIO * min(width, height))
    if side < required:
        return "Move closer so your face fills more of the frame."
    return None


def _pad_crop(image: np.ndarray, face: np.ndarray, scale: float = PAD_CROP_SCALE) -> np.ndarray:
    height, width = image.shape[:2]
    x, y, w, h = float(face[0]), float(face[1]), float(face[2]), float(face[3])
    center_x, center_y = x + w / 2, y + h / 2
    side = max(w, h) * scale
    left = max(0, int(center_x - side / 2))
    top = max(0, int(center_y - side / 2))
    right = min(width, int(center_x + side / 2))
    bottom = min(height, int(center_y + side / 2))
    if right - left < 8 or bottom - top < 8:
        raise VerificationError("Face crop is too small for the liveness check.")
    crop = image[top:bottom, left:right]
    return cv2.resize(crop, (80, 80), interpolation=cv2.INTER_LINEAR)


def _pad_live_probability(net, image: np.ndarray, face: np.ndarray) -> float:
    """MiniFASNetV2 probability that the face crop is a live person (class 1)."""
    crop = _pad_crop(image, face)
    # The model was trained on raw 0-255 BGR crops (no mean/std normalisation).
    blob = cv2.dnn.blobFromImage(crop, 1.0, (80, 80), (0, 0, 0), swapRB=False, crop=False)
    net.setInput(blob)
    logits = np.asarray(net.forward()).reshape(-1)
    if logits.size < 3:
        raise VerificationError("Liveness model returned an unexpected result.")
    shifted = logits - logits.max()
    probabilities = np.exp(shifted) / np.exp(shifted).sum()
    return float(probabilities[1])


_MODEL_LOCK = threading.Lock()
_MODELS = None


def _models():
    """Load the three face models once per worker process."""
    global _MODELS
    if _MODELS is not None:
        return _MODELS
    with _MODEL_LOCK:
        if _MODELS is None:
            detector = cv2.FaceDetectorYN.create(str(YUNET_MODEL), "", (320, 320), 0.6, 0.3, 5000)
            recognizer = cv2.FaceRecognizerSF.create(str(SFACE_MODEL), "")
            pad_net = cv2.dnn.readNetFromONNX(str(PAD_MODEL))
            _MODELS = (detector, recognizer, pad_net)
    return _MODELS


def match_live_selfie(qr: SignedQr, frames: list[bytes], expected_turn: str) -> dict:
    return _match_live_selfie(qr.photo, frames, expected_turn)


def match_live_selfie_photo(photo: bytes, frames: list[bytes], expected_turn: str) -> dict:
    """Match against an extracted QR photograph, so the card need not be re-scanned."""
    return _match_live_selfie(photo, frames, expected_turn)


def _match_live_selfie(reference_photo: bytes, frames: list[bytes], expected_turn: str) -> dict:
    if len(frames) != 3 or expected_turn not in ("left", "right"):
        raise VerificationError("A three-frame center, turn, center capture is required.")
    if not YUNET_MODEL.is_file() or not SFACE_MODEL.is_file():
        raise VerificationError("Free local face models are not installed.")
    if not PAD_MODEL.is_file():
        raise VerificationError("Liveness model is not installed.")
    detector, recognizer, pad_net = _models()
    images = [_face_size(_image(frame)) for frame in frames]
    for image in images:
        reason = _quality_reason(image)
        if reason:
            raise VerificationError(reason)
    faces = [_single_face(image, detector) for image in images]
    for image, face in zip(images, faces):
        reason = _face_size_reason(image, face)
        if reason:
            raise VerificationError(reason)
    yaw = [_yaw(face) for face in faces]
    turn = yaw[1] - (yaw[0] + yaw[2]) / 2
    # Saved front-camera JPEGs are not mirrored; a user turn to their left moves the nose right in image coordinates.
    direction_ok = turn >= 0.12 if expected_turn == "left" else turn <= -0.12
    centered = abs(yaw[0] - yaw[2]) <= 0.13 and abs(yaw[0]) <= 0.18 and abs(yaw[2]) <= 0.18
    pad_scores = [_pad_live_probability(pad_net, image, face) for image, face in zip(images, faces)]
    pad_score = min(pad_scores)
    pad_passed = pad_score >= PAD_THRESHOLD
    liveness_passed = bool(direction_ok and centered and pad_passed)
    qr_photo = _reference_image(reference_photo)
    try:
        reference_face = _single_face(qr_photo, detector)
    except VerificationError as exc:
        raise VerificationError(
            "The signed Aadhaar QR photo could not be used for face matching. "
            "Re-upload a clearer Aadhaar QR side."
        ) from exc
    reference_feature = recognizer.feature(recognizer.alignCrop(qr_photo, reference_face))
    selfie_feature = recognizer.feature(recognizer.alignCrop(images[0], faces[0]))
    similarity = float(recognizer.match(reference_feature, selfie_feature, cv2.FaceRecognizerSF_FR_COSINE))
    reason = None
    if not liveness_passed:
        reason = ("Head-turn challenge was not completed."
                  if not (direction_ok and centered)
                  else "Liveness check failed. Use your live camera, not a photo or screen.")
    elif similarity < FACE_THRESHOLD:
        reason = "Selfie face did not match the signed Aadhaar QR photograph."
    return {
        "faceMatchScore": round(max(0.0, min(1.0, similarity)), 4),
        "faceMatchThreshold": FACE_THRESHOLD,
        "livenessPassed": liveness_passed,
        "livenessScore": round(min(1.0, abs(turn) / 0.25), 4),
        "padScore": round(pad_score, 4),
        "matched": bool(liveness_passed and similarity >= FACE_THRESHOLD),
        "reason": reason,
    }
