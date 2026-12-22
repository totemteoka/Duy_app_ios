# Fast & Safe Internet Browser (bản 2.0 viết lại bằng Flutter)

Viết lại app `Fast & Safe Internet Browser Free` (App Store id 1059311247) từ con số 0.
Một bộ code chạy được cả iOS và Android.

| | |
|---|---|
| Bundle ID iOS | `com.honghoa.safebrowserfree` (trùng bản cũ, nên lên store sẽ là **bản cập nhật**) |
| Package Android | `com.honghoa.safebrowserfree` |
| Phiên bản | `2.0.0+20` trong `pubspec.yaml` (bản trên store đang là 1.0) |
| iOS tối thiểu | 15.0 · Android tối thiểu 7.0 (API 24) |
| Flutter SDK | `D:\tools\flutter` (3.50.3) |

## Tính năng

**Miễn phí:**
- **Start Page** (trang chủ của app): ô tìm kiếm, lưới lối tắt (thêm/xóa được), bảng thống kê bảo vệ
  (quảng cáo đã chặn, khóa mẫu hình, số trang hôm nay), danh sách trang vừa xem
- Trình duyệt: thanh địa chỉ kiêm ô tìm kiếm (Google/Bing/DuckDuckGo), tiến/lùi, vuốt để quay lại
- **Find in page**: tìm chữ trong trang, tô màu, nhảy tới chỗ tiếp theo / trước đó
- **Desktop site**: mở bản máy tính của trang
- **Video speed**: chỉnh tốc độ phát video 0.5x – 2x, video toàn màn hình xoay ngang
- Bookmark (♥), thêm vào Favorites, nhập bookmark từ file HTML của Safari/Chrome/Firefox
- Lịch sử có tìm kiếm, xóa từng mục hoặc xóa hết
- Chia sẻ, sao chép link, mở bằng trình duyệt ngoài, nhấn giữ link để mở tab mới
- Toàn màn hình, xóa cache và cookie, chỉnh cỡ chữ (50–200%)
- Khóa bằng mẫu hình, tự khóa khi quay về app, che nội dung trong trình chuyển app
- Tối đa 3 tab

**PRO** (chỉ bán dạng thuê bao, không có mua đứt):
- Chặn quảng cáo và trình theo dõi: ẩn khung quảng cáo bằng CSS/JS, chặn chuyển hướng và pop-up
  tới các host quảng cáo, có bộ đếm trên Start Page
  (WebView chuẩn không chặn được từng request ảnh/script, nên vẫn có thể lọt một số quảng cáo)
- Tab riêng tư: không ghi lịch sử. Cookie/cache dùng chung với tab thường (giới hạn của `webview_flutter`)
- **Reader view**: đọc bài viết gọn gàng, chỉnh cỡ chữ, nền Sáng/Sepia/Tối, font có chân/không chân
- **Dark pages**: đổi mọi trang web sang nền tối
- Không giới hạn số tab
- Mở khóa bằng Face ID / Touch ID / vân tay

## Cấu trúc code

```
lib/
  main.dart                  khởi động app, màn khóa phủ lên trình duyệt
  config.dart                link Privacy Policy / Terms
  theme.dart                 màu sắc (xanh ngọc theo bản cũ)
  models.dart                Bookmark, lịch sử, công cụ tìm kiếm
  services/app_state.dart    lưu bookmark, lịch sử, cài đặt
  services/lock_service.dart khóa mẫu hình + sinh trắc học
  services/premium_service.dart  trạng thái thuê bao PRO
  services/store_backend.dart    mua gói qua App Store / Google Play
  services/page_tools.dart   JS tìm chữ, trang tối, Reader, tốc độ video
  services/ad_block.dart     danh sách chặn quảng cáo
  screens/                   các màn hình
  widgets/pattern_lock.dart  lưới vẽ mẫu 3x3
```

## Gói thuê bao PRO (chỉ Subscription, không có IAP mua một lần)

Mua gói nào cũng mở khóa toàn bộ PRO. Giá và thời gian dùng thử đặt trong App Store Connect;
màn PRO trong app tự đọc giá, kỳ hạn và dùng thử từ store, không ghi cứng giá trong code.

