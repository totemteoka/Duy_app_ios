/// Chỗ khác nhau giữa iPhone và Android trong câu chữ. main() điền lúc mở app;
/// để mặc định thì mọi câu là của iPhone.
class Phone {
  static bool android = false;

  /// Số phiên bản Android (30 là Android 11). iPhone luôn là 0.
  static int sdk = 0;

  static String get face => android ? 'fingerprint or face' : 'Face ID';
  static String get lockHint =>
      android ? 'Set up a screen lock on this phone first.' : 'Set up Face ID or a passcode on this device first.';
  static String get photos => android ? 'your gallery' : 'Photos';

  /// Câu nói thêm sau khi xóa: lúc nào mới thật sự có chỗ trống.
  static String get afterDelete => !android
      ? ' Empty Recently Deleted in Photos to get the space back.'
      : sdk >= 30
          ? ' They stay in the trash for up to 30 days before the space is freed.'
          : '';
}
