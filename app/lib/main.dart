import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/store.dart';
import 'services/notifications.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await AppStore.instance.load();
  await Notifications.instance.init();
  AppStore.instance.onDataChanged = Notifications.instance.rescheduleAll;
  runApp(const MeuAutoApp());
  // Pede a permissão de notificações logo na abertura (Android 13+).
  await Notifications.instance.requestPermission();
  await Notifications.instance.rescheduleAll();
}

class MeuAutoApp extends StatelessWidget {
  const MeuAutoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Meu Auto',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const HomeShell(),
      );
}
