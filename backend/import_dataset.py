"""Import consented JPEG/PNG/WebP images using train|test/participant_code/LABEL/image.jpg."""
import argparse
from pathlib import Path
from sikika.vision import HandDetector,VisionError
from sikika.store import Store,DataError
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('dataset',type=Path)
p.add_argument('--confirmed-consent-and-labels',action='store_true',required=True)
args=p.parse_args()
root=Path(__file__).resolve().parent
detector=HandDetector(root/'assets'/'hand_landmarker.task')
if not detector.ready(): raise SystemExit("Install requirements and run download_model.py first.")
store=Store(root/'data'/'landmarks.sqlite3')
ok=skipped=0
for file in sorted(args.dataset.glob('*/*/*/*')):
    if not file.is_file() or file.suffix.lower() not in ('.jpg','.jpeg','.png','.webp'): continue
    split,participant,label,_=file.relative_to(args.dataset).parts
    if split not in ('train','test'): continue
    try:
        feature,_=detector.extract(file.read_bytes())
        store.add(label,participant,split,feature);ok+=1
    except (VisionError,DataError) as exc:
        skipped+=1;print(f"Skipped {file.name}: {exc}")
print(f"Imported: {ok}; skipped: {skipped}")
print(store.counts())
