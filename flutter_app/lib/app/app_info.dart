/// Facts about this build of LULAMA, shown on the About screen.
///
/// Keep [version] and [build] in step with `version:` in pubspec.yaml
/// (a test checks this).
abstract final class AppInfo {
  static const name = 'LULAMA';
  static const version = '1.0.0';
  static const build = 1;

  /// Where feedback and privacy questions go.
  /// Replace before publishing (see docs/RELEASE_GUIDE.md).
  static const supportEmail = 'support@example.com';

  static const tagline = 'Your music, beautifully yours.';
}
