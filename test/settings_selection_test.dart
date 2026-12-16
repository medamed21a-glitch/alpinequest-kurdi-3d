import 'package:alpinequest_kurdi_3d/screens/settings_screen.dart';
import 'package:alpinequest_kurdi_3d/utils/localization.dart';
import 'package:alpinequest_kurdi_3d/widgets/layer_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tapping language row opens choices and applies selection', (
    tester,
  ) async {
    KurdishText.locale = const Locale('kmr');
    Locale? selectedLocale;
    bool? selectedMetric;
    bool? selectedTerrain;
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          terrainEnabled: true,
          hillshadeEnabled: true,
          threeDimensional: true,
          metric: true,
          onTerrainChanged: (value) => selectedTerrain = value,
          onHillshadeChanged: (_) {},
          onThreeDimensionalChanged: (_) {},
          onMetricChanged: (value) => selectedMetric = value,
          onLocaleChanged: (locale) => selectedLocale = locale,
        ),
      ),
    );

    await tester.tap(find.text(KurdishText.t('language')));
    await tester.pumpAndSettle();
    expect(find.text(KurdishText.t('sorani')), findsOneWidget);

    await tester.tap(find.text(KurdishText.t('sorani')));
    await tester.pumpAndSettle();
    expect(selectedLocale?.languageCode, 'ckb');

    await tester.tap(find.text(KurdishText.t('units')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(KurdishText.t('imperial')));
    await tester.pumpAndSettle();
    expect(selectedMetric, isFalse);
    expect(find.text(KurdishText.t('imperial')).first, findsOneWidget);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(selectedTerrain, isFalse);
  });

  testWidgets('layer panel displays selectable map styles', (tester) async {
    String? selectedStyle;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayerPanel(
            opacity: 1,
            contrast: 0.5,
            saturation: 0.5,
            terrainExaggeration: 1.5,
            mapStyle: 'topographic',
            onOpacityChanged: (_) {},
            onContrastChanged: (_) {},
            onSaturationChanged: (_) {},
            onTerrainExaggerationChanged: (_) {},
            onMapStyleChanged: (value) => selectedStyle = value,
          ),
        ),
      ),
    );

    expect(find.text(KurdishText.t('topographic')), findsOneWidget);
    expect(find.text(KurdishText.t('satellite')), findsOneWidget);
    expect(find.text(KurdishText.t('hybrid')), findsOneWidget);
    expect(find.text(KurdishText.t('dark_map')), findsOneWidget);
    await tester.tap(find.text(KurdishText.t('satellite')));
    expect(selectedStyle, 'satellite');
  });
}
