"""Fetch Google's pinned MediaPipe hand detection model (not a sign classifier)."""
import hashlib, urllib.request, pathlib, zipfile
URL="https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task"
SHA="fbc2a30080c3c557093b5ddfc334698132eb341044ccee322ccf8bcf3607cde1"
path=pathlib.Path(__file__).resolve().parent/'assets'/'hand_landmarker.task'
path.parent.mkdir(exist_ok=True)
def valid(p):
    return p.exists() and hashlib.sha256(p.read_bytes()).hexdigest()==SHA
if valid(path): print("MediaPipe detector already downloaded.")
else:
    print("Downloading pinned Google MediaPipe hand detector...")
    tmp=path.with_suffix('.part')
    try:
        with urllib.request.urlopen(URL,timeout=90) as response, tmp.open('wb') as out:
            out.write(response.read(16*1024*1024+1))
        if not valid(tmp) or not zipfile.is_zipfile(tmp): raise RuntimeError("Model verification failed; do not use the downloaded file.")
        tmp.replace(path); print("Detector verified.")
    finally:
        tmp.unlink(missing_ok=True)
