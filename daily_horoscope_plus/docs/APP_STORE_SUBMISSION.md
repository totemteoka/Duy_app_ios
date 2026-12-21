# Horoscope Plus – App Store Connect / RevenueCat

- Bundle ID: `com.nicepeople.smarthoro` (App ID 952171239). App đã chuyển sang tài khoản developer mới, vẫn giữ bundle này nên đây là bản cập nhật (nâng version), không phải app mới.
- Version: 2.0.0 (build 20)

## Subscription group: Horoscope Plus PRO

- `com.nicepeople.smarthoro.pro.weekly`: $16.99 / 1 week, Introductory Offer: Free, 3 days
- `com.nicepeople.smarthoro.pro.monthly`: $44.99 / 1 month
- `com.nicepeople.smarthoro.pro.yearly`: $159.99 / 1 year

## RevenueCat

- Entitlement: `premium` (attach all 3 products)
- Offering: `default` with packages Weekly, Monthly, Annual
- Copy the iOS public API key into the build: `--dart-define=RC_IOS_KEY=appl_xxx`
- RevenueCat project and App Store Connect In-App Purchase key must belong to the NEW developer account.

## Build iOS (Mac)

```
flutter pub get
cd ios && pod install && cd ..
flutter build ipa --release --dart-define=RC_IOS_KEY=appl_xxx
```

Do NOT pass `DEMO_PAYWALL` or `FAKE_PREMIUM` for a release build.

## Before submitting

- Legal links and support email in `lib/config.dart` are final (telegra.ph pages + nicepeople.studio@gmail.com).
- App Privacy: Purchases (linked to the app user ID, not used for tracking). No tracking.
- App Review notes: all content is for entertainment and is generated on the device. Free: today/yesterday horoscope, daily tarot card, today's moon, your Chinese zodiac animal, lucky numbers, 1 free tarot spread. PRO unlocks tomorrow/weekly/monthly/yearly horoscopes, unlimited tarot spreads, moon sign & moon calendar, Lucky Days, Chinese zodiac forecast & compatibility, numerology details and unlimited loved ones.
- Notifications: optional daily local reminder, permission is asked only when the user turns it on.
- What's New (2.0.0): Brand-new design. Tarot readings with all 78 cards. Moon phases & your Moon sign. Chinese zodiac with 2027 forecast. Lucky Days calendar. Daily reminders.
