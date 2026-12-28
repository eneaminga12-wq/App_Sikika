# SIKIKA — Kila Ishara Ina Sauti

A **mobile-first, research-only healthcare communication prototype** for Deaf and hard-of-hearing people in Tanzania. SIKIKA includes a Flutter Android client, a Python/FastAPI service, MediaPipe hand landmark extraction, supervised Random Forest training and a browser workbench for testing on a computer.

**Important:** A hand detector is not a Tanzania Sign Language interpreter. This version recognizes individual, independently trained **static single-hand signs**; moving or two-hand signs, grammar, clinical diagnosis, medical decisions and automated treatment instructions are out of scope. A–Z and healthcare labels are examples of class names only. The actual signs must be verified with qualified Tanzania Sign Language users. No sign-language training dataset or trained classifier is bundled. Every prediction is a suggestion requiring human confirmation.

## Quick start — Windows laptop

1. Install [Python 3.12](https://www.python.org/downloads/) and ensure it is on PATH.
2. Extract this ZIP completely into a regular folder.
3. Double-click **START_BACKEND.bat**. The first run creates a virtual environment, installs the Python libraries and downloads/verifies Google's MediaPipe hand detector.
4. Keep the terminal open. It displays an API token and opens the browser workbench at `http://127.0.0.1:8000/`.
5. Click **Connect**, copy the local token into Settings, and choose **Connect backend**.
6. Open **AI training**. Use verified, consented practice data. Select a label, participant code and training/test split. Capture a camera image or upload JPEG/PNG/WebP files. Do not enter real patient information.

On macOS/Linux, use `python3 tools/start_backend.py` (Python 3.10–3.12). Minimal Linux systems need the EGL libraries (`sudo apt-get install libegl1 libgles2 python3-venv`). To run the isolated backend again, use the same script. The default server is bound to loopback only.

## Flutter Android app (native)

Install [Flutter SDK](https://docs.flutter.dev/get-started/install) and Android Studio, with the Android SDK, emulator and platform tools. Flutter must be on PATH. Use a recent stable SDK (Dart 3.6+). Check:

```sh
flutter doctor
flutter devices
python tools/setup_mobile.py
cd mobile
flutter run
```

On Windows, use **SETUP_MOBILE.bat** to generate Android support and install dependencies. This does not replace the existing Dart sources. The Android platform directory is generated on the development computer because Gradle and Flutter versions vary; it is intentionally not bundled. Start the Python backend first.

### Android emulator

Inside app Settings, use `http://10.0.2.2:8000`, enter the API token printed in the Python terminal, and choose **Connect backend**. Text, phrases and the local conversation work even without connection.

### Android physical device (USB debugging)

Enable USB debugging on your test phone, connect it to the computer, authorize debugging, then:

```sh
adb devices
adb reverse tcp:8000 tcp:8000
cd mobile
flutter run
```

In the app Settings, use `http://127.0.0.1:8000` and the backend token. The server still binds to loopback only, and you do not need to expose a server on the Wi-Fi network. This is development HTTP, enabled only in the Android debug manifest. For production use HTTPS and a secure authenticated API. Do not post the token to GitHub.

To build an installable debug APK on your computer:

```sh
cd mobile
flutter build apk --debug
```

Output: `mobile/build/app/outputs/flutter-apk/app-debug.apk`. This APK is a development client and still needs the running backend. GitHub Actions is configured to validate the Python service and build the Android debug APK as an artifact when the repository is pushed.

## Web app

The hosted web app is the same Flutter interface built for the browser. The Python stack's large OpenCV and MediaPipe dependencies, its need for system EGL libraries, and its local files do not fit the static hosting used here, so `webapp/src/` carries an on-device counterpart of the SIKIKA API:

- the same pinned Google MediaPipe Hand Landmarker file (checked against SHA-256 during the build) and the same landmark normalization;
- the same dataset rules, Random Forest settings and rejection thresholds, implemented in JavaScript, so trained models are not interchangeable with the Python ones;
- up to 1,000 samples stored only in the visitor's browser (IndexedDB). Images are never uploaded. Settings can delete the stored data.

Build it with Node 22. The build downloads Flutter 3.50.4 unless `FLUTTER_BIN` points to an installed SDK.

```sh
npm ci
npm test
npm run build
python3 -m http.server 8080 --bind 127.0.0.1 --directory dist
```

## AI training workflow

1. Partner with a qualified TSL signer/interpreter; choose two **static single-hand** signs that are appropriate for your initial proof of concept.
2. Training: assign actual participants anonymous codes such as `p01`, `p02`. Capture different angles, lighting, camera positions and backgrounds with consent. The minimum is 5 distinct examples per label for at least two labels (for an experiment, not reliable deployment). Collect more varied signers for meaningful evaluation.
3. Testing: use entirely different participants, e.g. `p03`. Select Testing in the UI. The backend prevents a participant code from appearing in both splits and blocks exact duplicate normalized feature vectors.
4. Train model. MediaPipe returns 21 3-D landmarks, normalized relative to the wrist and hand size (63 numerical features). The Random Forest learns only from training examples and is saved locally.
5. Evaluate. Held-out accuracy, rejected samples and a confusion matrix are calculated from actual test examples, not fake statistics. A small held-out test is not evidence of clinical accuracy.
6. On Communicate, start the camera, capture one trained static sign, and review its suggested text. Enable Fingerspell A–Z to append letters, and use the space/delete controls. Use the edit field and **Confirm message**; optionally **Read aloud**. Unknown and low-support inputs are rejected. Changing the training dataset marks the classifier stale until retrained.

For bulk datasets (including downloaded research datasets you have permission to use), arrange the files as:

```text
my_dataset/
  train/p01/A/001.jpg
  train/p01/A/002.jpg
  train/p02/B/001.jpg
  test/p03/A/001.jpg
  test/p03/B/001.jpg
```

Only import verified static signs for the language variant you intend to support. Do **not** use an ASL dataset as proof of TSL recognition; labels cannot establish equivalence. If participant identities are absent, do not invent them or claim they are held-out people. Stop the server first so the import cannot race with training, then:

```sh
cd backend
# Activate the Python environment: Windows .venv\Scripts\activate
# macOS/Linux: source .venv/bin/activate
python import_dataset.py path/to/my_dataset --confirmed-consent-and-labels
python run.py
```

The browser workbench supports exporting the landmark dataset. It deliberately does not accept untrusted serialized models.

## Technology stack

| Layer | Technology |
|---|---|
| Native mobile interface | Flutter / Dart, Material 3, camera, image_picker, flutter_tts, speech_to_text |
| API | Python / FastAPI, Uvicorn, HTTP multipart |
| Computer vision | Google MediaPipe Tasks Hand Landmarker |
| ML | NumPy, scikit-learn Random Forest, nearest-neighbor rejection |
| Data | SQLite (development); local dataset and model files |
| Laptop workbench | HTML, CSS, JavaScript, same API; no simulated predictions |
| Build | Android Flutter debug build; GitHub Actions |

SQLite was chosen for a simple local prototype. PostgreSQL, secure multi-user login, different-device communication, encrypted storage, remote deployment and production system operations are not included. A PostgreSQL migration can be added when ready for approved clinical development; do not use this version for patients.

## API endpoints

All endpoints except `/health`, browser assets and documentation require the local `X-Sikika-Token` header. Interactive documentation: `http://127.0.0.1:8000/docs`.

| Method | Path | Purpose |
|---|---|---|
| GET | /health | Server is up |
| GET | /api/status | Detector, model and dataset status |
| GET | /api/labels | Suggested class labels (not signs) |
| POST | /api/training/sample | Multipart image, label, participant, split and consent |
| POST | /api/training/train | Train classifier |
| POST | /api/training/evaluate | Assess separate test samples |
| GET | /api/training/export | Export normalized features (consent required for collection) |
| POST | /api/ai/predict | Multipart image and consent; recognized suggestion or explicit unavailable/unknown |

## Privacy and security

- Camera frames go only to the configured backend, processed in memory; the upload library may use temporary files during a request. The application does not intentionally retain original images.
- Normalized landmarks and anonymous participant codes remain in the local SQLite database. Landmark features may still be sensitive. Keep the data directory private and follow a consent and deletion process. To delete the research dataset: stop the server, remove `backend/data/landmarks.sqlite3`, `backend/data/gesture_model.joblib` and any self-created exports, then restart. This is permanent; back up only data you're authorized to retain.
- Session messages remain in the app/browser memory, not in the database; do not include real patient details. Role switches are not authenticated user roles or remote chat.
- Optional voice-to-text can use an external device speech provider; user confirmation precedes use. Device language support varies.
- Git ignores data, model binaries, tokens, keystores and generated build files. Only source and tests should be public.
- Never upload untrusted joblib models. A local artifact is created by the application only; local data folder access must be restricted.
- Model vote fraction is not calibrated clinical confidence. Rejecting out-of-distribution samples does not guarantee correctness.

## Validation

```sh
cd backend
python -m pip install -r requirements-test.txt
python download_model.py
python -m unittest discover -s tests -v
```

The automated integration test uses synthetic features only to check software mechanics, persistence, separate test participants, duplicate detection, stale-model handling and unknown results. It does not represent TSL training data or model accuracy. The separate detector check uses the actual MediaPipe package and model and verifies rejection of a blank image. Optionally set `SIKIKA_TEST_HAND_IMAGE` to a consented single-hand photo to check real landmark extraction.

Flutter checks after setup:

```sh
cd mobile
flutter analyze
flutter test
flutter build apk --debug
```

## References

- Hand Landmarker: https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker/python
- Flutter networking: https://docs.flutter.dev/data-and-backend/networking
- Flutter camera plugin: https://pub.dev/packages/camera
- Text-to-speech plugin: https://pub.dev/packages/flutter_tts

For verified TSL vocabulary and collaboration, explore the [SignWiki Tanzania online dictionary](https://tz.signwiki.org/index.php/SignWiki:About); do not scrape or train on it without checking permission and licensing.

Project: SIKIKA — building accessible communication through technology.