| Gói | Product ID | Giá đề xuất (USD) | Dùng thử |
|---|---|---|---|
| Tuần | `com.honghoa.safebrowserfree.pro.weekly` | 15–20 (ví dụ 19.99) | **Bắt buộc 3 ngày miễn phí** |
| Tháng | `com.honghoa.safebrowserfree.pro.monthly` | 40–60 (ví dụ 49.99) | Tùy chọn |
| Năm | `com.honghoa.safebrowserfree.pro.yearly` | 150–200 (ví dụ 179.99) | Tùy chọn |

Màn PRO tự chọn sẵn gói có dùng thử, hiện nhãn `3-DAY FREE TRIAL` và `SAVE xx%` (so với gói tuần).
Ngay dưới nút mua luôn có dòng giá thật, ví dụ:
"3-day free trial, then $19.99 per week. Auto-renews until cancelled."

App mua gói **trực tiếp qua App Store** (StoreKit 2, gói `in_app_purchase`), không qua dịch vụ trung gian
nào: không cần tài khoản ngoài, không cần khóa API, không cần server. Apple ký và xác minh từng giao dịch
ngay trên máy; app hỏi `Transaction.currentEntitlements` để biết gói còn hạn, kể cả khi mất mạng.
Product ID nằm trong `lib/services/store_backend.dart` và phải trùng từng ký tự với App Store Connect.

1. **App Store Connect** → app → *Monetization → Subscriptions*:
   - Tạo **một** nhóm thuê bao `Safe Browser PRO`, thêm 3 gói tự gia hạn ở bảng trên.
     Cả 3 gói phải chung một nhóm, để người dùng đổi gói được và không bị trừ tiền hai lần.
   - Xếp hạng trong nhóm (*Level*): Năm = 1, Tháng = 2, Tuần = 3.
   - Gói Tuần: *Subscription Prices → Introductory Offer → Free → 3 days*, áp dụng cho mọi quốc gia.
     App chỉ hiện "3-DAY FREE TRIAL" với người chưa từng dùng thử (Apple tự kiểm tra).
   - Mỗi gói cần tên hiển thị, mô tả và **ảnh chụp màn PRO** (*Review Information*).
   - Ký *Paid Apps Agreement* (*Business*) nếu chưa ký.
2. **Google Play Console** (khi làm Android): tạo 3 subscription cùng ID, gói tuần thêm *Free trial 3 days*.
   Phần Android đã viết nhưng chưa thử với gói thật.

Màn PRO hiện mã lỗi nhỏ khi không tải được gói: `products_not_found` (Product ID sai hoặc gói chưa
"Ready to Submit"/chưa duyệt), `store_unavailable` (máy bị chặn mua hàng), `timeout` (mạng).

Cờ chỉ dùng khi thử trên máy, **không** dùng khi build lên store:
- `--dart-define=DEMO_PAYWALL=true`: màn PRO hiện giá mẫu ($19.99/tuần + 3 ngày dùng thử, $49.99/tháng,
  $179.99/năm), nút mua bị tắt. Cờ này tự vô hiệu ở bản release.
- `--dart-define=FAKE_PREMIUM=true`: coi như đã mua PRO, để thử Reader, Dark pages, chặn quảng cáo.

## Checklist để Apple duyệt

- **4.2 Minimum Functionality**: mở app là Start Page của app, không phải một trang web. App có
  bookmark, lịch sử, tab, tìm trong trang, Reader view, chế độ máy tính, khóa mẫu hình, chặn quảng cáo.
- **3.1.1**: nội dung PRO chỉ mở bằng In-App Purchase của Apple (StoreKit), không có link
  thanh toán ngoài app.
- **3.1.2 Subscriptions** (app đã làm sẵn):
  - Mỗi gói hiện tên, kỳ hạn và giá đầy đủ. Giá phải trả là dòng chữ nổi bật nhất, dùng thử chỉ là phụ.
  - Ngay dưới nút mua có câu "…then $X per week. Auto-renews until cancelled."
  - Có đoạn điều khoản tự gia hạn, hủy trước 24 giờ, quản lý trong cài đặt App Store.
  - Có nút **Restore Purchases**, link **Terms of Use (EULA)** và **Privacy Policy** ngay trên màn PRO.
  - Màn PRO luôn có nút đóng (X). Không ép mua khi mở app.
  - Mua gói nào cũng mở khóa đầy đủ PRO, đúng như mô tả.
