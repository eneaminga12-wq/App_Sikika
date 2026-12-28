"""FastAPI service. Default launcher binds to loopback and requires a local API token."""
from __future__ import annotations
from pathlib import Path
import os, secrets, threading
from contextlib import asynccontextmanager
from fastapi import FastAPI, UploadFile, File, Form, Header, HTTPException, Depends
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles
from .vision import HandDetector, VisionUnavailable, InvalidImage, NoSingleHand, MAX_BYTES
from .store import Store,DataError
from .model import Model,MIN_PER_LABEL

ROOT=Path(__file__).resolve().parent.parent
KNOWN_LABELS=list("ABCDEFGHIJKLMNOPQRSTUVWXYZ")+["HELP","YES","NO","WATER","PAIN","DOCTOR","MEDICINE","EMERGENCY","STOP","FOOD","TOILET","THANK YOU"]
# Text mappings only. These are not examples or verification of Tanzania Sign Language signs.
TRANSLATIONS={"HELP":"NISAIDIE","YES":"NDIYO","NO":"HAPANA","WATER":"MAJI","PAIN":"MAUMIVU","DOCTOR":"DAKTARI",
              "MEDICINE":"DAWA","EMERGENCY":"DHARURA","STOP":"SIMAMA","FOOD":"CHAKULA","TOILET":"CHOONI","THANK YOU":"ASANTE"}

def create_app(data_dir:Path|None=None, detector=None, api_token:str|None=None):
    root=data_dir or Path(os.environ.get('SIKIKA_DATA_DIR',ROOT/'data'))
    token=api_token or os.environ.get('SIKIKA_API_TOKEN') or secrets.token_urlsafe(24)
    store=Store(root/'landmarks.sqlite3')
    model=Model(root/'gesture_model.joblib')
    detector=detector or HandDetector(ROOT/'assets'/'hand_landmarker.task')
    action_lock=threading.RLock()
    @asynccontextmanager
    async def lifespan(_app):
        yield
        if hasattr(detector,'close'): detector.close()
    app=FastAPI(lifespan=lifespan,title="SIKIKA API",version="1.0.0",description="Experimental static single-hand sign recognition. No clinical use.",docs_url="/docs",redoc_url=None)
    app.state.local_token=token
    def authorize(x_sikika_token:str=Header(default="")):
        if not secrets.compare_digest(x_sikika_token.encode(),token.encode()):
            raise HTTPException(status_code=401,detail="Invalid local API token. Copy the token from the backend terminal into Settings.")
    def status():
        counts=store.counts()
        return {**counts,**model.status(counts['train_revision']),'detector_ready':detector.ready(),
                'min_per_label':MIN_PER_LABEL,'experimental':True}
    @app.get('/health')
    def health():
        return {'status':'ok','app':'SIKIKA','version':'1.0.0','experimental':True}
    @app.get('/api/status',dependencies=[Depends(authorize)])
    def get_status():
        return status()
    @app.get('/api/labels',dependencies=[Depends(authorize)])
    def labels():
        return {'labels':KNOWN_LABELS,'note':'Labels only; verify every sign with Tanzania Sign Language users. Static one-hand signs only.'}
    def feature_from_upload(image):
        if image.content_type not in ('image/jpeg','image/png','image/webp','application/octet-stream'):
            raise HTTPException(415,"Use a JPEG, PNG or WebP image.")
        try:
            raw=image.file.read(MAX_BYTES+1)
            if len(raw)>MAX_BYTES: raise InvalidImage("Image exceeds 8 MB.")
            return detector.extract(raw)
        except VisionUnavailable as exc: raise HTTPException(503,str(exc)) from exc
        except InvalidImage as exc: raise HTTPException(422,str(exc)) from exc
        finally:
            image.file.close()
    @app.post('/api/training/sample',dependencies=[Depends(authorize)])
    def sample(image:UploadFile=File(...),label:str=Form(...),participant:str=Form(...),split:str=Form(...),consent:bool=Form(...)):
        if not consent: raise HTTPException(400,"Consent and sign-label verification are required.")
        try:
            feature,hand=feature_from_upload(image)
            with action_lock:
                sample_id=store.add(label,participant,split,feature)
                counts=store.counts()
            return {'saved':True,'sample_id':sample_id,'handedness':hand,**counts}
        except (DataError,NoSingleHand) as exc: raise HTTPException(422,str(exc)) from exc
    @app.post('/api/training/train',dependencies=[Depends(authorize)])
    def train():
        try:
            with action_lock:
                _,rev,rows=store.snapshot()
                return model.train(rows,rev)
        except DataError as exc: raise HTTPException(422,str(exc)) from exc
    @app.post('/api/training/evaluate',dependencies=[Depends(authorize)])
    def evaluate():
        try:
            with action_lock:
                _,rev,rows=store.snapshot()
                return model.evaluate(rows,rev)
        except DataError as exc: raise HTTPException(422,str(exc)) from exc
    @app.get('/api/training/export',dependencies=[Depends(authorize)])
    def export():
        rev,train_rev,rows=store.snapshot()
        return {'schema':'sikika-landmarks-v1','revision':rev,'train_revision':train_rev,'samples':rows,
                'warning':'Use consented research data only; anonymized landmark features can still be sensitive.'}
    @app.post('/api/ai/predict',dependencies=[Depends(authorize)])
    def predict(image:UploadFile=File(...),consent:bool=Form(...)):
        if not consent: raise HTTPException(400,"Consent is required to process a camera image.")
        _,rev=store.revisions()
        state=model.status(rev)
        if not state['trained'] or state['stale']:
            image.file.close()
            return {'recognized':False,'label':None,'reason':'model_stale' if state['stale'] else 'model_not_trained','score':None}
        try:
            feature,hand=feature_from_upload(image)
        except NoSingleHand as exc:
            return {'recognized':False,'label':None,'reason':'no_single_hand','message':str(exc),'score':None}
        with action_lock:
            _,current_rev=store.revisions()
            result=model.predict(feature,current_rev)
        result['handedness']=hand
        if result.get('label'):
            result['text_en']=result['label']
            result['text_sw']=TRANSLATIONS.get(result['label'],result['label'])
        return result
    if (ROOT/'web'/'index.html').exists():
        app.mount('/static',StaticFiles(directory=ROOT/'web'),name='static')
        @app.get('/',include_in_schema=False)
        def web():
            return FileResponse(ROOT/'web'/'index.html',headers={'Cache-Control':'no-store'})
    return app
