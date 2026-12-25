# Sunny Reel

Máy quay phim cầm tay kiểu cũ: camera thật hiện trong màn hình lật, chụp ảnh, quay phim, vẽ tranh rồi ghép thành phim mùa hè. Flutter 3.50.3, chạy Android và iOS.

- Test (Windows chặn flutter_tester nên chạy bằng Chrome): `flutter test --no-pub --platform chrome`
- Bản Android: `flutter build apk --release --split-per-abi --target-platform android-arm64`
- Bản iOS: `docs/TESTFLIGHT.md`
- Vẽ lại hình: `tool/art/draw.py`; làm lại nhạc: `tool/audio/make.py`
