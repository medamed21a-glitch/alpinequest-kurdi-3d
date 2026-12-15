import 'package:flutter/material.dart';
import 'package:kurdish_localization_plus/flutter_kurdish_localization.dart';
import 'screens/map_screen.dart';

void main() {
  runApp(const AlpineKurdiApp());
}

class AlpineKurdiApp extends StatelessWidget {
  const AlpineKurdiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AlpineQuest Kurdî 3D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      localizationsDelegates: const [
        KurdishMaterialLocalizations.delegate,
        KurdishWidgetLocalizations.delegate,
        KurdishCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ckb'), // Sorani (RTL)
        Locale('kmr'), // Kurmanji (LTR)
        Locale('en'),  // Yedek
      ],
      locale: const Locale('ckb'),
      home: const MapScreen(),
    );
  }
}