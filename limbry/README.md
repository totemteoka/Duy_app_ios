# Limbry

App sức khỏe: tập đúng động tác, thể thao, ăn uống, thói quen ngày, và minigame Life Up. Mọi dữ liệu nằm trên máy, không có server.

- `lib/models`: nội dung (động tác và lỗi sai, bài tập, kế hoạch, thể thao, món ăn) và công thức tính. `pose.dart` là khớp xương của nhân vật.
- `lib/widgets/figure.dart`: vẽ nhân vật từ khớp xương. Thêm động tác chỉ cần thêm tư thế, không cần ảnh.
- `lib/screens`: các màn. Màu xanh lá và đỏ chỉ dành cho động tác đúng và sai.
- `lib/game`: Life Up. `life.dart` là luật chơi, `drill_screen.dart` là phần chơi tay.
- `lib/game/life_more.dart`: buổi hẹn thêm, tình huống phải chọn (`moments`) và cửa hàng (`shop`).
- `lib/models/guides.dart`: bài kiến thức (mỗi bài một nguồn y tế; `adult: true` ẩn với người dưới 18), kiểu thở, bài tự kiểm tra. `badges.dart`: huy hiệu tính từ nhật ký.
- `lib/models/guide_quiz.dart`: ba câu hỏi sau mỗi bài (đáp án đúng viết đầu). `paths.dart`: lộ trình 7 ngày. `muscles.dart`: cơ làm việc trong từng động tác, vẽ bởi `lib/widgets/muscle_map.dart`.
- `lib/models/body_today.dart`: phần trung tâm của app. Tính cơ nào đang sáng (2 ngày tập trong 7 ngày, theo WHO), ghép buổi tập theo giấc ngủ, sức, chỗ mỏi, nghề; tổng kết tuần. Màn ở `lib/screens/body_screen.dart` và `report_screen.dart`.
- `lib/models/aches.dart` (chỗ đau) và `jobs.dart` (nghề). `exercises_extra.dart`: đợt động tác thứ ba.
- `tool/art/scenes.py`, `tool/art/icon.py`: vẽ cảnh nền và icon; xong chạy `dart run flutter_launcher_icons`.
- `tool/store_demo.dart`: app với cửa hàng giả, để bấm thử ba gói PRO.

Dưới 18 tuổi không hiện số calo. Sửa công thức trong `profile.dart` thì giữ điều này và mức calo sàn.

Test: `flutter test --platform chrome` (máy Windows này chặn `flutter_tester.exe`). Đừng chạy nhiều lệnh test cùng lúc, chúng tranh nhau thư mục `build`.

Android: `flutter build apk --release --split-per-abi --target-platform android-arm64 --no-tree-shake-icons` (cờ cuối vì Windows ở máy này chặn `font-subset.exe`). Trước khi lên Google Play phải tạo khóa ký riêng.

Đưa lên store: `docs/TESTFLIGHT.md`, `docs/APP_STORE_SUBMISSION.md`.
