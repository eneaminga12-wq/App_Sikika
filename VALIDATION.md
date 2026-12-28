# Validation performed
- Python source compiles.
- JavaScript syntax check passed.
- Real MediaPipe 0.10.35 model downloaded from Google's pinned asset URL and SHA-256 validated.
- Actual detector initialized, rejected a blank image, and extracted 63 values from a public Google single-hand detector test image. This is not evidence of TSL classifier accuracy; no image or extracted landmarks are distributed.
- Six unittest checks passed, including API authorization, training prerequisites, split separation, duplicate rejection, persisted model, test evaluation and unknown/stale rejection. Those training tests use synthetic arrays only to verify software behavior, not to train an included sign classifier.
- Dart SDK 3.14.5 parsed and formatted Flutter source and test files successfully. Full Flutter compile, widget test and APK build require Flutter SDK and Android SDK (not available in the authoring environment). GitHub Actions workflow defines these checks; it has not yet run.
- Backend workbench HTML served through FastAPI TestClient; cloud browser visual QA could not connect to the local development server. Webcam, mobile permission dialogs and device speech engines must be tested on an actual development device.
- No verified Tanzania Sign Language dataset included; collect consented, labeled static signs with qualified TSL users before relying on recognition.
