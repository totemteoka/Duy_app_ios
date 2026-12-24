# TidySafe: việc cần làm trước khi nộp

1. Đăng trang trong `LEGAL_PAGES.md`, dán link vào `lib/config.dart`. Chưa có link thì app ẩn nút Privacy Policy và Apple sẽ từ chối gói PRO.
2. Tạo Subscription Group `TidySafe PRO`: Level 1 = Yearly, 2 = Monthly, 3 = Weekly.

| | Weekly | Monthly | Yearly |
|---|---|---|---|
| Product ID | `com.honghoa.tidysafe.pro.weekly` | `com.honghoa.tidysafe.pro.monthly` | `com.honghoa.tidysafe.pro.yearly` |
| Giá (USA), như các app khác | $16.99 | $44.99 | $159.99 |
| Introductory Offer | 3 ngày miễn phí | không | không |
| Display Name | `TidySafe PRO Weekly` | `TidySafe PRO Monthly` | `TidySafe PRO Yearly` |
| Description | `All PRO features, billed every week` | `All PRO features, billed every month` | `All PRO features, billed every year` |

3. App Privacy: chọn Data Not Collected. App không gửi gì ra khỏi máy.
4. Dán Apple ID của app vào `appStoreId` trong `lib/config.dart` để hiện nút đánh giá.
5. Build và thử theo `TESTFLIGHT.md`.

Khi viết mô tả, không hứa tăng tốc máy, dọn RAM, diệt virus hay xóa bộ nhớ đệm của app khác: iOS không cho app làm việc đó và Apple hay từ chối.

## Bản miễn phí và PRO

| | Miễn phí | PRO |
|---|---|---|
| Quét, xem, sao lưu danh bạ, lịch sử, widget, nhắc | không giới hạn | không giới hạn |
| Xóa ảnh | 20 mỗi ngày | không giới hạn |
| Nén video | 1 mỗi ngày | không giới hạn |
| Gộp hoặc xóa liên hệ | 3 mỗi ngày | không giới hạn |
| Xóa sự kiện cũ | 20 mỗi ngày | không giới hạn |
| Két | 10 ảnh/video, 3 ghi chú | không giới hạn |

Hết gói PRO vẫn mở két, xem và lấy lại được mọi thứ. Đổi các con số ở đầu `lib/services/history_store.dart`.
