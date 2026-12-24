# Ghi chú nộp App Store: Blur Pic & Censor My Photo v2.0.0

- App ID **992043277**, bundle `com.honghoa.blurcensor`. Đây là **bản cập nhật** của app cũ (bản 1.0, năm 2015), không phải app mới.
- Version **2.0.0**, build **20**. Cần iOS 15 trở lên. iPhone và iPad, chỉ màn hình dọc.
- Phần tiếng Anh trong khung là để dán vào App Store Connect.

## 0. Việc phải làm trước khi build

1. Đăng trang Privacy Policy (`docs/LEGAL_PAGES.md`), dán link vào `privacyPolicyUrl` trong `lib/config.dart`.
2. Kiểm tra Team trong Xcode. Project đang để `978LV4J99H`, lấy theo app Safe Browser.
3. Chạy trên **iPhone thật** và thử đủ: Privacy Check, Faces (Effect, Emoji, Eye bar), License plates, All text, Numbers & emails, QR, Focus > Auto, chụp ảnh, lưu, chia sẻ, làm nhiều ảnh. Với video: quay dọc, quay ngang, HDR, có tiếng và tắt tiếng, Add Area, Plates, All text, Trim, hủy giữa chừng. Phần Swift (`AppDelegate.swift`, `VideoChannel.swift`) viết trên Windows nên **chưa từng được build hay chạy thử**.
4. Mua thử cả 3 gói bằng tài khoản Sandbox. Trên máy ảo Android mới chỉ thử với cửa hàng giả lập.

## 1. Gói đăng ký

Subscription Group: `Blur Pic PRO`. Level 1 = Yearly, 2 = Monthly, 3 = Weekly.

| | Weekly | Monthly | Yearly |
|---|---|---|---|
| Product ID | `com.honghoa.blurcensor.pro.weekly` | `com.honghoa.blurcensor.pro.monthly` | `com.honghoa.blurcensor.pro.yearly` |
| Duration | 1 Week | 1 Month | 1 Year |
| Price (USA), đề xuất | $15.99 | $49.99 | $159.99 |
| Introductory Offer | Free, 3 Days, New Subscribers | không | không |
| Display Name | `Blur Pic PRO Weekly` | `Blur Pic PRO Monthly` | `Blur Pic PRO Yearly` |
| Description | `All PRO features, billed every week` | `All PRO features, billed every month` | `All PRO features, billed every year` |
| Review Screenshot | `review_weekly.png` | `review_monthly.png` | `review_yearly.png` |

App tự lấy giá thật từ App Store. Nếu đặt giá khác bảng này thì sửa giá mẫu trong `lib/screens/paywall_screen.dart` (`_demoPlans`), chụp lại ảnh review và sửa giá trong Description.

Review Notes cho cả 3 gói:

```
This auto-renewable subscription unlocks all PRO features: hiding text, numbers, license plates and codes automatically, videos of up to 5 minutes with license plates, text and emoji on faces, custom watermarks, automatic background blur, editing up to 30 photos at once, extra effects, and all stickers, stamps and custom text.
To reach the purchase screen: tap "Blur Pic PRO" on the home screen, or Settings (gear icon) > "Upgrade to PRO". No account is required. Restore Purchases is on the same screen.
```

### Miễn phí và PRO

- **Miễn phí:** mọi thứ bản cũ có (làm mờ bằng ngón tay, nhiều mức, mờ nền tròn/dải, chụp ảnh, lưu, chia sẻ/email, nhiều cỡ ảnh), thêm tự che mặt (hiệu ứng, emoji, thanh che mắt, chừa nhân vật chính), quét Privacy Check, video tới 15 giây (video dài thì cắt còn 15 giây), cắt ngắn video, dấu mờ COPY / DO NOT COPY, ô vuông, màu đặc, hình che, khoanh tay, tẩy, cắt/xoay/lật, Undo, 8 emoji, 1 con dấu, xóa GPS.
- **PRO:** tự che chữ/số/email/biển số/mã QR (kể cả nút Hide All của Privacy Check), video tới 5 phút, che biển số và chữ trong video, emoji bám mặt, dấu mờ tự gõ, tự tách nền, làm 30 ảnh một lượt, 6 hiệu ứng thêm, đủ sticker, con dấu và chữ tự gõ.

## 2. Trang App Store

**Name** (giữ tên cũ): `Blur Pic & Censor My Photo`

**Subtitle** (≤30): `Hide Faces in Photo & Video`

**Keywords** (≤100):
```
pixelate,mosaic,redact,anonymous,privacy,license,plate,watermark,emoji,background,text,qr,metadata
```

**Promotional Text:**
```
New: Privacy Check shows what a photo gives away before you share it, and Blur Video keeps every face covered as it moves. All on your device.
```

