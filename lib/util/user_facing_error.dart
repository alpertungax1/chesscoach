/// Error text shown on the profile screens.
///
/// Drift surfaces raw SQLite errors, including the failing statement and its
/// parameters. Those messages are long and technical, so map the cases a user
/// can act on and keep everything else short. Unrecognised errors keep their
/// original text; the helper never invents a cause.
String describeAuthError(Object error) {
  final raw = error.toString().trim();
  final lower = raw.toLowerCase();
  if (lower.contains('database is locked') || lower.contains('sqlite_busy')) {
    return 'Veritabani mesgul. ChessCoach baska bir pencerede acik olabilir; '
        'diger pencereyi kapatip tekrar deneyin.';
  }
  if (lower.contains('readonly database') ||
      lower.contains('attempt to write a readonly')) {
    return 'Veritabani dosyasina yazilamiyor. Klasor izinlerini kontrol edin.';
  }
  if (lower.contains('disk i/o error') ||
      lower.contains('database disk image is malformed')) {
    return 'Veritabani dosyasi okunamiyor. Son yedegi geri yuklemeyi deneyin.';
  }
  const badStatePrefix = 'Bad state: ';
  if (raw.startsWith(badStatePrefix)) {
    return raw.substring(badStatePrefix.length);
  }
  if (raw.length > 300) {
    return '${raw.substring(0, 300)}...';
  }
  return raw;
}
