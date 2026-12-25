# Limbry: việc cần làm trước khi nộp

1. Đăng trang trong `LEGAL_PAGES.md`, dán link vào `lib/config.dart`. Chưa có link thì app ẩn nút Privacy Policy và Apple sẽ từ chối gói PRO.
2. Tạo Subscription Group `Limbry PRO`: Level 1 = Yearly, 2 = Monthly, 3 = Weekly.

| | Weekly | Monthly | Yearly |
|---|---|---|---|
| Product ID | `com.honghoa.limbry.pro.weekly` | `com.honghoa.limbry.pro.monthly` | `com.honghoa.limbry.pro.yearly` |
| Giá (USA) | $16.99 | $44.99 | $159.99 |
| Introductory Offer | 3 ngày miễn phí | không | không |
| Display Name | `Limbry PRO Weekly` | `Limbry PRO Monthly` | `Limbry PRO Yearly` |
| Description | `All PRO features, billed every week` | `All PRO features, billed every month` | `All PRO features, billed every year` |

3. Có App Store ID thì điền `appStoreId` trong `lib/config.dart` để hiện nút Rate.
4. Build iOS và đưa lên TestFlight: xem `TESTFLIGHT.md`. Mua thử 3 gói, Restore và thông báo trên iPhone thật.
5. Apple soi kỹ app sức khỏe (mục 1.4.1). Nguồn đã có trong app ở Settings > Where our advice comes from: đừng gỡ. Nên nhờ một huấn luyện viên hoặc chuyên gia vật lý trị liệu đọc lại nội dung động tác trước khi phát hành.
