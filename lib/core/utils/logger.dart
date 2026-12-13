import 'package:flutter/foundation.dart';
import 'package:faiz_ul_kitab/core/config/app_config.dart';

class AppLogger {
  static void log(String message, {String tag = 'APP'}) {
    if (AppConfig.enableLogging && kDebugMode) {
      debugPrint('[$tag] $message');
    }
  }

  static void error(String message, {dynamic error, StackTrace? stackTrace, String tag = 'ERROR'}) {
    if (AppConfig.enableLogging && kDebugMode) {
      debugPrint('[$tag] $message');
      if (error != null) debugPrint('[$tag] Error details: $error');
      if (stackTrace != null) debugPrint('[$tag] StackTrace: $stackTrace');
    }
  }
}
