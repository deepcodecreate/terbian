import 'package:flutter_test/flutter_test.dart';
import 'package:terbian/core/settings.dart';

void main() {
  test('default settings are available before loading saved preferences', () {
    final settings = AppSettings.instance;

    expect(settings.themeId, 'termux');
    expect(settings.fontSize, 14);
    expect(settings.cursorBlink, isFalse);
    expect(settings.terminalOpacity, 55);
  });
}
