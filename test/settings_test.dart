import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/settings.dart';

void main() {
  test('ayar metni gidiş-dönüş', () {
    final s = AppSettings.instance;
    s.applyMap({'theme': '2', 'scale': '3', 'haptics': '0'});
    expect(s.theme, 2);
    expect(s.textScale, 1.3);
    expect(s.haptics, false);
    final back = parseSettings(serializeSettings(s.toMap()));
    expect(back['theme'], '2');
    expect(back['scale'], '3');
    expect(back['haptics'], '0');
  });

  test('bozuk ayarlar varsayılana düşer', () {
    final s = AppSettings.instance;
    s.applyMap(parseSettings('theme=99\nscale=abc\nçöp satır\nhaptics=1'));
    expect(s.theme, 2); // clamp(0,2)
    expect(s.scaleIndex, 1);
    expect(s.haptics, true);
    expect(parseSettings('=x\nbos'), isEmpty);
  });
}
