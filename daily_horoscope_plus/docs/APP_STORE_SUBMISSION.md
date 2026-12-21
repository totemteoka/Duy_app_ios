# Ghi chú nộp App Store: Daily Horoscope Plus v2.0.0

- App ID: **952171239**. Bundle ID: `com.nicepeople.smarthoro`.
- App đã chuyển sang tài khoản developer mới và vẫn giữ bundle cũ. Vì vậy đây là **bản cập nhật** (tạo phiên bản mới trên app cũ), không phải app mới.
- Version **2.0.0**, Build **20** (`pubspec.yaml`: `version: 2.0.0+20`). Nếu tài khoản mới báo build 20 đã có, tăng số sau dấu `+`.
- Thiết bị: iPhone, iPad và iPhone Duo (`TARGETED_DEVICE_FAMILY = 1,2`), xoay được mọi chiều. Màn lớn có thanh điều hướng bên trái và bố cục 2 cột.
- Email hỗ trợ: nicepeople.studio@gmail.com

> Các trường nhập vào App Store Connect giữ nguyên tiếng Anh như bên dưới.
> Phần chữ tiếng Việt là hướng dẫn, không copy vào store.

---

## 1. Gói đăng ký (Subscriptions)

App Store Connect → app → **Monetization → Subscriptions**.

### 1.1. Subscription Group

| Trường | Giá trị |
|---|---|
| Reference Name | `Horoscope Plus PRO` |
| Localization (English U.S.): Display Name | `Horoscope Plus PRO` |
| App Name Display Options | Use App Name |

Cả 3 gói nằm **chung 1 group**. Người dùng chỉ có 1 gói tại một thời điểm và có thể nâng hoặc hạ gói.

Thứ tự **Level** trong group (kéo thả): Level 1 = Yearly, Level 2 = Monthly, Level 3 = Weekly. Số level nhỏ hơn là gói cao hơn.

### 1.2. Ba gói

| | Weekly | Monthly | Yearly |
|---|---|---|---|
| Reference Name | `PRO Weekly` | `PRO Monthly` | `PRO Yearly` |
| Product ID | `com.nicepeople.smarthoro.pro.weekly` | `com.nicepeople.smarthoro.pro.monthly` | `com.nicepeople.smarthoro.pro.yearly` |
| Duration | 1 Week | 1 Month | 1 Year |
| Price (USA) | **$16.99** | **$44.99** | **$159.99** |
| Introductory Offer | **Free, 3 Days**, New Subscribers (bắt buộc) | không | không |
| Display Name (≤30 ký tự) | `Horoscope Plus PRO Weekly` | `Horoscope Plus PRO Monthly` | `Horoscope Plus PRO Yearly` |
| Description (≤45 ký tự) | `All PRO features, billed every week` | `All PRO features, billed every month` | `All PRO features, billed every year` |
| Review Screenshot | `weekly_review.png` | `monthly_review.png` | `yearly_review.png` |

- **Product ID không đổi và không dùng lại được** sau khi tạo, nên gõ cho đúng.
  - Nếu tài khoản cũ đã từng tạo đúng các ID này trong app 952171239, chúng sẽ đi theo app sang tài khoản mới. Khi đó chỉ cần kiểm tra lại giá.
- Giá: chọn giá USA rồi để Apple tự quy đổi cho các nước khác.
- Introductory Offer của Weekly:
  - Vào gói Weekly → **Subscription Prices → View all Subscription Pricing → Set up Introductory Offer**.
  - Chọn all countries, **Free**, **3 Days**, không đặt ngày kết thúc.
- Mỗi gói phải ở trạng thái **Ready to Submit** (đủ giá, localization, ảnh review) thì mới gắn được vào bản build.

### 1.3. Review Information của từng gói

