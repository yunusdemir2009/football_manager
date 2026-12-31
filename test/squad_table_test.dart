import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/engine.dart';
import 'package:football_manager/core/theme/app_theme.dart';
import 'package:football_manager/ui/player_screen.dart';
import 'package:football_manager/ui/squad_table.dart';

Player _p(int id, String name, String grp, int ca, int age) => Player(
      id: id,
      name: name,
      age: age,
      teamId: 1,
      position: grp,
      grp: grp,
      finishing: 10,
      passing: 12,
      tackling: 8,
      vision: 15,
      stamina: 11,
      ca: ca,
      pa: ca,
      value: 2000000,
      wage: 240000,
    );

Widget _app(Widget child) => MaterialApp(theme: AppTheme.dark, home: Scaffold(body: child));

void main() {
  final players = [
    _p(1, 'Kaleci Bir', 'GK', 50, 30),
    _p(2, 'Forvet Cok Uzun Isimli Oyuncu', 'FWD', 70, 22),
    _p(3, 'Stoper', 'DEF', 60, 27),
  ];

  testWidgets('kadro tablosu telefonda tasmadan cizilir, siralanir ve filtrelenir', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Player? tapped;
    await tester.pumpWidget(_app(SquadTable(players: players, starters: const {1}, captainId: 1, onTap: (p) => tapped = p)));
    expect(tester.takeException(), isNull);
    double y(String n) => tester.getTopLeft(find.text(n)).dy;
    expect(y('Kaleci Bir (K)'), lessThan(y('Stoper'))); // mevki sirasi

    await tester.tap(find.text('Güç'));
    await tester.pump();
    expect(y('Forvet Cok Uzun Isimli Oyuncu'), lessThan(y('Stoper')));

    await tester.tap(find.widgetWithText(ChoiceChip, 'DF'));
    await tester.pump();
    expect(find.text('Kaleci Bir (K)'), findsNothing);
    await tester.tap(find.text('Stoper'));
    expect(tapped?.id, 3);
  });

  testWidgets('ozellik izgarasi degerleri gosterir', (tester) async {
    await tester.pumpWidget(_app(const AttributeGrid(values: {'Pas': 17, 'Vizyon': 4})));
    expect(find.text('17'), findsOneWidget);
    expect(find.text('Vizyon'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
