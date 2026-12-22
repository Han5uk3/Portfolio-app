const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdayNames = _days;

String twoDigits(int n) => n.toString().padLeft(2, '0');

String clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${twoDigits(t.minute)} ${t.hour < 12 ? 'AM' : 'PM'}';
}

String hourLabel(int hour) {
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h ${hour < 12 ? 'AM' : 'PM'}';
}

String shortDate(DateTime t) => '${t.day} ${_months[t.month - 1]}';

String monthYear(DateTime t) => '${_months[t.month - 1]} ${t.year}';

// Today, 9:41 PM / Yesterday, 9:41 PM / Tue 22 Dec, 9:41 PM / 22 Dec 2025, 9:41 PM
String dateTime(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today, ${clock(t)}';
  if (diff == 1) return 'Yesterday, ${clock(t)}';
  if (diff < 7) return '${_days[t.weekday - 1]} ${shortDate(t)}, ${clock(t)}';
  if (t.year == now.year) return '${shortDate(t)}, ${clock(t)}';
  return '${shortDate(t)} ${t.year}, ${clock(t)}';
}

String fullDateTime(DateTime t) {
  final year = t.year == DateTime.now().year ? '' : ' ${t.year}';
  return '${_days[t.weekday - 1]} ${shortDate(t)}$year, ${clock(t)}';
}

// just now / 5 min ago / 3 h ago / 2 days ago
String ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  if (d.inDays < 30) return d.inDays == 1 ? '1 day ago' : '${d.inDays} days ago';
  return shortDate(t);
}

// 4s / 1m 35s / 1h 02m
String duration(Duration d) {
  if (d.inSeconds < 1) return 'under a second';
  if (d.inMinutes < 1) return '${d.inSeconds}s';
  if (d.inHours < 1) return '${d.inMinutes}m ${twoDigits(d.inSeconds % 60)}s';
  return '${d.inHours}h ${twoDigits(d.inMinutes % 60)}m';
}

String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

String percent(int part, int whole) => whole == 0 ? '0%' : '${(part * 100 / whole).round()}%';

/* ── Places ─────────────────────────────────────────────── */

const _countries = {
  'IN': 'India', 'AE': 'United Arab Emirates', 'SA': 'Saudi Arabia', 'KW': 'Kuwait', 'QA': 'Qatar', 'OM': 'Oman',
  'BH': 'Bahrain', 'US': 'United States', 'GB': 'United Kingdom', 'CA': 'Canada', 'AU': 'Australia', 'NZ': 'New Zealand',
  'DE': 'Germany', 'FR': 'France', 'NL': 'Netherlands', 'IE': 'Ireland', 'ES': 'Spain', 'IT': 'Italy', 'PT': 'Portugal',
  'SE': 'Sweden', 'NO': 'Norway', 'DK': 'Denmark', 'FI': 'Finland', 'PL': 'Poland', 'CH': 'Switzerland', 'AT': 'Austria',
  'BE': 'Belgium', 'SG': 'Singapore', 'MY': 'Malaysia', 'ID': 'Indonesia', 'PH': 'Philippines', 'TH': 'Thailand',
  'VN': 'Vietnam', 'JP': 'Japan', 'KR': 'South Korea', 'CN': 'China', 'HK': 'Hong Kong', 'TW': 'Taiwan',
  'PK': 'Pakistan', 'BD': 'Bangladesh', 'LK': 'Sri Lanka', 'NP': 'Nepal', 'MV': 'Maldives', 'EG': 'Egypt',
  'JO': 'Jordan', 'LB': 'Lebanon', 'TR': 'Turkey', 'IL': 'Israel', 'IR': 'Iran', 'IQ': 'Iraq', 'ZA': 'South Africa',
  'NG': 'Nigeria', 'KE': 'Kenya', 'MA': 'Morocco', 'BR': 'Brazil', 'MX': 'Mexico', 'AR': 'Argentina', 'RU': 'Russia',
  'UA': 'Ukraine', 'RO': 'Romania', 'CZ': 'Czechia', 'GR': 'Greece', 'HU': 'Hungary',
};

String countryName(String? code) => code == null ? 'Unknown country' : (_countries[code.toUpperCase()] ?? code.toUpperCase());

// "IN" -> flag emoji
String flag(String? code) {
  if (code == null || code.length != 2 || code == 'XX' || code == 'T1') return '🌐';
  final c = code.toUpperCase();
  return String.fromCharCodes([c.codeUnitAt(0) + 127397, c.codeUnitAt(1) + 127397]);
}

// "Kochi, Kerala, India", skips blanks and repeats
String place({String? city, String? region, String? country}) {
  final parts = <String>[];
  for (final p in [city, region, country == null ? null : countryName(country)]) {
    if (p != null && p.isNotEmpty && !parts.contains(p)) parts.add(p);
  }
  return parts.isEmpty ? 'an unknown place' : parts.join(', ');
}

/* ── Sources, devices, page parts, actions ─────────────── */

String sourceName(String? s) {
  if (s == null || s.isEmpty) return 'Unknown';
  return s == 'Direct' ? 'Direct link' : s;
}

