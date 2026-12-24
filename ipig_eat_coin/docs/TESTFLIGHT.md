# iPig: đưa lên TestFlight

Bản 2.0.0, build 20. Chọn một trong hai cách.

## Cách 1: máy Mac có Xcode (đã dùng cho Blur Pic)

Cần Flutter 3.50.3 trở lên, không cần `pod install`. Trong thư mục repo trên Mac:

    git pull
    cd ipig_eat_coin
    flutter pub get
    flutter build ios --release --config-only
    open ios/Runner.xcworkspace

Trong Xcode: Runner > Signing & Capabilities, chọn Team đang giữ app iPig Eat Coin. Chọn Any iOS Device (arm64), rồi Product > Archive > Distribute App > App Store Connect.

Mỗi lần tải lên phải tăng số sau dấu `+` ở dòng `version` trong `pubspec.yaml`.

## Cách 2: Codemagic, bấm từ web

1. App Store Connect > Users and Access > Integrations > App Store Connect API: tạo khóa quyền App Manager. File `.p8` chỉ tải được một lần, đừng đưa vào repo.
2. codemagic.io: đăng nhập, nối GitHub, thêm repo `Duy_app_ios`.
3. Codemagic > Team settings > Integrations: thêm khóa trên, đặt tên đúng là `asc_key`.
4. Codemagic > Code signing identities: tạo hoặc tải lên chứng chỉ Apple Distribution.
5. developer.apple.com > Profiles: tạo profile App Store cho `com.nicepeople.voicechanger` với chứng chỉ đó, rồi bấm lấy profile về ở Codemagic.
6. Start new build > nhánh `main` > workflow `iPig (TestFlight)`.

## Cài và thử

App Store Connect > iPig Eat Coin > TestFlight > Internal Testing: thêm Apple ID của mình, rồi cài bằng app TestFlight.

- [ ] Mở app, tạo heo, cho ăn, tắt hẳn rồi mở lại xem dữ liệu còn không
- [ ] Bật nhắc, đặt giờ gần nhất, chờ thông báo
- [ ] Chụp và chọn ảnh cho mục tiêu
- [ ] Bật khóa Face ID, thoát ra rồi vào lại
- [ ] Chia sẻ thẻ tiến độ và file CSV (thử cả iPad nếu có)
- [ ] Thêm khoản vay, bấm đã trả, xem ngân sách
- [ ] Mua thử 3 gói và Restore (phải tạo 3 gói trước; mua trong TestFlight không mất tiền)
- [ ] Cài đè lên bản 1.5 từ App Store: app mở bình thường, không văng
