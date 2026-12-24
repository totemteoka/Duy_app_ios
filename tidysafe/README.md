# TidySafe

App iOS dọn ảnh, nén video, gộp danh bạ, xóa lịch cũ và cất ảnh riêng tư. Mọi thứ xử lý trên máy, không có server.

- `lib/models`: thuật toán gom ảnh và liên hệ trùng
- `lib/services`: kho dữ liệu; `device.dart` là cầu nối sang Swift trong `ios/Runner`
- `ios/TidyWidget`: widget dung lượng
- `tool/make_icon.py`: vẽ icon; sau đó chạy `dart run flutter_launcher_icons`

Test: `flutter test`. Nếu Windows chặn `flutter_tester.exe` (Smart App Control) thì chép `canvaskit.js` và `canvaskit.wasm`, cùng hai thư mục `chromium` và `webparagraph`, từ `<flutter>/bin/cache/flutter_web_sdk/canvaskit` vào `test/canvaskit`, rồi chạy `flutter test --platform chrome`.

## Android

Phần máy nằm trong `android/app/src/main/kotlin/com/honghoa/tidysafe/`. Bản Android xóa ảnh vào thùng rác 30 ngày trên Android 11 trở lên; máy cũ hơn xóa hẳn và có hỏi lại.

- Ảnh Zalo/WhatsApp/Telegram: Android nhận theo thư mục. iOS không cho biết app nào lưu ảnh, nên chỉ nhận được ảnh nằm trong album mang tên app; không có album thì mục này tự ẩn.
- File sao lưu két dùng chung cho cả hai hệ. Sửa `VaultFile.kt` thì phải sửa `VaultFile.swift` theo, và ngược lại. Hai bộ test cùng đọc một bản mẫu.
- Tệp sao lưu `.tidysafe`: định dạng và mã hóa nằm trong `VaultFile.kt`. Đã phát hành thì đừng đổi định dạng mà không giữ cách đọc bản cũ. Quên mật khẩu là không khôi phục được.
- Trình quét là của Google Play services, tải về ở lần dùng đầu nên lúc đó cần mạng.
- Test phần mã hóa: `cd android`, đặt `JAVA_HOME` là thư mục `jbr` của Android Studio, chạy `gradlew :app:testDebugUnitTest`.
- Thử giao diện PRO: thêm `--dart-define=FAKE_PREMIUM=true` khi build debug (bản release bỏ qua cờ này).
- Thử trên BlueStacks: bật ADB trong cài đặt BlueStacks, `adb connect 127.0.0.1:5555`, rồi `flutter build apk --debug --target-platform android-x64,android-arm64` và `adb install -r build/app/outputs/flutter-apk/app-debug.apk`.
- Bản release: Smart App Control chặn công cụ biên dịch x64 trên máy Windows này, nên dùng `flutter build apk --release --split-per-abi --target-platform android-arm64`. Đừng bỏ `--split-per-abi`: gói gộp chỉ có arm64 sẽ sập ngay khi mở trên máy x86 hoặc ARM 32-bit.
- Trước khi lên Google Play: tạo khóa ký riêng (hiện ký bằng khóa debug), tạo ba gói đăng ký, và khai báo lý do cần quyền ảnh/video trong Play Console.

Đưa lên store: `docs/TESTFLIGHT.md`, `docs/APP_STORE_SUBMISSION.md`.
