# Rattel Flutter test app (v2) — build instructions

Test screen: one button downloads the tiny Tarteel Quran model once,
stores it permanently in getApplicationSupportDirectory()/rattel-model
(path_provider; existing files with exact sizes are not re-downloaded),
creates the sherpa_onnx OfflineRecognizer in a separate isolate
(Isolate.run), transcribes assets/test.wav (Alafasy, Al-Mulk ayah 1)
and prints 4 lines in Arabic: download OK / files ready with total
size / recognizer OK / text + ms. Download progress % is shown.

Model size (exact): 12,926,479 + 89,846,458 + 816,730
= 103,589,667 bytes (98.8 MiB, ~103.6 MB).
Files: tiny-ar-quran-encoder.int8.onnx, tiny-ar-quran-decoder.int8.onnx,
tiny-ar-quran-tokens.txt from HuggingFace Synthesium/quran-whisper-sherpa-onnx.

Verified on host with sherpa-onnx 2.0.4 on the same WAV:
text = تَبَارَكَ الَّذِي بِيَدِهِ الْمُلْكُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ
decode ~1.2s (tiny).

## Versions (pinned)
- Flutter 3.50.3 stable (Dart 3.14.3), Java 17 (temurin)
- Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20
- NDK 26.3.11579264, build-tools 36.0.0, compileSdk 34, targetSdk 34
- sherpa_onnx: ^2.0.4, path_provider: ^2.1.5

## Build locally
flutter pub get
flutter build apk --release --target-platform android-arm,android-arm64 --no-tree-shake-icons

Verify: unzip -l build/app/outputs/flutter-apk/app-release.apk | grep lib/
Expect lib/arm64-v8a/ and lib/armeabi-v7a/ with libsherpa-onnx-c-api.so,
libsherpa-onnx-cxx-api.so, libonnxruntime.so, libflutter.so, libapp.so.

## GitHub Actions
.github/workflows/build-apk.yml builds on ubuntu-latest, verifies both
lib/arm64-v8a/ and lib/armeabi-v7a/ exist (fails the job otherwise),
and uploads the APK as the "rattel-apk" artifact.
Note: if the repo is public, GitHub Actions is free; if private, it
consumes minutes from the account's monthly allowance.

<!-- ci trigger -->

Rattel v1.1.0: full app (onboarding, mushaf, tasmee, review, progress, settings).
