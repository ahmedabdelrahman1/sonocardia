import 'package:logger/logger.dart';

// Create a Logger instance
final logger = Logger(
  printer: PrettyPrinter(
    methodCount: 0, // Number of method calls to be displayed
    errorMethodCount: 8, // Number of method calls if stacktrace is provided
    lineLength: 120, // Width of the output
    colors: true, // Colorful log messages
    printEmojis: true, // Print an emoji for each log level
    printTime: false, // Should each log print contain a timestamp
  ),
);

// Example usage of the logger
void logDebug(String message) {
  logger.d(message); // Debug log
}

void logInfo(String message) {
  logger.i(message); // Info log
}

void logWarning(String message) {
  logger.w(message); // Warning log
}

void logError(String message, {dynamic error, StackTrace? stackTrace}) {
  logger.e(message, error: error, stackTrace: stackTrace); // Error log
}

void logVerbose(String message) {
  logger.v(message); // Verbose log
}

void logWtf(String message) {
  logger.wtf(message); // What a terrible failure log
}