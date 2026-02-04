// Export the appropriate API implementation based on platform
export 'api_web.dart' if (dart.library.io) 'api.dart';
