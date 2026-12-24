# iPig (iPig Eat Coin)

Làm lại bằng Flutter (v2.0.0) cho app cũ trên App Store: ID `966437894`, bundle `com.nicepeople.voicechanger` (tên bundle là của bản cũ, không đổi được).

- `lib/models/goal.dart`: heo đất và cách chia tiền mỗi ngày. `money.dart`: tiền lưu bằng số nguyên.
- `lib/services/goal_store.dart`: lưu trên máy (shared_preferences).
- `lib/services/reminder_planner.dart`: lịch nhắc 30 ngày tới, đúng số tiền từng ngày, đặt lại mỗi lần mở app.
- `lib/services/store_backend.dart`, `premium_service.dart`: gói PRO mua thẳng qua StoreKit 2, giống các app trước.
- `lib/widgets/pig.dart`: con heo vẽ bằng code. Icon: `python tool/make_icon.py` rồi `dart run flutter_launcher_icons`.

- `lib/services/spend_store.dart`: chi tiêu, ngân sách, danh sách chờ, luật tự để dành.
- Khoản vay và hóa đơn cũng nằm trong `spend_store.dart`; phép tính vay, lãi kép, chia ô ở `lib/models/calc.dart`. Tiền vay và hóa đơn chưa trả trong tháng được trừ khỏi số tiền còn được tiêu.
- `lib/services/world_store.dart`: hạt dẻ, phòng của heo, 3 việc mỗi ngày, bài đã học. Hạt dẻ chỉ kiếm được, không bán.
- `lib/models/lessons.dart`: 24 bài học. `tools.dart`: các máy tính, thêm máy mới chỉ cần khai báo ô nhập và cách tính.
- `lib/models/awards.dart`: cấp, đồ mặc, huy hiệu. `recurring.dart`: khoản để dành tự lặp lại.

Mọi thứ chạy trên máy, không có máy chủ hay phí duy trì.

**Miễn phí:** 1 heo đang nuôi, số tiền mỗi ngày, nhắc, lịch sử, biểu đồ 7 ngày, ảnh mục tiêu, thẻ chia sẻ, ghi chi tiêu và ngân sách tháng, danh sách chờ mua, khoản vay (lãi, ngày hết nợ), hóa đơn và gói thuê bao, 8 máy tính, 12 bài học, phòng của heo và việc mỗi ngày, tổng kết năm, cấp và huy hiệu, đồ mặc thưởng theo số ngày cho ăn, khóa Face ID.
**PRO:** nhiều heo, 5 thử thách (gồm thử thách tự tạo), kế hoạch trả nợ, đủ 24 bài học, hạt dẻ gấp đôi, tự để dành theo lịch, làm tròn và phụ thu theo khoản chi, giới hạn từng nhóm, so sánh 6 tháng, biểu đồ 12 tuần và dự đoán, xuất CSV, mọi màu heo và mở hết tủ đồ. Hết PRO vẫn dùng tiếp được những gì đã tạo.

## Test

    flutter test

Windows chặn `flutter_tester.exe` thì chạy trên máy ảo:

    flutter run -d 127.0.0.1:5555 -t tool/device_tests.dart

Cửa hàng giả lập để tự bấm mua, hủy, gia hạn, hoàn tiền:

    flutter run -d 127.0.0.1:5555 -t tool/store_demo.dart

Nộp App Store: xem `docs/APP_STORE_SUBMISSION.md`.
