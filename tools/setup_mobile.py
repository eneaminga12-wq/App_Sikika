"""Generate standard Android platform scaffolding without replacing Flutter source."""
from pathlib import Path
import re, shutil, subprocess, sys, tempfile
ROOT=Path(__file__).resolve().parents[1]
MOBILE=ROOT/'mobile'
flutter=shutil.which('flutter') or shutil.which('flutter.bat')
if not flutter: raise SystemExit("Flutter SDK is not on PATH. Install Flutter and Android Studio; see README.")
def run(*args,cwd=None):
    subprocess.run([flutter,*args],cwd=cwd,check=True,shell=False)
def patch_manifest():
    main=MOBILE/'android/app/src/main/AndroidManifest.xml'
    s=main.read_text(encoding='utf-8')
    perms=['android.permission.INTERNET','android.permission.CAMERA','android.permission.RECORD_AUDIO']
    for name in perms:
        if name not in s:
            s=s.replace('<application','<uses-permission android:name="'+name+'" />\n    <application',1)
    intents=['android.speech.RecognitionService','android.intent.action.TTS_SERVICE']
    if '<queries>' not in s: s=s.replace('</manifest>','    <queries>\n    </queries>\n</manifest>')
    for action in intents:
        if action not in s:
            s=s.replace('</queries>','    <intent><action android:name="'+action+'" /></intent>\n    </queries>')
    # Use a readable Android app name.
    s=s.replace('android:label="sikika"','android:label="SIKIKA"')
    main.write_text(s,encoding='utf-8')
    debug=MOBILE/'android/app/src/debug/AndroidManifest.xml'
    d=debug.read_text(encoding='utf-8')
    if 'usesCleartextTraffic' not in d:
        if '<application' in d:
            d=d.replace('<application','<application android:usesCleartextTraffic="true"',1)
        else:
            d=d.replace('</manifest>','    <application android:usesCleartextTraffic="true" />\n</manifest>')
    debug.write_text(d,encoding='utf-8')
    # Modern Android Flutter template uses Kotlin gradle config. Also handle legacy Groovy.
    for gradle in (MOBILE/'android/app/build.gradle.kts',MOBILE/'android/app/build.gradle'):
        if gradle.exists():
            g=gradle.read_text()
            g=re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion','minSdk = 24',g)
            g=re.sub(r'minSdkVersion\s+flutter\.minSdkVersion','minSdkVersion 24',g)
            gradle.write_text(g)
def main():
    if not (MOBILE/'android').exists():
        print("Generating Android project (your lib/ and pubspec stay unchanged)…",flush=True)
        with tempfile.TemporaryDirectory() as temp:
            project=Path(temp)/'sikika'
            run('create','--platforms=android','--project-name','sikika','--org','tz.sikika','--no-pub',str(project))
            shutil.copytree(project/'android',MOBILE/'android')
            if (project/'.metadata').exists(): shutil.copy2(project/'.metadata',MOBILE/'.metadata')
    patch_manifest()
    run('pub','get',cwd=MOBILE)
    print("Ready. In mobile/: flutter run (or flutter build apk --debug).")
if __name__=='__main__':main()
