# Ghi chú nộp App Store — Fast & Safe Internet Browser v2.0.0

- App ID: **1059311247** — Bundle ID: `com.honghoa.safebrowserfree`
- Version: **2.0.0** — Build: **20** (`pubspec.yaml`: `version: 2.0.0+20`)
- Bản đang trên store: 1.0 (2016)
- Email hỗ trợ: honghoa82.ios@gmail.com

> Các trường nhập vào App Store Connect giữ nguyên tiếng Anh như bên dưới.
> Phần chữ tiếng Việt là hướng dẫn, không copy vào store.

---

## 1. Gói đăng ký (Subscriptions)

App Store Connect → app → **Monetization → Subscriptions**.

### 1.1. Subscription Group

| Trường | Giá trị |
|---|---|
| Reference Name | `Safe Browser PRO` |
| Localization (English U.S.) — Display Name | `Safe Browser PRO` |
| App Name Display Options | Use App Name |

Cả 3 gói nằm **chung 1 group**, để người dùng chỉ có 1 gói tại một thời điểm và nâng/hạ gói được.

Thứ tự **Level** trong group (kéo thả): Level 1 = Yearly, Level 2 = Monthly, Level 3 = Weekly.
Gói ở level số nhỏ hơn là gói cao hơn.

### 1.2. Ba gói

| | Weekly | Monthly | Yearly |
|---|---|---|---|
| Reference Name | `PRO Weekly` | `PRO Monthly` | `PRO Yearly` |
| Product ID | `com.honghoa.safebrowserfree.pro.weekly` | `com.honghoa.safebrowserfree.pro.monthly` | `com.honghoa.safebrowserfree.pro.yearly` |
| Duration | 1 Week | 1 Month | 1 Year |
| Price (USA) | **$19.99** | **$49.99** | **$179.99** |
| Introductory Offer | **Free, 3 Days**, New Subscribers (bắt buộc) | không | không |
| Display Name (≤30 ký tự) | `Safe Browser PRO Weekly` | `Safe Browser PRO Monthly` | `Safe Browser PRO Yearly` |
| Description (≤45 ký tự) | `All PRO features, billed every week` | `All PRO features, billed every month` | `All PRO features, billed every year` |
| Review Screenshot | `weekly_review.png` | `monthly_review.png` | `yearly_review.png` |

- **Product ID không đổi hay dùng lại được** sau khi tạo, nên gõ cho đúng.
- Giá: chọn giá USA rồi để Apple tự quy đổi các nước khác.
- Introductory Offer của Weekly: vào gói Weekly → **Subscription Prices → View all Subscription Pricing → Set up Introductory Offer** → chọn all countries, **Free**, **3 Days**, không đặt ngày kết thúc.
- Tình trạng mỗi gói phải là **Ready to Submit** (đủ giá, localization, ảnh review) thì mới gắn được vào bản build.

### 1.3. Review Information của từng gói

- **Screenshot:** ảnh trong `store_screenshots/subscription_review/`.
  - `weekly_review.png`, `monthly_review.png`, `yearly_review.png` (1179x1800).
  - Mỗi ảnh là màn hình PRO đang chọn đúng gói đó.
  - Giá trong ảnh là giá mẫu, khớp với giá ở bảng trên.
- **Review Notes** (dán giống nhau cho cả 3 gói):

```
This auto-renewable subscription unlocks all PRO features of Safe Browser:
ad & tracker blocker, private tabs, reader view with read aloud, dark pages,
download manager, reading list, unlimited tabs and Face ID / Touch ID lock.
To reach the purchase screen: open the app > tap the "..." menu > Settings >
"Upgrade to PRO", or tap any feature marked PRO. No account or login is required.
Restore Purchases is available on the same screen.
```

### 1.4. Promotional Image (không bắt buộc)

`store_screenshots/subscription_review/promo_1024.png` (1024x1024).
Chỉ cần nếu muốn quảng bá gói trên trang App Store.

### 1.5. Cấu hình RevenueCat

App đọc gói từ RevenueCat, không ghi Product ID trong code.

1. **Project settings → Apps → App Store:**
   - Bundle ID `com.honghoa.safebrowserfree`.
   - Tải lên In-App Purchase Key (`.p8`, tạo ở App Store Connect → Users and Access → Integrations → In-App Purchase).
   - Thêm App-Specific Shared Secret.
