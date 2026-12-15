import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:kurdish_localization_plus/flutter_kurdish_localization.dart';

import 'screens/map_screen.dart';
import 'utils/localization.dart';

class AlpineKurdiApp extends StatefulWidget {
  const AlpineKurdiApp({super.key});

  @override
  State<AlpineKurdiApp> createState() => _AlpineKurdiAppState();
}

class _AlpineKurdiAppState extends State<AlpineKurdiApp> {
  Locale _locale = const Locale('ckb');

  void _changeLocale(Locale locale) {
    setState(() => _locale = locale);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: KurdishText.t('app_name'),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4CAF50),
          brightness: Brightness.dark,
        ),
      ),
      locale: _locale,
      supportedLocales: const [
        Locale('ckb'),
        Locale('kmr'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        KurdishMaterialLocalizations.delegate,
        KurdishWidgetLocalizations.delegate,
        KurdishCupertinoLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: MapScreen(onLocaleChanged: _changeLocale),
    );
  }
}
