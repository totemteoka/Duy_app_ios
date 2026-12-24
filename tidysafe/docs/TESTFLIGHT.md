# TidySafe: đưa lên TestFlight

Bản 1.0.0, build 1. Bundle ID `com.honghoa.tidysafe`, widget `com.honghoa.tidysafe.widget`.

Trước tiên: App Store Connect > Apps > New App, tên `TidySafe`, chọn Bundle ID trên. Nếu Apple báo tên đã có người dùng thì đổi tên hiển thị trên store, ví dụ `TidySafe: Photo Cleaner`.

## Cách 1: máy Mac có Xcode

Cần Flutter 3.50.3 trở lên, không cần `pod install`. Trong thư mục repo trên Mac:

    git pull
    cd tidysafe
    flutter pub get
    flutter build ios --release --config-only
    open ios/Runner.xcworkspace

Trong Xcode: chọn Team ở Signing & Capabilities cho cả hai target `Runner` và `TidyWidget`. Chọn Any iOS Device (arm64), rồi Product > Archive > Distribute App > App Store Connect.

Mỗi lần tải lên phải tăng số sau dấu `+` ở dòng `version` trong `pubspec.yaml`.

## Cách 2: Codemagic

Chuẩn bị khóa `asc_key` và chứng chỉ như trong `ipig_eat_coin/docs/TESTFLIGHT.md`. Tạo thêm hai profile App Store: `com.honghoa.tidysafe` và `com.honghoa.tidysafe.widget`. Rồi chạy workflow `TidySafe (TestFlight)`.

## Thử trên iPhone thật

Phần Swift được viết trên Windows, chưa từng biên dịch. Lần build đầu có thể báo lỗi cần sửa.

- [ ] Cho quyền ảnh, quét xong; thử cả chế độ chỉ chia sẻ một số ảnh
- [ ] Ảnh trùng và gần giống có đúng không; mục ảnh mờ có bắt nhầm nhiều không (chỉnh `blurLimit` trong `lib/models/grouping.dart`)
- [ ] Vuốt, xóa, xem ảnh nằm ở Recently Deleted
- [ ] Nén một video, so chất lượng, giữ nguyên ngày quay; thử video nằm trên iCloud
- [ ] Gộp hai liên hệ thử, mở file sao lưu .vcf
- [ ] Xóa một sự kiện cũ
- [ ] Két: đặt mã, thêm ảnh, video và Live Photo, trả lại Photos
- [ ] Đang xem video trong két thì về màn hình chính: danh sách app đang mở không lộ hình, quay lại phải nhập mã
- [ ] Quét giấy tờ bằng camera: vài trang, thôi giữa chừng, từ chối quyền camera; xem, đổi tên, gửi PDF đi
- [ ] Sao lưu két vào Files và iCloud Drive; bấm hủy hoặc vuốt bảng chọn chỗ xuống thì không báo là đã sao lưu; sai mật khẩu; khôi phục
- [ ] Bản sao lưu làm trên Android mở được trên iPhone, và ngược lại
- [ ] Nén ảnh: iOS chỉ hỏi một lần; từ chối thì thư viện giữ nguyên; ngày, vị trí, hướng xoay, album và độ sáng HDR còn đúng
- [ ] Ảnh WhatsApp: có hiện mục ảnh chat không; Zalo và Telegram có tạo album không
- [ ] Quên mã: mở lại bằng Face ID hoặc mật mã máy
- [ ] Widget ở Home Screen và Lock Screen; thông báo nhắc hằng tuần
- [ ] Mua thử 3 gói và Restore
