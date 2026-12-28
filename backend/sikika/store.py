"""SQLite stores only normalized landmark features and anonymous participant codes."""
from __future__ import annotations
from pathlib import Path
import hashlib, json, sqlite3, re, threading
from datetime import datetime, timezone
from contextlib import contextmanager
import numpy as np

class DataError(Exception): pass
MAX_SAMPLES = 15000

def sanitize_label(value):
    value = value.strip().upper()
    if not 1 <= len(value) <= 40 or not re.fullmatch(r"[A-Z0-9][A-Z0-9 _'-]*", value):
        raise DataError("Use a short sign label (letters, digits, spaces, hyphens).")
    return value
def sanitize_participant(value):
    value = value.strip().lower()
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{1,29}",value):
        raise DataError("Use an anonymous participant code such as p01, not a name.")
    return value
def valid_feature(feature):
    a = np.asarray(feature, dtype=np.float32)
    if a.shape != (63,) or not np.isfinite(a).all() or float(np.max(np.abs(a)))>1.01:
        raise DataError("Invalid normalized hand features.")
    return a

class Store:
    def __init__(self, path: Path):
        self.path = path
        path.parent.mkdir(parents=True,exist_ok=True)
        self.lock=threading.RLock()
        with self._connect() as db:
            db.execute("""CREATE TABLE IF NOT EXISTS samples (
                id INTEGER PRIMARY KEY, label TEXT NOT NULL, participant TEXT NOT NULL,
                split TEXT NOT NULL CHECK (split IN ('train','test')), feature TEXT NOT NULL,
                feature_hash TEXT UNIQUE NOT NULL, created_at TEXT NOT NULL
            )""")
            db.execute("CREATE TABLE IF NOT EXISTS metadata (id INTEGER PRIMARY KEY CHECK(id=1), revision INTEGER NOT NULL, train_revision INTEGER NOT NULL)")
            db.execute("INSERT OR IGNORE INTO metadata VALUES(1,0,0)")
    @contextmanager
    def _connect(self):
        db=sqlite3.connect(self.path,timeout=10)
        db.row_factory=sqlite3.Row
        try:
            with db: yield db
        finally:
            db.close()
    def add(self,label,participant,split,feature):
        label=sanitize_label(label);participant=sanitize_participant(participant)
        if split not in ('train','test'): raise DataError("Choose training or testing.")
        arr=valid_feature(feature)
        serial=json.dumps(arr.tolist(),separators=(',',':'))
        digest=hashlib.sha256(np.round(arr,4).astype('<f4').tobytes()).hexdigest()
        with self.lock,self._connect() as db:
            db.execute("BEGIN IMMEDIATE")
            prior=db.execute("SELECT DISTINCT split FROM samples WHERE participant=?",(participant,)).fetchall()
            if any(r['split']!=split for r in prior):
                raise DataError("This participant code is already used in the other split. Test with a different person.")
            if db.execute("SELECT COUNT(*) FROM samples").fetchone()[0]>=MAX_SAMPLES:
                raise DataError("Dataset limit reached; export before collecting more.")
            try:
                row=db.execute("INSERT INTO samples(label,participant,split,feature,feature_hash,created_at) VALUES(?,?,?,?,?,?)",(label,participant,split,serial,digest,datetime.now(timezone.utc).isoformat()))
            except sqlite3.IntegrityError as exc:
                raise DataError("Duplicate sample; perform a different example.") from exc
            db.execute("UPDATE metadata SET revision=revision+1,train_revision=train_revision+? WHERE id=1",(1 if split=='train' else 0,))
            return row.lastrowid
    def snapshot(self):
        with self.lock,self._connect() as db:
            db.execute("BEGIN")
            meta=db.execute("SELECT revision,train_revision FROM metadata WHERE id=1").fetchone()
            rows=db.execute("SELECT id,label,participant,split,feature,created_at FROM samples ORDER BY id").fetchall()
            return int(meta['revision']),int(meta['train_revision']),[dict(r,feature=json.loads(r['feature'])) for r in rows]
    def revisions(self):
        with self.lock,self._connect() as db:
            row=db.execute("SELECT revision,train_revision FROM metadata WHERE id=1").fetchone()
            return int(row['revision']),int(row['train_revision'])
    def counts(self):
        with self.lock,self._connect() as db:
            meta=db.execute("SELECT revision,train_revision FROM metadata WHERE id=1").fetchone()
            by_label=db.execute("SELECT label,split,COUNT(*) as n FROM samples GROUP BY label,split").fetchall()
            participants=db.execute("SELECT split,COUNT(DISTINCT participant) as n FROM samples GROUP BY split").fetchall()
        classes={}
        for r in by_label:
            entry=classes.setdefault(r['label'],{'label':r['label'],'train':0,'test':0})
            entry[r['split']]=int(r['n'])
        totals={r['split']:int(r['n']) for r in participants}
        return {'revision':int(meta['revision']),'train_revision':int(meta['train_revision']),
            'train_count':sum(r['train'] for r in classes.values()),
            'test_count':sum(r['test'] for r in classes.values()),
            'train_participants':totals.get('train',0),'test_participants':totals.get('test',0),
            'labels':sorted(classes.values(),key=lambda r:r['label'])}
