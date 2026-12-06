enum AppErrorType {
  network,
  authentication,
  authorization,
  validation,
  server,
  configuration,
  unknown,
}

class AppException implements Exception {
  final AppErrorType type;
  final String message;
  final int? statusCode;

  const AppException({
    required this.type,
    required this.message,
    this.statusCode,
  });

  @override
  String toString() => message;
}
