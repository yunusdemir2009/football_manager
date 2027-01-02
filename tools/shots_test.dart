// Gercek veritabaniyla ekranlari cizip PNG'leri gunluge yazar (CI icin).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/game_state.dart';
import 'package:football_manager/core/theme/app_theme.dart';
import 'package:football_manager/data/game_db.dart';
import 'package:football_manager/ui/screens.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _font(String family, List<String> files) async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File('$dir/$f').readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  testWidgets('ekran goruntuleri', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late GameDb gdb;
    late GameState game;
    await tester.runAsync(() async {
      await _font('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
      await _font('MaterialIcons', ['MaterialIcons-Regular.otf']);
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      gdb = await GameDb.open();
      final clubs = await gdb.allClubs();
      final club = clubs.firstWhere((c) => c['name'] == 'Galatasaray');
      game = await GameState.create(gdb, club['league_id'] as int, club['id'] as int);
      await game.quickPlayWeek();
      await game.quickPlayWeek();
    });

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    Future<void> shot(String name) async {
      await settle();
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await b.toImage();
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final s = base64Encode(png!.buffer.asUint8List());
        for (var i = 0, n = 0; i < s.length; i += 4000, n++) {
          // ignore: avoid_print
          print('SHOT|$name|$n|${s.substring(i, i + 4000 > s.length ? s.length : i + 4000)}');
        }
      });
    }

    Future<void> app(Widget home) async {
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.dark, home: home),
      ));
    }

    Future<void> tapText(String text) async {
      await tester.tap(find.text(text).last);
      await settle();
    }

    await app(HomeScreen(game: game, slot: 1));
    await shot('01_mac');
    await tapText('Tablo');
    await shot('02_tablo');
    await tapText('Fikstür');
    await shot('03_fikstur');
    await tapText('Kadro');
    await shot('04_kadro');
    await tester.tap(find.text('Güç'));
    await settle();
    await tapText('Victor Osimhen');
    await shot('05_profil');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle();
    await tapText('Taktik');
    await shot('06_taktik');
    await tapText('Transfer');
    await shot('07_transfer');
    await tapText('Kulüp');
    await shot('08_kulup');
    await app(StartScreen(gdb: gdb));
    await shot('09_baslangic');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
