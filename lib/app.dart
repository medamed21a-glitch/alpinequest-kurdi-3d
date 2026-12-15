import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/map_screen.dart';
import 'utils/localization.dart';

class AlpineKurdiApp extends StatefulWidget {
  const AlpineKurdiApp({super.key});

  @override
  State<AlpineKurdiApp> createState() => _AlpineKurdiAppState();
}

class _AlpineKurdiAppState extends State<AlpineKurdiApp> {
  Locale _locale = const Locale('kmr');

  void _changeLocale(Locale locale) {
    setState(() {
      _locale = locale;
      KurdishText.locale = locale;
    });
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
          seedColor: const Color(0xFF35C7A1),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF101820),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF101820),
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xF21A2631),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0x334D6675)),
          ),
        ),
      ),
      locale: _locale,
      supportedLocales: const [Locale('ckb'), Locale('kmr'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: _locale.languageCode == 'ckb'
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: child ?? const SizedBox.shrink(),
      ),
      home: MapScreen(onLocaleChanged: _changeLocale),
    );
  }
}