String sourceHint(String? s) => switch (s) {
      'Direct' => 'Typed the address, used a bookmark, or tapped the link in a chat app such as WhatsApp.',
      'LinkedIn' => 'Came from LinkedIn (your profile, a post or a message).',
      'Google' => 'Found you through Google search.',
      'GitHub' => 'Came from your GitHub profile or a repository.',
      _ => 'Came from $s.',
    };

String _article(String word) => RegExp(r'^[aeiouAEIOU]').hasMatch(word) ? 'an $word' : 'a $word';

String deviceSentence(String? device, String? os) {
  final d = (device ?? '').toLowerCase();
  final kind = d.isEmpty ? 'device' : d;
  if (os == null || os == 'Other') return _article(kind);
  if (kind == 'desktop') return os == 'macOS' ? 'a Mac' : _article('$os computer');
  if (os == 'iOS') return kind == 'tablet' ? 'an iPad' : 'an iPhone';
  return _article('$os $kind');
}

// page order. github is gone from the site but old visits still have it
const sectionOrder = ['top', 'work', 'experience', 'skills', 'services', 'about', 'contact'];

String sectionName(String id) => switch (id) {
      'top' => 'Top of the page',
      'work' => 'My works',
      'experience' => 'Experience',
      'skills' => 'Skills',
      'services' => 'How I can help',
      'about' => 'About',
      'contact' => 'Contact',
      'github' => 'GitHub',
      _ => id,
    };

String pageName(String? path) {
  final p = (path ?? '/').split('?').first;
  final clean = p.length > 1 && p.endsWith('/') ? p.substring(0, p.length - 1) : p;
  return switch (clean) {
    '' || '/' || '/index.html' => 'Home page',
    '/hire' => 'Hire me page',
    _ => clean,
  };
}

bool isHomePage(String? path) => pageName(path) == 'Home page';

const contactActions = {'discuss_role', 'start_project', 'email_click', 'email_copy', 'phone', 'whatsapp', 'linkedin'};

// detail = app name
const appActions = {'project_details', 'store_link'};

bool _has(String? s) => s != null && s.trim().isNotEmpty;

String _from(String? detail) => switch (detail?.trim().toLowerCase()) {
      'contact' => ' (from Contact)',
      'profile card' => ' (from the profile card)',
      'hire page' || 'hire' => ' (from the Hire me page)',
      null || '' => '',
      final other => ' (from $other)',
    };

String _where(String? detail) => switch (detail?.trim().toLowerCase()) {
      'nav' => ' (top bar)',
      'menu' => ' (menu)',
      'hero' => ' (top of the page)',
      'profile card' => ' (profile card)',
      null || '' => '',
      final other => ' ($other)',
    };

String actionName(String name, [String? detail]) => switch (name) {
      'hire_me' => 'Clicked “Hire me”${_where(detail)}',
      'view_work' => 'Clicked “View my work”',
      'tell_project' => 'Clicked “Tell me about your project”',
      'discuss_role' => 'Opened the form for a full-time role',
      'start_project' => 'Opened the form for a freelance project',
      'email_click' => 'Clicked your email address${_from(detail)}',
      'email_copy' => 'Copied your email address', // old
      'phone' => 'Tapped your phone number', // old
      'whatsapp' => 'Opened WhatsApp to message you',
      'linkedin' => 'Opened your LinkedIn',
      'github' => 'Opened your GitHub', // old
      'project_details' => _has(detail) ? 'Read the details of $detail' : 'Read an app’s details',
      'store_link' => _has(detail) ? 'Opened $detail' : 'Opened an app store page',
      'photo_open' => 'Opened your profile card',
      'theme_toggle' => 'Switched the site’s theme${_has(detail) ? ' ($detail)' : ''}',
      _ => name.replaceAll('_', ' '),
    };

String actionIconName(String name) => switch (name) {
      'email_click' || 'email_copy' => 'mail',
      'discuss_role' || 'start_project' => 'form',
      'phone' || 'whatsapp' => 'phone',
      'linkedin' || 'github' || 'store_link' => 'link',
      'project_details' => 'info',
      'hire_me' || 'tell_project' => 'star',
      'photo_open' => 'person',
      _ => 'tap',
    };

String languageName(String? code) {
  if (code == null || code.isEmpty) return 'Unknown';
  const names = {'en': 'English', 'ar': 'Arabic', 'ml': 'Malayalam', 'hi': 'Hindi', 'ta': 'Tamil', 'ur': 'Urdu',
    'fr': 'French', 'de': 'German', 'es': 'Spanish', 'pt': 'Portuguese', 'ru': 'Russian', 'zh': 'Chinese', 'ja': 'Japanese'};
  final parts = code.split('-');
  final lang = names[parts.first.toLowerCase()] ?? parts.first;
  return parts.length > 1 ? '$lang (${countryName(parts[1])})' : lang;
}

String speedVerdict(int ms) => ms <= 0 ? 'Not measured yet' : ms < 1000 ? 'Fast' : ms < 2500 ? 'OK' : 'Slow';
