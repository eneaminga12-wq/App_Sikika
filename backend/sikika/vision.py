"""MediaPipe Hand Landmarker adapter. Images are decoded and used in memory only."""
from __future__ import annotations
from io import BytesIO
from pathlib import Path
from threading import RLock
import numpy as np
from PIL import Image, ImageOps, UnidentifiedImageError

MAX_BYTES = 8 * 1024 * 1024
FEATURES = 63
class VisionError(Exception): pass
class VisionUnavailable(VisionError): pass
class InvalidImage(VisionError): pass
class NoSingleHand(VisionError): pass

def normalize(points, handedness: str) -> np.ndarray:
    """Relative to wrist, scale by max joint distance; canonicalize left hands.
    Deliberately retains orientation because rotating a sign can affect meaning.
    """
    p = np.array(points, dtype=np.float32)
    if p.shape != (21, 3) or not np.isfinite(p).all():
        raise NoSingleHand("Invalid hand landmarks.")
    p -= p[0].copy()
    scale = float(np.max(np.linalg.norm(p, axis=1)))
    if scale < 1e-5:
        raise NoSingleHand("Hand is too small or unclear. Try again.")
    p /= scale
    if handedness.lower() == "left":
        p[:, 0] *= -1
    return p.reshape(FEATURES)

class HandDetector:
    def __init__(self, model_path: Path):
        self.path = model_path
        self._landmarker = None
        self._mp = None
        self.lock = RLock()
    def _initialize(self):
        with self.lock:
            if self._landmarker is None:
                if not self.path.is_file():
                    raise VisionUnavailable("Hand detector file is missing. Run the setup script.")
                try:
                    import mediapipe as mp
                    options = mp.tasks.vision.HandLandmarkerOptions(
                        base_options=mp.tasks.BaseOptions(model_asset_path=str(self.path)),
                        running_mode=mp.tasks.vision.RunningMode.IMAGE,
                        num_hands=2, min_hand_detection_confidence=.55,
                        min_hand_presence_confidence=.55
                    )
                    self._landmarker = mp.tasks.vision.HandLandmarker.create_from_options(options)
                    self._mp = mp
                except Exception as exc:
                    raise VisionUnavailable("MediaPipe could not initialize. Check dependencies and model file.") from exc
    def close(self):
        with self.lock:
            if self._landmarker is not None:
                self._landmarker.close()
                self._landmarker=None
                self._mp=None
    def ready(self):
        try:
            self._initialize()
            return True
        except VisionUnavailable:
            return False
    def extract(self, raw: bytes):
        if not raw or len(raw) > MAX_BYTES:
            raise InvalidImage("Choose an image smaller than 8 MB.")
        try:
            with Image.open(BytesIO(raw)) as img:
                if img.width * img.height > 24_000_000:
                    raise InvalidImage("Image is too large. Choose a smaller photo.")
                img = ImageOps.exif_transpose(img).convert("RGB")
                img.thumbnail((1280, 1280))
                rgb = np.ascontiguousarray(np.array(img, dtype=np.uint8))
        except (UnidentifiedImageError, OSError, Image.DecompressionBombError) as exc:
            raise InvalidImage("Not a supported image. Use JPEG or PNG.") from exc
        self._initialize()
        with self.lock:
            try:
                result = self._landmarker.detect(self._mp.Image(image_format=self._mp.ImageFormat.SRGB, data=rgb))
            except Exception as exc:
                raise InvalidImage("MediaPipe could not process this image.") from exc
        if len(result.hand_landmarks) != 1:
            raise NoSingleHand("Show exactly one clearly visible hand. Moving or two-hand signs are not supported.")
        landmarks = result.hand_landmarks[0]
        # Adjust for aspect ratio to preserve actual image geometry. MediaPipe z follows the x scale.
        h, w = rgb.shape[:2]
        pts = [(lm.x*w, lm.y*h, lm.z*w) for lm in landmarks]
        handedness = result.handedness[0][0].category_name if result.handedness and result.handedness[0] else "unknown"
        feature = normalize(pts, handedness)
        return feature, handedness