- **App Store Connect**:
  - *App Information → License Agreement*: dùng EULA chuẩn của Apple (link đã có trong app).
    Thêm dòng "Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
    vào cuối phần mô tả app.
  - *Privacy Policy URL*: trang phải nhắc tới thuê bao.
  - Mô tả app và ảnh chụp không được ghi giá cứng, và không được hứa "chặn 100% quảng cáo".
- **App Review Notes** (dán vào ô *Notes* khi gửi duyệt):
  ```
  Safe Browser is a full web browser. Main features: Start page with favorites and
  privacy stats, tabs, bookmarks & history, Find in page, Desktop site, video speed,
  pattern lock (Settings > Pattern lock).
  PRO is an auto-renewable subscription (weekly with 3-day free trial, monthly, yearly)
  that unlocks: ad & tracker blocker, private tabs, Reader view, Dark pages, unlimited
  tabs and Face ID unlock. To see the paywall: tap "..." (bottom right) > Reader view,
  or Settings > Upgrade to PRO. Restore Purchases is on the paywall and in Settings.
  No login is required.
  ```

## Chạy thử trên Android / BlueStacks (máy Windows này)

```
D:\tools\flutter\bin\flutter run -d 127.0.0.1:5555
```
(BlueStacks phải bật ADB: *Settings → Advanced → Android Debug Bridge*.)

Dự án nằm ở `D:\App_Duy_IOS\fast_safe_browser`. Flutter chưa có trong PATH, nên gọi theo đường dẫn đầy đủ như trên.

Ghi chú kỹ thuật:
- Dùng `webview_flutter` (gói chính thức). `flutter_inappwebview` đã ngừng phát triển và không build được với Android Gradle Plugin 9.
- `android/gradle.properties` có `kotlin.incremental=false`, vì Kotlin lỗi cache khi dự án ở ổ D: còn pub cache ở ổ C:.
- Thanh địa chỉ không được đổi bố cục khi focus. Nếu đổi, Android sẽ đóng bàn phím khi đang có WebView.

## Build iOS và đẩy lên App Store (cần máy Mac)

1. Cài Xcode mới nhất, Flutter, CocoaPods trên Mac; copy cả thư mục project sang.
2. `flutter pub get` rồi `cd ios && pod install`.
3. Mở `ios/Runner.xcworkspace` trong Xcode → *Signing & Capabilities*:
   - Team: tài khoản **hong hoa**, Bundle ID `com.honghoa.safebrowserfree`
   - Thêm capability **In-App Purchase**.
4. `flutter build ipa`
5. Tải file `build/ios/ipa/*.ipa` lên bằng app **Transporter** (hoặc Xcode → Organizer).
6. Trong App Store Connect, tạo phiên bản **2.0** (nút ➕ cạnh *iOS App*), chọn build vừa tải, rồi:
   - Thêm ảnh chụp màn hình mới (iPhone 6.9" và iPad 13")
   - *App Privacy*: **Data Not Collected** (giao dịch do Apple xử lý, app không gửi dữ liệu đi đâu).
   - *Age Rating*: làm lại bảng câu hỏi (trình duyệt có truy cập web không giới hạn).
   - Gắn 3 gói thuê bao vào phiên bản này khi gửi duyệt lần đầu (mục *In-App Purchases and Subscriptions*).
   - Cập nhật trang Privacy Policy cho đúng với việc có mua hàng.

Không có Mac thì có thể dùng **Codemagic** (build iOS trên cloud, có gói miễn phí) với cùng các bước.

## Lưu ý về dữ liệu bản cũ

Không có code bản 1.0 nên không biết bản cũ lưu bookmark và mẫu khóa ở đâu. Sau khi cập nhật,
người dùng cũ sẽ phải đặt lại mẫu khóa và bookmark cũ sẽ không chuyển sang.