- **Screenshot:** ảnh trong `store_screenshots/subscription_review/`.
  - `weekly_review.png`, `monthly_review.png`, `yearly_review.png`, cỡ **1290x2796** (cỡ màn iPhone 6.9" dọc, đúng chuẩn ảnh của App Store).
  - Mỗi ảnh là màn PRO đang chọn đúng gói đó. Giá trong ảnh khớp bảng trên.
- **Review Notes** (dán giống nhau cho cả 3 gói):

```
This auto-renewable subscription unlocks all PRO features of Daily Horoscope Plus:
tomorrow, weekly, monthly and yearly horoscopes, Love+ and Career+ readings,
unlimited tarot spreads, Moon sign and 30-day moon calendar, Lucky Days calendar,
Chinese zodiac forecast and compatibility, numerology details and unlimited loved ones.
To reach the purchase screen: tap "Try PRO free for 3 days" on the Today tab,
or Settings (gear icon) > "Upgrade to PRO", or tap any section marked PRO.
No account or login is required. Restore Purchases is available on the same screen.
```

### 1.4. Promotional Image (không bắt buộc)

`store_screenshots/subscription_review/promo_1024.png` (1024x1024). Chỉ cần nếu muốn quảng bá gói trên trang App Store.

### 1.5. Cấu hình RevenueCat (trên tài khoản mới)

App đọc gói từ RevenueCat, không ghi Product ID trong code.

1. **Project settings → Apps → App Store:**
   - Bundle ID `com.nicepeople.smarthoro`.
   - Tải lên In-App Purchase Key (`.p8`). Tạo ở App Store Connect của **tài khoản mới** → Users and Access → Integrations → In-App Purchase.
   - Thêm App-Specific Shared Secret.
2. **Products:** thêm 3 Product ID ở trên.
3. **Entitlements:** tạo entitlement tên đúng là **`premium`** và gắn cả 3 sản phẩm.
4. **Offerings:** tạo offering `default`, đặt làm **Current**, gồm 3 package:
   - `$rc_weekly` → `...pro.weekly`
   - `$rc_monthly` → `...pro.monthly`
   - `$rc_annual` → `...pro.yearly`
5. Lấy **Public API key iOS** (bắt đầu bằng `appl_`) để build:

   ```
   flutter pub get
   # Không cần CocoaPods: mọi plugin dùng Swift Package Manager. Đừng chạy pod install.
   flutter build ipa --release --dart-define=RC_IOS_KEY=appl_xxx
   ```

   Không truyền `DEMO_PAYWALL`, `FAKE_PREMIUM` hay `SHOT` khi build bản phát hành. Các cờ này chỉ chạy trong bản debug.

### 1.6. Bản free và PRO (để ghi trong mô tả)

- **Free:**
  - Tử vi hôm nay và hôm qua cho 12 cung.
  - Lá bài Tarot của ngày, tra nghĩa 78 lá, 1 lần trải bài miễn phí.
  - Pha trăng hôm nay, trăng đang ở cung nào, ngày trăng tròn và trăng non tới.
  - Con giáp của bạn, số và màu may mắn.
  - Độ hợp theo nguyên tố, Relation+, 1 người thân.
  - Chuỗi ngày dùng app và nhắc hằng ngày.
- **PRO:**
  - Tử vi ngày mai, tuần, tháng, năm. Love+ và Career+.
  - Trải bài Tarot không giới hạn (Love, Career, Past-Present-Future, Yes/No).
  - Cung Mặt trăng, nghi thức theo trăng, lịch trăng 30 ngày.
  - Lucky Days.
  - Dự báo con giáp 2027 và độ hợp con giáp.
  - Báo cáo hợp nhau đầy đủ, thần số học chi tiết, không giới hạn người thân.

---

## 2. Thông tin trang App Store (phiên bản 2.0.0)

### App Name (≤30)
```
Daily Horoscope Plus
```
Giữ đúng tên cũ để không mất thứ hạng tìm kiếm.

### Subtitle (≤30)
```
Tarot, Moon & Zodiac Signs
```

### Promotional Text (≤170, sửa lúc nào cũng được, không cần duyệt)
```
New 2.0: tarot readings with all 78 cards, moon phases and your Moon sign, Chinese zodiac 2027 forecast, Lucky Days calendar and a fresh design for iPhone and iPad.
```

### Keywords (≤100, cách nhau dấu phẩy, không dấu cách)
```
astrology,zodiac,tarot,moon,compatibility,love,numerology,chinese,lucky,signs,forecast,birthday
```
Không lặp các từ đã có trong tên app (daily, horoscope, plus), vì Apple đã tự tính chúng.

### Description
```
Daily Horoscope Plus is your personal guide to the stars. Read your daily horoscope, draw a tarot card, follow the Moon and find your luckiest days, all in one beautiful app for iPhone and iPad.

YOUR DAILY HOROSCOPE
• Personal horoscope for today, with love, career, money and health ratings
• Lucky number, lucky color and mood of the day
• Tomorrow, weekly, monthly and yearly horoscopes for all 12 signs (PRO)
• In-depth Love+ and Career+ readings (PRO)

TAROT
• A free card of the day with its full meaning
• Love, Career & Money, Past-Present-Future and Yes/No spreads
• The meaning of all 78 cards, upright and reversed

MOON PHASES
• Today's moon phase, the Moon's sign and the next full and new moon
• What to do and what to avoid in each phase
• Your Moon sign, moon rituals and a 30-day moon calendar (PRO)

CHINESE ZODIAC
• Discover your animal and element
• Personality, lucky numbers and lucky colors
• 2027 Year of the Fire Goat forecast and animal compatibility (PRO)

LOVE & COMPATIBILITY
• Match any two zodiac signs and see how well you get along
• Follow the horoscopes of your partner, family and friends
• Full compatibility reports (PRO)

AND MORE
• Lucky Days: the best days this month for love, work and money (PRO)
• Numerology: your life path number and personal day
• Daily reminder so you never miss your horoscope
• Designed for iPhone and iPad, in portrait and landscape

HOROSCOPE PLUS PRO
Unlock every PRO feature with a subscription:
• Weekly: $16.99 per week, starts with a 3-day free trial
• Monthly: $44.99 per month
• Yearly: $159.99 per year
Prices may vary by country and are shown in the app before you subscribe.

Payment is charged to your Apple ID account at confirmation of purchase, or when the free trial ends. The subscription renews automatically at the same price unless it is cancelled at least 24 hours before the end of the current period. Your account is charged for renewal within 24 hours before the end of the current period. You can manage or cancel your subscription anytime in your App Store account settings. Any unused part of a free trial is forfeited when you buy a subscription.

Horoscopes and readings are for entertainment purposes only.

Terms of Use: https://telegra.ph/Terms-of-Use--Daily-Horoscope-Plus-12-21
Privacy Policy: https://telegra.ph/Privacy-Policy--Daily-Horoscope-Plus-12-21
```

### What's New in This Version
```
Version 2.0 is a complete rebuild:
• New design for iPhone, iPad and iPhone Duo, with a two-column layout on large screens
• Tarot: card of the day and love, career, past-present-future and yes/no spreads
• Moon phases, your Moon sign and a 30-day moon calendar
• Chinese zodiac with the 2027 forecast and animal compatibility
• Lucky Days calendar for love, work and money
• Daily reminder and day streak
• Horoscope Plus PRO subscription with a 3-day free trial
```

### URLs
| Trường | Giá trị |
|---|---|
| Support URL | https://telegra.ph/Privacy-Policy--Daily-Horoscope-Plus-12-21 (hoặc trang hỗ trợ riêng nếu có) |
| Marketing URL | để trống |
| Privacy Policy URL (App Information) | https://telegra.ph/Privacy-Policy--Daily-Horoscope-Plus-12-21 |
| User Privacy Choices URL (App Information) | https://telegra.ph/User-Privacy-Choices--Daily-Horoscope-Plus-12-21 |
| Terms of Use (EULA) | Đã có link trong Description. Có thể dán thêm vào **App Information → License Agreement**. |

### Category
- Primary: **Lifestyle**
- Secondary: **Entertainment**

### Age Rating
Trả lời bảng câu hỏi: mọi câu về nội dung chọn **None**, Unrestricted Web Access chọn **No**. Kết quả là **4+**.

### Copyright
```
2026 Nice People Studio
```
Đổi thành tên pháp lý của tài khoản developer mới nếu khác.

---

## 3. Ảnh màn hình (Previews and Screenshots)

Thư mục `store_screenshots/`, mỗi cỡ 7 ảnh, tải lên **theo đúng thứ tự số**:

| Mục trong App Store Connect | Thư mục | Kích thước |
|---|---|---|
| iPhone 6.9" | `iphone_2556x1179/` | 2556x1179 (ngang) |
| iPad 13" | `ipad_2732x2048/` | 2732x2048 (ngang) |
| iPhone Duo (không bắt buộc tới 04/2027) | `duo_2853x2007/` | 2853x2007 |

Thứ tự ảnh:
1. `1_today`: tử vi hôm nay, lá bài của ngày, Mặt trăng hôm nay.
2. `2_tarot_reading`: trải bài Love với 3 lá.
3. `3_moon`: pha trăng, cung Mặt trăng, lịch trăng.
4. `4_chinese_zodiac`: con giáp và dự báo 2027.
5. `5_lucky_days`: lịch ngày may mắn.
6. `6_weekly_horoscope`: tử vi tuần.
7. `7_compatibility`: độ hợp Gemini và Libra.

Ảnh được chụp từ bản debug với `--dart-define=SHOT=true`. Cách chụp lại: xem mục 7.

---

## 4. App Privacy (Data Collection)

Trả lời theo đúng nội dung Privacy Policy:
- **Data Not Collected.** Hồ sơ, ngày sinh và người thân chỉ lưu trên máy. App không có tài khoản.
- RevenueCat chỉ xử lý mã giao dịch mua hàng ẩn danh.
  - Nếu muốn khai báo thật chặt: chọn **Purchases → Purchase History**, mục đích **App Functionality**, **Not linked to user**, **No tracking**.
- Không dùng quảng cáo và không theo dõi người dùng (**No Tracking**, không cần ATT).

---

## 5. App Review Information

| Trường | Giá trị |
|---|---|
| Sign-in required | **No** |
| Contact | Họ tên, SĐT, email nicepeople.studio@gmail.com |

**Notes** (dán vào ô Notes):
```
Daily Horoscope Plus is an astrology app for entertainment. No account or login is required.
All horoscopes, tarot readings and moon data are generated on the device.

Subscriptions: the PRO screen opens from "Try PRO free for 3 days" on the Today tab,
Settings (gear icon) > "Upgrade to PRO", or by tapping any section marked PRO
(e.g. Tomorrow / Weekly horoscope, a tarot spread, Moon calendar, Lucky Days).
All three plans (Weekly with a 3-day free trial, Monthly, Yearly) belong to one subscription group
and unlock the same PRO features. "Restore Purchases", Terms of Use and Privacy Policy links are
shown on the purchase screen.

Notifications: an optional daily horoscope reminder. Permission is requested only when the user
turns the reminder on (Today tab card or Settings > Daily reminder).

On iPad and large screens the app shows a side navigation bar and a two-column layout.
```

---

## 6. Thứ tự làm (checklist)

1. [ ] Tạo Subscription Group và 3 gói (mục 1.1, 1.2), gồm giá, intro offer, localization và ảnh review.
2. [ ] Cấu hình RevenueCat trên tài khoản mới (mục 1.5) và lấy key `appl_...`.
3. [ ] Trên Mac: `flutter build ipa --release --dart-define=RC_IOS_KEY=appl_...`, rồi Xcode → Archive → Upload.
4. [ ] TestFlight: cài thử trên iPhone và iPad, đăng nhập Sandbox Apple ID, mua thử Weekly (trial 3 ngày) và thử Restore.
5. [ ] Tạo phiên bản **2.0.0** trong tab Distribution. Dán nội dung mục 2, tải ảnh mục 3, khai báo mục 4.
6. [ ] Ở trang phiên bản, mục **In-App Purchases and Subscriptions**, chọn **cả 3 gói** để gửi duyệt cùng bản build. Gói mới phải nộp cùng một phiên bản app.
7. [ ] Chọn Build 20, điền App Review Information (mục 5) → **Add for Review → Submit**.

---

## 7. Chụp lại ảnh màn hình (khi đổi giao diện)

Bản debug với `SHOT=true` mở thẳng một màn hình theo tham số `route` và ẩn thanh trạng thái:

```
flutter build apk --debug --dart-define=SHOT=true --dart-define=FAKE_PREMIUM=true --dart-define=DEMO_PAYWALL=true
adb shell wm size 2400x1800
adb shell am start -n com.nicepeople.smarthoro/com.nicepeople.daily_horoscope_plus.MainActivity --es route /moon
adb exec-out screencap -p > moon.png
```

- Các route có sẵn: `/`, `/tarot`, `/moon`, `/chinese`, `/lucky`, `/sign`, `/match`, `/tarottab`, `/discover`, `/paywall/weekly`, `/paywall/monthly`, `/paywall/annual`.
- BlueStacks giới hạn chiều cao 1800px, nên ảnh iPad chụp ở 2400x1800, ảnh Duo ở 2558x1800 và ảnh review gói ở 830x1800, rồi phóng lên đúng cỡ.
