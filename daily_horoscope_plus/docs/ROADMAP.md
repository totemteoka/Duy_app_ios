# Horoscope Plus: tính năng và lộ trình phát triển

## Bản 2.0.0 có gì

App có 4 tab: Today, Tarot, Discover, Match. Nút cài đặt nằm ở góc trên bên phải.

**Today**
- Tử vi hôm nay của bạn.
- Chuỗi ngày dùng app (streak).
- Lá bài của ngày và Mặt trăng hôm nay.
- Thẻ "Try PRO free for 3 days".
- Người thân.
- Lối tắt sang các tính năng khác.

**Tarot**
- Lá bài của ngày: miễn phí, cố định theo ngày và theo người dùng.
- 4 kiểu trải bài: Past–Present–Future, Love, Career & Money, Yes/No.
- Tra nghĩa đủ 78 lá.

**Discover**
- Zodiac Signs.
- Moon Phases.
- Chinese Zodiac.
- Lucky Days.
- Numerology.
- Tarot Meanings.

**Match**: độ hợp nhau giữa các cung hoàng đạo.

**Nhắc hằng ngày**: thông báo cục bộ, mặc định 8:00. Người dùng bật trên thẻ ở Today hoặc trong Settings.

## Phần miễn phí và phần PRO

**Miễn phí** (để người dùng quay lại mỗi ngày):
- Tử vi hôm nay và hôm qua.
- Lá bài của ngày.
- Pha trăng hôm nay.
- Con giáp của bạn.
- Độ hợp theo nguyên tố.
- Số may mắn hôm nay.
- 1 người thân.
- 1 lần trải bài miễn phí.

**PRO** (bán gói thuê bao):
- Tử vi ngày mai, tuần, tháng, năm.
- Love+ và Career+.
- Trải bài Tarot không giới hạn.
- Cung Mặt trăng, nghi thức theo trăng, lịch trăng 30 ngày.
- Lucky Days.
- Dự báo con giáp năm 2027 và độ hợp con giáp.
- Báo cáo hợp nhau đầy đủ.
- Thần số học chi tiết.
- Không giới hạn người thân.

Nội dung PRO hiển thị dạng làm mờ kèm nút "Unlock with PRO". Paywall chỉ mở khi người dùng bấm vào, không bao giờ tự bật lúc mở app.

## Cập nhật nội dung (không cần sửa code)

Toàn bộ nội dung mở rộng nằm trong `assets/content/`:

- `tarot_major.json`, `tarot_minor.json`: 78 lá bài.
- `chinese_zodiac.json`: 12 con giáp, 5 hành, 78 cặp hợp nhau, dự báo theo năm.
- `moon.json`: 8 pha trăng, 12 cung Mặt trăng, 12 cung trăng đi qua.

Việc nên làm hằng năm, khoảng tháng 12: thêm dự báo năm mới vào `year_forecast` của từng con giáp, ví dụ `"2028": "..."`. App tự hiện năm mới nhất. Sau đó tăng `version` trong `pubspec.yaml` rồi nộp bản cập nhật. Mỗi bản cập nhật có nội dung mới cũng là lý do để viết "What's New" và giữ app luôn mới trên store.

Thêm tính năng mới vào tab Discover: thêm một dòng `Feature(...)` vào `discoverFeatures` trong `lib/screens/discover_tab.dart`.

Thêm kiểu trải bài Tarot mới: thêm một `TarotSpread(...)` vào `tarotSpreads` trong `lib/screens/tarot_tab.dart`.

## Gợi ý cho các bản sau

1. **Widget màn hình chính** (iOS và Android): hiện tử vi hoặc lá bài hôm nay. Widget giữ người dùng mở app rất tốt.
2. **Bản đồ sao cá nhân** gồm cung Mọc (Rising) và Big Three: cần giờ sinh (app đã có) và nơi sinh (cần thêm danh sách thành phố).
3. **Hỏi chiêm tinh AI**: chat trả lời câu hỏi theo cung và lá bài, chỉ dành cho PRO. Tính năng này cần server riêng nên có chi phí.
4. **Nội dung tải từ server** (remote config): đổi nội dung, chạy sự kiện như Trăng tròn hay Thủy nghịch mà không cần nộp bản mới.
5. **Thử nghiệm paywall**: thử giá khác nhau bằng tính năng Price Experiments / Offer Codes của App Store Connect.
6. **Thêm ngôn ngữ**: Tây Ban Nha, Bồ Đào Nha, Pháp. Nội dung JSON dễ dịch theo từng file.
7. **Nhật ký cảm xúc theo trăng**: ghi chú mỗi ngày, xem lại theo chu kỳ trăng. Tính năng này tăng thời gian dùng app.
8. **Chia sẻ thẻ ảnh** tử vi hoặc lá bài để quảng bá tự nhiên.