2. **Products:** thêm 3 Product ID ở trên.
3. **Entitlements:** tạo entitlement tên đúng là **`premium`**, gắn cả 3 sản phẩm.
4. **Offerings:** tạo offering `default`, đặt **Current**, gồm 3 package:
   - `$rc_weekly` → `...pro.weekly`
   - `$rc_monthly` → `...pro.monthly`
   - `$rc_annual` → `...pro.yearly`
5. Lấy **Public API key iOS** (bắt đầu `appl_`) để build:

   ```
   flutter build ios --release --dart-define=RC_IOS_KEY=appl_xxx
   ```

### 1.6. Bản free vs PRO (để ghi trong mô tả)

- **Free:**
  - Duyệt web, tối đa 3 tab.
  - Dấu trang, lịch sử, trang bắt đầu, gợi ý tìm kiếm, quét QR.
  - Khóa bằng mẫu hình (pattern lock), báo cáo quyền riêng tư, giao diện sáng/tối.
- **PRO:**
  - Chặn quảng cáo và trình theo dõi.
  - Tab riêng tư, kèm khóa tab riêng tư bằng Face ID / Touch ID.
  - Chế độ đọc và đọc to.
  - Làm tối trang web.
  - Trình quản lý tải xuống, danh sách đọc.
  - Không giới hạn số tab, màu nhấn (accent color).

---

## 2. Thông tin trang App Store (phiên bản 2.0.0)

### App Name (≤30)
```
Fast & Safe Internet Browser
```
Giữ đúng tên cũ để không mất thứ hạng tìm kiếm.

### Subtitle (≤30)
```
Private Ad Blocker & Reader
```

### Promotional Text (≤170, sửa lúc nào cũng được, không cần duyệt)
```
New 2.0: fresh design for iPhone, iPad and iPhone Duo, ad & tracker blocker, reader view with read aloud, QR scanner and a weekly privacy report.
```

### Keywords (≤100, cách nhau dấu phẩy, không dấu cách)
```
private,incognito,adblock,ad blocker,secure,web,tabs,reader,qr,privacy,dark mode,download,tracker
```
Không lặp các từ đã có trong tên app (fast, safe, internet, browser), vì Apple đã tự tính chúng.

### Description
```
Fast & Safe Internet Browser is a lightweight, privacy-first web browser for iPhone and iPad. Browse faster, block annoying ads and trackers, and keep your browsing private.

FAST & SIMPLE
• Clean start page with favorites, recent sites and quick tools
• Smart search suggestions from your bookmarks, history and the web
• Tabs with restore on launch, and a desktop-style tab bar on iPad
• Find in page, desktop site mode, video speed control and fullscreen

PRIVATE & SECURE
• Ad & tracker blocker that hides ads, pop-ups and ad redirects (PRO)
• Private tabs that never save history or cookies (PRO)
• Lock the app with a pattern, or private tabs with Face ID / Touch ID
• Clear browsing data automatically when you leave the app
• Per-site settings: ad blocking, text size and desktop mode for each website
• Weekly privacy report: trackers blocked, data and time saved

READ BETTER
• Reader view removes clutter for distraction-free articles (PRO)
• Read aloud: listen to any article hands-free (PRO)
• Dark pages: turn any website dark at night (PRO)
• Reading list to save articles for later (PRO)

MORE TOOLS
• Built-in QR code scanner
• Download manager for files and media (PRO)
• Bookmarks with folders, import and export
• Light, dark and system themes with accent colors

SAFE BROWSER PRO
Unlock every PRO feature with a subscription:
• Weekly: $19.99 per week, starts with a 3-day free trial
• Monthly: $49.99 per month
• Yearly: $179.99 per year
Prices may vary by country and are shown in the app before you subscribe.

Payment is charged to your Apple ID account at confirmation of purchase, or when the free trial ends. The subscription renews automatically at the same price unless it is cancelled at least 24 hours before the end of the current period. Your account is charged for renewal within 24 hours before the end of the current period. You can manage or cancel your subscription anytime in your App Store account settings. Any unused part of a free trial is forfeited when you buy a subscription.

Terms of Use: https://telegra.ph/Terms-of-Use--Fast--Safe-Internet-Browser-12-21
Privacy Policy: https://telegra.ph/Privacy-Policy-Fast--Safe-Internet-Browser-12-21
```

### What's New in This Version
```
Version 2.0 is a complete rebuild:
• New design for iPhone, iPad and iPhone Duo with a desktop-style tab bar on large screens
• Ad & tracker blocker with per-site settings
• Reader view with read aloud and reading list
• QR code scanner and download manager
• Privacy report, private tab lock with Face ID / Touch ID, and clear-on-exit
• Search suggestions, bookmark folders, themes and accent colors
• Safe Browser PRO subscription with a 3-day free trial
```

