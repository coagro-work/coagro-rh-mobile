/// Turning what someone typed into a base URL.
///
/// People type `hr.company.com`, `HR.Company.com/`, `http://192.168.1.9:8000`
/// and `https://hr.company.com/api/v1/` — all meaning the same server. Getting
/// this wrong surfaces later as a confusing auth error, so it is normalised
/// once, here, and tested.
library;

import '../../l10n/l10n.dart';

/// Cleartext policy.
///
/// `http://` is permitted, but only for private addresses — LAN and
/// `.local` self-hosted installs, which are a real part of this product's
/// deployment story. Allowing it for *any* host a user types would not be a
/// concession, it would be a hole: every token and payslip in the clear on
/// whatever network they happen to be on.
class HostNormalisationResult {
  const HostNormalisationResult._({
    required this.host,
    required this.isCleartext,
  }) : error = null;

  const HostNormalisationResult.failure(String message)
    : host = '',
      isCleartext = false,
      error = message;

  /// Normalised origin, e.g. `https://hr.company.com` — no trailing slash,
  /// no path.
  final String host;

  /// True when this resolves to plain `http://`, so the UI can warn.
  final bool isCleartext;

  final String? error;

  bool get isValid => error == null;
}

/// RFC1918 and friends, plus `.local` and loopback.
bool isPrivateHost(String hostname) {
  final name = hostname.toLowerCase();
  if (name == 'localhost' || name.endsWith('.local')) return true;

  final parts = name.split('.');
  if (parts.length != 4) return false;
  final octets = parts.map(int.tryParse).toList();
  if (octets.any((o) => o == null || o < 0 || o > 255)) return false;

  final [a!, b!, _, _] = octets;
  if (a == 10) return true;
  if (a == 127) return true;
  if (a == 192 && b == 168) return true;
  if (a == 172 && b >= 16 && b <= 31) return true;
  // Link-local.
  if (a == 169 && b == 254) return true;
  return false;
}

HostNormalisationResult normaliseHost(String input) {
  var text = input.trim();
  if (text.isEmpty) {
    return HostNormalisationResult.failure(l10n.apiHostEmpty);
  }

  // Default to https. Never silently downgrade.
  if (!text.contains('://')) text = 'https://$text';

  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty) {
    return HostNormalisationResult.failure(l10n.apiHostInvalid);
  }

  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') {
    return HostNormalisationResult.failure(l10n.apiHostScheme);
  }

  if (scheme == 'http' && !isPrivateHost(uri.host)) {
    return HostNormalisationResult.failure(l10n.apiHostPublicHttp);
  }

  final port = uri.hasPort ? ':${uri.port}' : '';
  return HostNormalisationResult._(
    host: '$scheme://${uri.host.toLowerCase()}$port',
    isCleartext: scheme == 'http',
  );
}
