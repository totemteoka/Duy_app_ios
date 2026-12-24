# Blur Pic & Censor My Photo

Làm lại bằng Flutter (v2.0.0) cho app cũ trên App Store: ID `992043277`, bundle `com.honghoa.blurcensor`.

- `lib/models/edit_state.dart`: dữ liệu chỉnh sửa, bất biến (Undo = quay lại bản cũ).
- `lib/engine/`: ảnh hiệu ứng, vẽ và xuất file. Xem trước và file lưu ra dùng chung một hàm vẽ.
- `lib/services/vision.dart` + `ios/Runner/AppDelegate.swift`: tìm mặt, mắt, chữ, mã QR và tách nền bằng Apple Vision, đọc GPS trong ảnh, chạy trên máy.
- `lib/video/` + `ios/Runner/VideoChannel.swift`: tìm và bám mặt trong video, xuất video đã che.
- `lib/screens/check_screen.dart`: Privacy Check.
- `lib/services/store_backend.dart`, `premium_service.dart`: gói PRO mua thẳng qua StoreKit 2.
- App chỉ chạy màn hình dọc (Info.plist, AndroidManifest.xml, main.dart).

Bản Android để chạy thử: đủ mọi tính năng, dùng ML Kit và Media3 (`android/app/src/main/kotlin/`). Công thức che trong `CensorEffect.kt` và `VideoChannel.swift` phải giống nhau.

## Test

    flutter test

Máy Windows bật Smart App Control chặn `flutter_tester.exe`; khi đó chạy test trên máy ảo:

    flutter run -d 127.0.0.1:5555 -t tool/device_tests.dart

Thêm `--dart-define=NATIVE=true` để chạy riêng phần nhận diện và xuất video thật (`tool/native_tests.dart`).

Ba gói PRO với cửa hàng giả lập, tự bấm mua, hủy, chờ duyệt, gia hạn, hoàn tiền, hết hạn:

    flutter run -d 127.0.0.1:5555 -t tool/store_demo.dart

Nộp App Store: xem `docs/APP_STORE_SUBMISSION.md`.
