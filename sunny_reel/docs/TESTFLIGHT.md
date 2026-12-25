# Sunny Reel: đưa lên TestFlight

Bản 1.0.0, build 1. Bundle ID `com.honghoa.sunnyreel`.

## 1. Thử biên dịch trước

Phần Swift được viết trên Windows, chưa từng biên dịch. Trên Codemagic chạy workflow `Sunny Reel (thử biên dịch iOS)`: không cần tài khoản Apple. Báo lỗi thì sửa xong mới sang bước 2.

## 2. Đưa lên TestFlight

1. App Store Connect > Apps > New App, tên `Sunny Reel`, chọn Bundle ID trên.
2. Chuẩn bị khóa `asc_key` và chứng chỉ như trong `ipig_eat_coin/docs/TESTFLIGHT.md`, thêm profile App Store cho `com.honghoa.sunnyreel`.
3. Chạy workflow `Sunny Reel (TestFlight)`.

## 3. Trước khi nộp store

- Đăng trang chính sách quyền riêng tư, dán link vào `privacyPolicyUrl` trong `lib/config.dart`.
- Tạo 3 gói `com.honghoa.sunnyreel.pro.weekly`, `.monthly`, `.yearly`. Chỉ gói tuần có dùng thử 3 ngày.

## 4. Thử trên iPhone thật

- [ ] Cho quyền camera và micro; thử cả khi từ chối
- [ ] Cầm dọc, ngang trái, ngang phải: hình camera đúng chiều, không méo
- [ ] Bấm quay khi cầm ngang cả hai phía: màn hình không lật ngược, đứng yên đến lúc dừng
- [ ] Đang khóa xoay: app giữ chiều dọc, ảnh chụp ra vẫn đúng chiều
- [ ] Ảnh, tranh và phim: màu giống hình xem trước, có tiếng
- [ ] Camera trước, zoom
- [ ] Mở ảnh HEIC và video từ album
- [ ] Dựng phim có nhạc và tiếng máy chiếu
- [ ] Lưu vào Photos, chia sẻ (thử cả iPad nếu có)
- [ ] Mua thử 3 gói và Restore
