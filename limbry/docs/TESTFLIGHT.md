# Limbry: đưa lên TestFlight

Bản 1.0.0. Trước hết tạo App ID `com.honghoa.limbry` trên developer.apple.com, rồi tạo app mới trong App Store Connect. Tên app chỉ chắc chắn giữ được khi tạo xong ở bước này.

## Cách 1: máy Mac có Xcode

Cần Flutter 3.50.3 trở lên. Trong thư mục repo trên Mac:

    git pull
    cd limbry
    flutter pub get
    flutter build ios --release --config-only
    open ios/Runner.xcworkspace

Trong Xcode: Runner > Signing & Capabilities, chọn Team. Chọn Any iOS Device (arm64), rồi Product > Archive > Distribute App > App Store Connect.

Mỗi lần tải lên phải tăng số sau dấu `+` ở dòng `version` trong `pubspec.yaml`.

## Cách 2: Codemagic

Nên chạy workflow `Limbry (thử biên dịch iOS)` trước: chỉ xem code có biên dịch được không, chưa cần tài khoản Apple.

Dùng chung khóa `asc_key` với các app khác (cách tạo: `ipig_eat_coin/docs/TESTFLIGHT.md`). Tạo thêm profile App Store cho `com.honghoa.limbry`, rồi chạy workflow `Limbry (TestFlight)`.

## Cài và thử

- [ ] Đi hết phần giới thiệu, tắt hẳn rồi mở lại xem dữ liệu còn không
- [ ] Tập trọn một bài: tiếng bíp nghe được khi đang mở nhạc, màn hình không tắt, có cuộc gọi thì tự dừng
- [ ] Mở vài động tác, xem đúng và sai cạnh nhau, bật chậm
- [ ] Bật cả ba loại nhắc, đặt giờ gần nhất, chờ thông báo
- [ ] Chơi Life Up vài ngày: tập, làm việc, hẹn hò
- [ ] Đặt tuổi 16: không còn số calo ở đâu cả
- [ ] Chữ to nhất trong Cài đặt iPhone, và thử iPad
- [ ] Mua thử 3 gói và Restore (phải tạo 3 gói trước; mua trong TestFlight không mất tiền)