### URLs
| Trường | Giá trị |
|---|---|
| Support URL | https://telegra.ph/Privacy-Policy-Fast--Safe-Internet-Browser-12-21 (hoặc trang hỗ trợ riêng nếu có) |
| Marketing URL | để trống |
| Privacy Policy URL (App Information) | https://telegra.ph/Privacy-Policy-Fast--Safe-Internet-Browser-12-21 |
| User Privacy Choices URL (App Information) | https://telegra.ph/User-Privacy-Choices--Fast--Safe-Internet-Browser-12-21 |
| Terms of Use (EULA) | Đã có link trong Description. Có thể dán thêm vào **App Information → License Agreement**. |

### Category
- Primary: **Utilities**
- Secondary: **Productivity**

### Age Rating
Trả lời bảng câu hỏi:
- Mọi câu về nội dung chọn **None**.
- **Unrestricted Web Access: Yes**. Đây là trình duyệt nên bắt buộc chọn Yes.

Kết quả sẽ là 17+ (hoặc 18+ theo thang mới). Đây là mức bình thường với mọi app trình duyệt.

### Copyright
```
2026 hong hoa
```

---

## 3. Ảnh màn hình (Previews and Screenshots)

Thư mục `store_screenshots/`, mỗi cỡ 6 ảnh, tải lên **theo đúng thứ tự số**:

| Mục trong App Store Connect | Thư mục | Kích thước |
|---|---|---|
| iPhone 6.9" | `iphone_2556x1179/` | 2556x1179 (ngang) |
| iPad 13" | `ipad_2732x2048/` | 2732x2048 (ngang) |
| iPhone Duo (không bắt buộc tới 04/2027) | `duo_2853x2007/` | 2853x2007 |

Thứ tự ảnh:
1. `1_start_page`
2. `2_browsing`
3. `3_tools_menu`
4. `4_reader_listen`
5. `5_tabs`
6. `6_privacy_report`

---

## 4. App Privacy (Data Collection)

Trả lời theo đúng nội dung Privacy Policy:
- **Data Not Collected.** App lưu mọi thứ trên máy và không có tài khoản.
- RevenueCat chỉ xử lý mã giao dịch mua hàng ẩn danh.
  - Nếu muốn khai báo thật chặt: chọn **Purchases → Purchase History**, mục đích **App Functionality**, **Not linked to user**, **No tracking**.
- Không dùng quảng cáo và không theo dõi người dùng (**No Tracking**, không cần ATT).

---

## 5. App Review Information

| Trường | Giá trị |
|---|---|
| Sign-in required | **No** |
| Contact | Họ tên, SĐT, email honghoa82.ios@gmail.com |

**Notes** (dán vào ô Notes):
```
Safe Browser is a web browser. No account or login is required.

Subscriptions: the PRO screen can be opened from the "..." menu > Settings > "Upgrade to PRO",
or by tapping any PRO feature (e.g. Ad blocker, Private tab, Reader view > Listen, Downloads).
All three plans (Weekly with a 3-day free trial, Monthly, Yearly) belong to one subscription group
and unlock the same PRO features. "Restore Purchases", Terms of Use and Privacy Policy links are
shown on the purchase screen.

Camera is used only for the built-in QR code scanner. Face ID is used only to unlock private tabs
when the user enables "Lock private tabs" in Settings.

On iPad the app supports all orientations and shows a desktop-style tab bar.
```

---

## 6. Thứ tự làm (checklist)

1. [ ] Tạo Subscription Group và 3 gói (mục 1.1, 1.2), gồm giá, intro offer, localization và ảnh review.
2. [ ] Cấu hình RevenueCat (mục 1.5) và lấy key `appl_...`.
3. [ ] Trên Mac: `flutter build ios --release --dart-define=RC_IOS_KEY=appl_...`, rồi Xcode → Archive → Upload.
4. [ ] TestFlight: cài thử, đăng nhập Sandbox Apple ID, mua thử Weekly (trial 3 ngày) và thử Restore.
5. [ ] Tạo phiên bản **2.0.0** trong tab Distribution. Dán nội dung mục 2, tải ảnh mục 3, khai báo mục 4.
6. [ ] Ở trang phiên bản, mục **In-App Purchases and Subscriptions**, chọn **cả 3 gói** để gửi duyệt cùng bản build. Gói mới phải nộp cùng một phiên bản app.
7. [ ] Chọn Build 20, điền App Review Information (mục 5) → **Add for Review → Submit**.
