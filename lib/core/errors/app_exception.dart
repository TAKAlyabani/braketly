/// User-facing exception whose [toString] is just the clean [message].
class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}
