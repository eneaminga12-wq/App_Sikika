"""Run the backend privately on the development computer."""
import os, secrets, argparse, webbrowser, threading
import uvicorn
from sikika.api import create_app
def main():
    p=argparse.ArgumentParser()
    p.add_argument('--port',type=int,default=8000)
    p.add_argument('--no-browser',action='store_true')
    args=p.parse_args()
    token=os.environ.get('SIKIKA_API_TOKEN') or secrets.token_urlsafe(24)
    app=create_app(api_token=token)
    print('\nSIKIKA research backend')
    print(f'Local URL: http://127.0.0.1:{args.port}/')
    print('API token (copy this into app Settings):', token,flush=True)
    print('Only connect on this device or Android USB debugging. No real patient information.',flush=True)
    if not args.no_browser: threading.Timer(1.2,lambda:webbrowser.open(f'http://127.0.0.1:{args.port}/')).start()
    uvicorn.run(app,host='127.0.0.1',port=args.port,access_log=False)
if __name__=='__main__': main()