**Description:**
```
Hide what should stay private. Blur, pixelate or cover faces, text and backgrounds in photos and videos, right on your device.

PRIVACY CHECK
See what a photo gives away before you share it: faces, card and phone numbers, emails, license plates, QR codes, and the location saved inside the file.

BLUR VIDEO
Faces are found and stay covered as they move. Tap a person to show or hide them, or add your own area and move it along. Trim the part you need, and keep or remove the sound.

HIDE FACES AUTOMATICALLY
Faces are found and covered for you. Use an effect, an emoji or an eye bar, or show only the main person.

FULL CONTROL
• Wipe with your finger to blur any area, and pinch to zoom in for small details
• Draw around an area with the lasso, or add ovals, boxes and hearts
• Blur, Pixelate or Solid color, with 10 levels of strength
• Eraser, undo and redo, and before/after comparison

PROTECT A COPY OF YOUR ID
Put a COPY watermark with the date across the document before you send it.

BLUR THE BACKGROUND
Keep one part of the photo sharp with a circle or band.

CROP AND FINISH
• Crop, rotate and flip
• Emoji stickers and a CENSORED stamp
• Save as JPEG or PNG in several sizes, or share by email and messages

PRIVATE BY DESIGN
• Photos and videos are never uploaded
• Location, date and camera details are removed from saved copies
• No ads and no account

BLUR PIC PRO
• Hide text, card and phone numbers, emails, license plates, QR codes and barcodes automatically
• Videos of up to 5 minutes, with license plates and text covered as they move, and emoji on faces
• Your own watermark text
• Automatic background blur
• Censor up to 30 photos at once
• Crystal, Honeycomb, Dots, Motion, Glass and Static effects
• All stickers and stamps, and your own text

Automatic detection can miss things, so always look through your photo or video before sharing it.

PRO is a subscription: $15.99 per week with a 3-day free trial, $49.99 per month or $159.99 per year. Prices may vary by country and are shown in the app before you subscribe. Payment is charged to your Apple ID at confirmation of purchase, or when the free trial ends. The subscription renews automatically unless it is cancelled at least 24 hours before the end of the current period. Manage or cancel anytime in your App Store account settings.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: [DÁN LINK]
```

**What's New:**
```
Version 2.0 is a complete rebuild:
• NEW Privacy Check: see what a photo gives away before you share it
• NEW Blur Video: faces, license plates and text stay covered as they move
• Faces are found and hidden automatically, with an effect, an emoji or an eye bar
• Watermark for copies of your ID
• Pixelate, solid color and new effects
• Shapes, lasso, eraser, zoom, undo and redo
• Crop, rotate, stickers and stamps
• Location and camera details are removed when you save
• No ads and no pop-ups
• New Blur Pic PRO: text and license plates, longer videos, automatic background blur and many photos at once
```

- **Category:** nên đổi Primary từ Shopping sang **Photo & Video**, Secondary **Utilities**.
- **Age Rating:** mọi câu chọn None.
- **App Privacy:** Data Not Collected, không theo dõi.
- **Sign-in required:** No.

**App Review Notes:**
```
This update completely rebuilds version 1.0. No account is required. All photo and video editing and detection (Apple Vision and AVFoundation) runs on the device; photos and videos are never uploaded, nobody is identified and no face data is stored. Privacy Check reads the location stored in the chosen photo only to show it to the user; the app does not use the device location. Free: videos of up to 15 seconds. The PRO screen opens from "Blur Pic PRO" on the home screen or from Settings.
```

## 3. Ảnh màn hình

Trong `store_screenshots/`: `iphone_1290x2796` (mục iPhone 6.9") và `ipad_2048x2732` (mục iPad 13"), tải lên theo thứ tự số. Ảnh `review_*` chỉ dùng cho gói đăng ký.

Người trong ảnh là tranh tự vẽ, giấy tờ và số thẻ là đồ giả tự làm. **Nhớ xóa ảnh cũ trên store**: có ảnh diễn viên phim Twilight, dễ bị khiếu nại bản quyền.

## 4. Build

Trên Mac, trong thư mục `blur_pic_censor` (cần Flutter 3.50.3 trở lên, không cần `pod install`):

1. `git pull`, rồi `flutter pub get`.
2. `flutter build ios --release`. Phần Swift được biên dịch lần đầu ở bước này; có lỗi thì chép nguyên phần lỗi lại.
3. Mở `ios/Runner.xcworkspace`, chọn Team ở Signing & Capabilities, chọn Any iOS Device, Product > Archive > Distribute App > App Store Connect.
4. Mỗi lần tải lên phải tăng số build: sửa số sau dấu `+` ở dòng `version` trong `pubspec.yaml`.

Bản TestFlight không mở sẵn PRO. Tạo 3 gói ở mục 1 trước thì mua thử trên TestFlight được, và không mất tiền.

## 5. Chụp lại ảnh

```
flutter build apk --debug --target-platform android-x64 --dart-define=DEMO_PAYWALL=true -t tool/shots.dart
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb push tool/sample_photo.png /sdcard/Android/data/com.honghoa.blurcensor/files/
adb push tool/sample_privacy.jpg /sdcard/Android/data/com.honghoa.blurcensor/files/
adb push sample_drawn.mp4 /sdcard/Android/data/com.honghoa.blurcensor/files/
adb shell am start -n com.honghoa.blurcensor/com.honghoa.blur_pic_censor.MainActivity
adb pull /sdcard/Android/data/com.honghoa.blurcensor/files/shots
```

`sample_drawn.mp4` là `tool/sample_photo.png` thu về 720x960 kéo dài 8 giây, tạo bằng `python tool/make_drawn_video.py`.
