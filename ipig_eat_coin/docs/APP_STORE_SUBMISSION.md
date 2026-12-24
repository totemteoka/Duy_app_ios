# iPig: việc cần làm trước khi nộp

1. Đăng các trang trong `LEGAL_PAGES.md`, dán link vào `lib/config.dart`. Chưa có link thì app ẩn nút Privacy Policy và Apple sẽ từ chối gói PRO.
2. Tạo Subscription Group `iPig PRO`: Level 1 = Yearly, 2 = Monthly, 3 = Weekly.

| | Weekly | Monthly | Yearly |
|---|---|---|---|
| Product ID | `com.nicepeople.voicechanger.pro.weekly` | `com.nicepeople.voicechanger.pro.monthly` | `com.nicepeople.voicechanger.pro.yearly` |
| Giá (USA), theo Horoscope Plus | $16.99 | $44.99 | $159.99 |
| Introductory Offer | 3 ngày miễn phí | không | không |
| Display Name | `iPig PRO Weekly` | `iPig PRO Monthly` | `iPig PRO Yearly` |
| Description | `All PRO features, billed every week` | `All PRO features, billed every month` | `All PRO features, billed every year` |

3. Build iOS và đưa lên TestFlight: xem `TESTFLIGHT.md`.
4. TestFlight: mua thử 3 gói bằng Sandbox, thử Restore và thông báo nhắc trên iPhone thật.

Dữ liệu của bản 1.5 không chuyển sang được vì không có mã nguồn cũ để biết cách lưu. Người dùng cũ cập nhật xong phải tạo lại heo.
