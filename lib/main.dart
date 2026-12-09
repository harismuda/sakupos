import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/utils/issue_reporter.dart';
import 'core/utils/screen_layout.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  AppErrorLog.installGlobalHandlers();
  if (!kIsWeb && !isDesktopPlatformTarget(defaultTargetPlatform, isWeb: false)) {
    final views = binding.platformDispatcher.views;
    if (views.isNotEmpty) {
      final view = views.first;
      final physical = view.physicalSize;
      final dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
      final viewportLogical =
          physical.isEmpty ? Size.zero : Size(physical.width / dpr, physical.height / dpr);
      final classificationSize = resolveDeviceClassificationSize(
        viewportSize: viewportLogical,
        displayLogicalSize: logicalDisplaySizeFromView(view),
      );
      if (!classificationSize.isEmpty) {
        if (isPhoneViewport(classificationSize)) {
          await SystemChrome.setPreferredOrientations(const [
            DeviceOrientation.portraitUp,
            DeviceOrientation.portraitDown,
          ]);
        } else {
          await SystemChrome.setPreferredOrientations(const [
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ]);
        }
      }
    }
  }
  await initializeDateFormatting('id_ID', null);

  runApp(
    const ProviderScope(
      child: SeporsiApp(),
    ),
  );
}
