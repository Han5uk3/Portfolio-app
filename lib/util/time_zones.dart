// Rough guess at the sender's local time from country (+ city where a country
// has several zones). null if unsure.

import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _ready = false;

const _byCountry = {
  'AE': 'Asia/Dubai', 'IN': 'Asia/Kolkata', 'SA': 'Asia/Riyadh', 'KW': 'Asia/Kuwait', 'QA': 'Asia/Qatar',
  'OM': 'Asia/Muscat', 'BH': 'Asia/Bahrain', 'GB': 'Europe/London', 'IE': 'Europe/Dublin', 'DE': 'Europe/Berlin',
  'FR': 'Europe/Paris', 'NL': 'Europe/Amsterdam', 'ES': 'Europe/Madrid', 'IT': 'Europe/Rome', 'PT': 'Europe/Lisbon',
  'SE': 'Europe/Stockholm', 'NO': 'Europe/Oslo', 'DK': 'Europe/Copenhagen', 'FI': 'Europe/Helsinki',
  'PL': 'Europe/Warsaw', 'CH': 'Europe/Zurich', 'AT': 'Europe/Vienna', 'BE': 'Europe/Brussels',
  'CZ': 'Europe/Prague', 'GR': 'Europe/Athens', 'HU': 'Europe/Budapest', 'RO': 'Europe/Bucharest',
  'UA': 'Europe/Kiev', 'TR': 'Europe/Istanbul', 'SG': 'Asia/Singapore', 'MY': 'Asia/Kuala_Lumpur',
  'PH': 'Asia/Manila', 'TH': 'Asia/Bangkok', 'VN': 'Asia/Ho_Chi_Minh', 'JP': 'Asia/Tokyo', 'KR': 'Asia/Seoul',
  'CN': 'Asia/Shanghai', 'HK': 'Asia/Hong_Kong', 'TW': 'Asia/Taipei', 'PK': 'Asia/Karachi', 'BD': 'Asia/Dhaka',
  'LK': 'Asia/Colombo', 'NP': 'Asia/Kathmandu', 'MV': 'Indian/Maldives', 'EG': 'Africa/Cairo', 'JO': 'Asia/Amman',
  'LB': 'Asia/Beirut', 'IL': 'Asia/Jerusalem', 'IR': 'Asia/Tehran', 'IQ': 'Asia/Baghdad',
  'ZA': 'Africa/Johannesburg', 'NG': 'Africa/Lagos', 'KE': 'Africa/Nairobi', 'MA': 'Africa/Casablanca',
  'AR': 'America/Argentina/Buenos_Aires', 'NZ': 'Pacific/Auckland',
};

// countries with more than one zone
const _byCity = {
  'new york': 'America/New_York', 'boston': 'America/New_York', 'washington': 'America/New_York',
  'miami': 'America/New_York', 'atlanta': 'America/New_York', 'chicago': 'America/Chicago',
  'austin': 'America/Chicago', 'dallas': 'America/Chicago', 'houston': 'America/Chicago',
  'denver': 'America/Denver', 'phoenix': 'America/Phoenix', 'los angeles': 'America/Los_Angeles',
  'san francisco': 'America/Los_Angeles', 'san jose': 'America/Los_Angeles', 'seattle': 'America/Los_Angeles',
  'toronto': 'America/Toronto', 'montreal': 'America/Toronto', 'ottawa': 'America/Toronto',
  'vancouver': 'America/Vancouver', 'calgary': 'America/Edmonton', 'sydney': 'Australia/Sydney',
  'melbourne': 'Australia/Melbourne', 'brisbane': 'Australia/Brisbane', 'perth': 'Australia/Perth',
  'adelaide': 'Australia/Adelaide', 'moscow': 'Europe/Moscow', 'saint petersburg': 'Europe/Moscow',
  'jakarta': 'Asia/Jakarta', 'são paulo': 'America/Sao_Paulo', 'sao paulo': 'America/Sao_Paulo',
  'rio de janeiro': 'America/Sao_Paulo', 'mexico city': 'America/Mexico_City',
};

tz.Location? _location(String? country, String? city) {
  final name = _byCity[city?.trim().toLowerCase()] ?? _byCountry[country?.toUpperCase()];
  if (name == null) return null;
  if (!_ready) {
    tzdata.initializeTimeZones();
    _ready = true;
  }
  try {
    return tz.getLocation(name);
  } catch (_) {
    return null;
  }
}

// shifts [time] so its fields read as the sender's wall clock
DateTime? timeThere(DateTime time, {String? country, String? city}) {
  final loc = _location(country, city);
  return loc == null ? null : tz.TZDateTime.from(time, loc);
}
