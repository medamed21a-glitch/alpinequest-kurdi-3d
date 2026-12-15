import 'package:alpinequest_kurdi_3d/utils/localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

void main() {
  test('default labels are Kurmanji Latin and locale can change', () {
    expect(KurdishText.locale.languageCode, 'kmr');
    expect(KurdishText.t('map'), 'Nexşe');
    KurdishText.locale = const Locale('en');
    expect(KurdishText.t('map'), 'Map');
    KurdishText.locale = const Locale('kmr');
  });
}
