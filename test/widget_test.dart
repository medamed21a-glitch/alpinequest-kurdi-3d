import 'package:alpinequest_kurdi_3d/utils/localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

void main() {
  test('default labels are Sorani and locale can change', () {
    expect(KurdishText.t('map'), 'نەخشە');
    KurdishText.locale = const Locale('en');
    expect(KurdishText.t('map'), 'Map');
    KurdishText.locale = const Locale('ckb');
  });
}
