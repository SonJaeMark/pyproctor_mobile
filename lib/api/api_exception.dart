class ApiException implements Exception {
  const ApiException(this.message, [this.statusCode = 0]);
  final String message;
  final int statusCode;

  @override
  String toString() => message;
}

/// Access token rejected and could not be refreshed: the user must sign in again.
class SessionExpiredException extends ApiException {
  const SessionExpiredException([
    String message = 'Your session has expired. Please sign in again.',
  ]) : super(message, 401);
}