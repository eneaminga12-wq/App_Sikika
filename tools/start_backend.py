"""Create the isolated Python environment, fetch verified assets, and launch SIKIKA."""
from pathlib import Path
import hashlib, os, subprocess, sys, venv

ROOT=Path(__file__).resolve().parents[1]
BACKEND=ROOT/'backend'
ENV=BACKEND/'.venv'
PY=ENV/('Scripts/python.exe' if os.name=='nt' else 'bin/python')
def run(*args):
    subprocess.run([str(a) for a in args],cwd=BACKEND,check=True)
def main():
    if not ((3,10)<=sys.version_info[:2]<=(3,12)):
        raise SystemExit("Use Python 3.10–3.12 (Python 3.12 recommended).")
    if not PY.exists():
        print("Creating Python environment…",flush=True);venv.EnvBuilder(with_pip=True).create(ENV)
    marker=ENV/'sikika-requirements.sha256'
    digest=hashlib.sha256((BACKEND/'requirements.txt').read_bytes()).hexdigest()
    if not marker.exists() or marker.read_text()!=digest:
        print("Installing backend libraries…",flush=True)
        run(PY,'-m','pip','install','-r',BACKEND/'requirements.txt')
        marker.write_text(digest)
    run(PY,BACKEND/'download_model.py')
    run(PY,BACKEND/'run.py',*sys.argv[1:])
if __name__=='__main__':main()
