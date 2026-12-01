/// Errors mapped into domain terms. The data layer translates technical
/// failures into these types.
sealed class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class NetworkException extends AppException {
  const NetworkException([
    super.message = 'Cannot reach the server. Check your internet connection.',
  ]);
}

class ServerException extends AppException {
  const ServerException(this.statusCode, [String? message])
      : super(message ?? 'The server returned an error.');

  final int statusCode;

  @override
  String toString() => 'ServerException($statusCode): $message';
}

class ParsingException extends AppException {
  const ParsingException([
    super.message = 'The server response could not be read.',
  ]);
}
