import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logging/app_logger.dart';
import 'app.dart';

/// Bootstraps logging, system chrome, error boundaries, and Riverpod scope.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Room for a few screens of thumbnails and the open photo, not for everything scrolled past.
  PaintingBinding.instance.imageCache
    ..maximumSize = 600
    ..maximumSizeBytes = 80 << 20;

  final logger = AppLogger();

  FlutterError.onError = (FlutterErrorDetails details) {
    logger.error('FlutterError', details.exception, details.stack);
  };

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    ProviderScope(
      // Disable Riverpod 3's default retry loop so platform/DB errors surface honestly.
      retry: (_, _) => null,
      child: const PersonalMediaHubApp(),
    ),
  );
}
