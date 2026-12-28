"""Real RandomForest training with an explicit out-of-distribution rejection rule."""
from __future__ import annotations
from pathlib import Path
from threading import RLock
from datetime import datetime,timezone
import os, uuid
import numpy as np
import joblib
from sklearn.ensemble import RandomForestClassifier
from sklearn.neighbors import NearestNeighbors
from .store import DataError,valid_feature

MIN_PER_LABEL=5
MODEL_SCHEMA="sikika-mediapipe-static-v1"

class Model:
    def __init__(self,path:Path):
        self.path=path
        self.lock=RLock()
        self.artifact=None
        self.load_error=False
        if path.exists():
            try:
                # Only load model saved by this local application. Never accept uploaded joblib files.
                candidate=joblib.load(path)
                if candidate.get('schema')!=MODEL_SCHEMA: raise ValueError("Wrong model schema")
                self.artifact=candidate
            except Exception:
                self.load_error=True
    def status(self,train_revision):
        with self.lock:
            a=self.artifact
            return {'trained':bool(a),'stale':bool(a and a['train_revision']!=train_revision),
                    'model_version':a['version'] if a else None,
                    'trained_labels':list(a['classifier'].classes_) if a else [],
                    'trained_samples':a['samples'] if a else 0,
                    'model_load_error':self.load_error}
    def train(self,rows,train_revision):
        train=[r for r in rows if r['split']=='train']
        labels=sorted({r['label'] for r in train})
        if len(labels)<2: raise DataError("Collect at least two different verified sign labels.")
        for label in labels:
            if sum(r['label']==label for r in train)<MIN_PER_LABEL:
                raise DataError(f"Collect at least {MIN_PER_LABEL} training examples of {label}.")
        x=np.stack([valid_feature(r['feature']) for r in train])
        y=np.array([r['label'] for r in train])
        classifier=RandomForestClassifier(n_estimators=180,random_state=42,class_weight="balanced_subsample",n_jobs=1,min_samples_leaf=1)
        classifier.fit(x,y)
        # Each class's distance rejection limit derives only from its training examples.
        neighbors={}; thresholds={}
        for label in labels:
            subset=x[y==label]
            nn=NearestNeighbors(n_neighbors=2,metric='euclidean').fit(subset)
            distance=nn.kneighbors(subset,n_neighbors=2)[0][:,1]
            thresholds[label]=float(np.clip(np.quantile(distance,.90)*1.65,.12,1.8))
            neighbors[label]=nn
        artifact={'schema':MODEL_SCHEMA,'classifier':classifier,'neighbors':neighbors,'thresholds':thresholds,
                  'train_revision':train_revision,'version':uuid.uuid4().hex[:12],'samples':len(train),
                  'created_at':datetime.now(timezone.utc).isoformat()}
        with self.lock:
            self.path.parent.mkdir(parents=True,exist_ok=True)
            tmp=self.path.with_suffix('.tmp')
            joblib.dump(artifact,tmp,compress=3)
            os.replace(tmp,self.path)
            self.artifact=artifact;self.load_error=False
        return self.status(train_revision)
    def predict(self,feature,train_revision):
        x=valid_feature(feature).reshape(1,-1)
        with self.lock:
            a=self.artifact
            if not a: return {'recognized':False,'label':None,'reason':'model_not_trained','score':None}
            if a['train_revision']!=train_revision:
                return {'recognized':False,'label':None,'reason':'model_stale','score':None}
            probabilities=a['classifier'].predict_proba(x)[0]
            i=int(np.argmax(probabilities));label=str(a['classifier'].classes_[i]);score=float(probabilities[i])
            distance=float(a['neighbors'][label].kneighbors(x,n_neighbors=1)[0][0,0])
            accepted=score>=.68 and distance<=a['thresholds'][label]
            return {'recognized':accepted,'label':label if accepted else None,'reason':'match' if accepted else 'uncertain',
                    'score':round(score,3),'score_description':'Random Forest vote fraction; not calibrated confidence.',
                    'requires_confirmation':True,'model_version':a['version']}
    def evaluate(self,rows,train_revision):
        status=self.status(train_revision)
        if not status['trained'] or status['stale']: raise DataError("Train or retrain the current dataset first.")
        tests=[r for r in rows if r['split']=='test']
        if not tests: raise DataError("Collect separate test examples from participant codes not used for training.")
        matrix={};correct=0;rejected=0
        for r in tests:
            pred=self.predict(r['feature'],train_revision)
            actual=r['label'];guess=pred['label'] or 'UNKNOWN'
            row=matrix.setdefault(actual,{})
            row[guess]=row.get(guess,0)+1
            correct+=guess==actual;rejected+=not pred['recognized']
        return {'total':len(tests),'correct':correct,'accuracy':correct/len(tests),'rejected':rejected,
                'test_participants':len({r['participant'] for r in tests}),'matrix':matrix,
                'model_version':status['model_version'],
                'note':'Held-out sample result, not clinical accuracy. Use verified signs and varied signers.'}
