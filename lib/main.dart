import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/backend/backend.dart';
import 'core/config/app_config.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  final prefs = await SharedPreferences.getInstance();
  Backend backend;
  try {
    backend = await Backend.init(config);
  } catch (e) {
    runApp(StartupErrorApp(error: e.toString()));
    return;
  }
  runApp(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend),
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: const ArkadaApp(),
    ),
  );
}
