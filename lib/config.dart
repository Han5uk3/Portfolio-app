// Values come from .env at build time (--dart-define-from-file=.env).
// statsKey has to match STATS_KEY on the worker. Don't commit .env.
class Config {
  static const statsUrl = String.fromEnvironment('STATS_URL');
  static const statsKey = String.fromEnvironment('STATS_KEY');

  static const siteUrl = 'https://adnanyousuf.pages.dev';

  static bool get isConfigured => statsUrl.isNotEmpty && statsKey.isNotEmpty;

  static const notConfiguredMessage =
      'This build has no server settings. Build it with `--dart-define-from-file=.env` (see .env.example).';
}
