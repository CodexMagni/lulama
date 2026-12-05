# Changelog

All notable changes to LULAMA. Versions follow `major.minor.patch+build` (see `flutter_app/pubspec.yaml`).

## 1.0.0 (build 1): first public release

### New
- **Orchid Editorial design:** the new default look, with layered light, two-tone headings and a glowing orb on empty screens and in voice. There are 15+ designs in Design Studio.
- **Smart search:**
  - forgives typos, missing spaces, punctuation and short forms;
  - offers "Did you mean…?" and closest matches;
  - has type filters.
- **About screen:** shows the version, open-source licences, a privacy summary and a feedback contact.
- **Release setup:**
  - signed release builds with a private upload key;
  - shrunk and obfuscated code;
  - a privacy policy, store listing and release guide.

### Improved
- **Equaliser:** volume match keeps music at the same loudness when bass is boosted; an optional loudness boost of up to +6 dB.
- **Speed:**
  - the library builds in the background for large collections;
  - rescans only read what changed;
  - the database is indexed.
- **Reduce effects:** turns off blur and decorative animation, and can switch on automatically with Battery Saver.
- **Accessibility:**
  - buttons and tiles are announced with their names and actions;
  - text contrast is at least 4.5:1 in every design.

### Fixed
- Taps on list rows now show a ripple again (it was hidden behind the background).
- The Vinyl Arc player could show a blank screen on some phones.
- Removed the "ignore battery optimisations" permission. Google Play doesn't allow it for music players. The Permissions screen now opens the phone's battery settings instead.
