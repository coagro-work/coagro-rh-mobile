/// Every failure the UI branches on, named.
///
/// Widgets never see a DioException or a raw status code. The interceptor
/// stack maps everything into one of these at the boundary, so a screen can
/// switch on a case rather than guess what 400 meant this time.
///
/// Several cases exist because the Horilla backend has distinct failure modes
/// that all surface as the same HTTP status, and the sign-in screen has to
/// explain them in words a person can act on:
///
/// * [ApiThrottled] and [ApiLockedOut] are both 429 -- one is the request
///   rate limiter, the other is django-axes locking the account after five
///   bad passwords. "Slow down" and "your account is locked" are not the
///   same message.
/// * [ApiNoCompany] is a 403 meaning the account has no company assigned, so
///   the API refuses everything. It is unrecoverable by the user and needs to
///   say so rather than looking like a password problem.
library;

import '../../l10n/l10n.dart';

sealed class ApiFailure implements Exception {
  const ApiFailure([String? message]) : _message = message;

  /// What the server (or the caller) said, when it said anything. Never
  /// translated: server text is shown as the server wrote it.
  final String? _message;

  /// The case's own wording, in the app's language. Not a const default
  /// parameter because a const cannot reach the string catalog.
  String get _defaultMessage;

  /// Safe to show a user as-is.
  String get message => _message ?? _defaultMessage;

  @override
  String toString() => '$runtimeType: $message';
}

/// No usable connection, DNS failure, or the host never answered.
final class ApiNetwork extends ApiFailure {
  const ApiNetwork([super.message]);

  @override
  String get _defaultMessage => l10n.apiNetwork;
}

/// The connection was made but the server did not answer in time.
final class ApiTimeout extends ApiFailure {
  const ApiTimeout([super.message]);

  @override
  String get _defaultMessage => l10n.apiTimeout;
}

/// TLS could not be established or verified.
final class ApiTls extends ApiFailure {
  const ApiTls([super.message]);

  @override
  String get _defaultMessage => l10n.apiTls;
}

/// 401. Credentials are wrong, or the session is over and refresh failed.
final class ApiUnauthenticated extends ApiFailure {
  const ApiUnauthenticated([super.message]);

  @override
  String get _defaultMessage => l10n.apiUnauthenticated;
}

/// 403. Authenticated, but not permitted.
final class ApiForbidden extends ApiFailure {
  const ApiForbidden([super.message]);

  @override
  String get _defaultMessage => l10n.apiForbidden;
}

/// 403 with the backend's "not assigned to a company" signal. Distinct because
/// the user cannot fix it -- an administrator has to.
final class ApiNoCompany extends ApiFailure {
  const ApiNoCompany([super.message]);

  @override
  String get _defaultMessage => l10n.apiNoCompany;
}

/// 404.
final class ApiNotFound extends ApiFailure {
  const ApiNotFound([super.message]);

  @override
  String get _defaultMessage => l10n.apiNotFound;
}

/// 400 with field errors, as DRF returns them: {"field": ["problem", ...]}.
final class ApiValidation extends ApiFailure {
  const ApiValidation(this.fieldErrors, [super.message]);

  @override
  String get _defaultMessage => l10n.apiValidation;

  final Map<String, List<String>> fieldErrors;

  /// First problem reported for [field], if any.
  String? forField(String field) {
    final errors = fieldErrors[field];
    return (errors == null || errors.isEmpty) ? null : errors.first;
  }
}

/// 429 from the rate limiter. [retryAfter] is the server's hint, when given.
final class ApiThrottled extends ApiFailure {
  const ApiThrottled({this.retryAfter, String? message}) : super(message);

  @override
  String get _defaultMessage => l10n.apiThrottled;

  final Duration? retryAfter;
}

/// 429 from django-axes: the account is locked after repeated bad passwords.
final class ApiLockedOut extends ApiFailure {
  const ApiLockedOut([super.message]);

  @override
  String get _defaultMessage => l10n.apiLockedOut;
}

/// The host answered, but is not a Horilla server, or is too old to talk to.
final class ApiIncompatibleServer extends ApiFailure {
  const ApiIncompatibleServer([super.message]);

  @override
  String get _defaultMessage => l10n.apiIncompatibleServer;
}

/// 5xx.
final class ApiServer extends ApiFailure {
  const ApiServer([super.message]);

  @override
  String get _defaultMessage => l10n.apiServer;
}

/// Anything unrecognised. Kept so the UI always has a case to fall into.
final class ApiUnknown extends ApiFailure {
  const ApiUnknown([super.message]);

  @override
  String get _defaultMessage => l10n.apiUnknown;
}
