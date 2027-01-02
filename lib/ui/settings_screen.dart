import 'package:flutter/material.dart';

import '../core/game_state.dart';
import '../core/settings.dart';
import 'screens.dart';

/// Ayarlar: tema, yazi boyutu, titresim, ses ve kayit yedekleme.
class SettingsScreen extends StatefulWidget {
  final GameState game;
  final int slot;
  const SettingsScreen({super.key, required this.game, required this.slot});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  DateTime? _backupAt;
  bool _busy = false;

  GameState get g => widget.game;

  @override
  void initState() {
    super.initState();
    _loadBackupTime();
  }

  Future<void> _loadBackupTime() async {
    final t = await g.gdb.backupTime();
    if (mounted) setState(() => _backupAt = t);
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Future<void> _backup() async {
    setState(() => _busy = true);
    try {
      await g.gdb.backup();
      await _loadBackupTime();
      if (mounted) snack(context, 'Yedek alındı');
    } catch (e) {
      if (mounted) snack(context, 'Yedek alınamadı: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _restore() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yedekten geri yükle'),
        content: Text('Bu slot, ${_backupAt == null ? 'yedek' : _fmt(_backupAt!)} tarihli yedekle değiştirilecek. Sonraki ilerleme kaybolur.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Geri yükle')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      final done = await g.gdb.restoreBackup();
      if (!done) {
        if (mounted) snack(context, 'Yedek bulunamadı');
      } else {
        final s = await GameState.resume(g.gdb);
        if (s != null && mounted) {
          nav.pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => HomeScreen(game: s, slot: widget.slot)), (r) => r.isFirst);
          return;
        }
      }
    } catch (e) {
      if (mounted) snack(context, 'Geri yüklenemedi: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppSettings.instance;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Ayarlar')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Görünüm', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Koyu')),
              ButtonSegment(value: 1, label: Text('Açık')),
              ButtonSegment(value: 2, label: Text('Sistem')),
            ],
            selected: {st.theme},
            onSelectionChanged: (v) => st.update(theme: v.first),
          ),
          const SizedBox(height: 12),
          const Text('Yazı boyutu'),
          const SizedBox(height: 6),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Küçük')),
              ButtonSegment(value: 1, label: Text('Normal')),
              ButtonSegment(value: 2, label: Text('Büyük')),
              ButtonSegment(value: 3, label: Text('Çok')),
            ],
            selected: {st.scaleIndex},
            onSelectionChanged: (v) => st.update(scaleIndex: v.first),
          ),
          const Divider(height: 32),
          Text('Ses ve titreşim', style: Theme.of(context).textTheme.titleMedium),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Yeni haber sesi'),
            subtitle: const Text('Gün geçerken yeni haber varsa kısa tık sesi (bu kayıt için)'),
            value: g.soundOn,
            onChanged: (v) async {
              await g.setSound(v);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Titreşim'),
            value: st.haptics,
            onChanged: (v) => st.update(haptics: v),
          ),
          const Divider(height: 32),
          Text('Kayıt yedeği (Slot ${widget.slot})', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(_backupAt == null ? 'Henüz yedek yok' : 'Son yedek: ${_fmt(_backupAt!)}',
              style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : _backup,
                icon: const Icon(Icons.save_alt),
                label: const Text('Yedekle'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy || _backupAt == null ? null : _restore,
                icon: const Icon(Icons.restore),
                label: const Text('Geri yükle'),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          const Text('Yedek, cihazda uygulamanın kendi klasöründe tutulur; uygulama silinirse yedek de silinir.',
              style: TextStyle(fontSize: 12, color: Colors.white38)),
          const Divider(height: 32),
          Text('Veri kaynakları', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
              '5 büyük lig kadroları: Transfermarkt Player Market Values, Kasım 2026 '
              '(huggingface.co/datasets/minmaxxxer, CC BY 4.0; güç ve özellikler bu değerlerden türetildi). '
              'Süper Lig kadroları: İngilizce Vikipedi (CC BY-SA 4.0).',
              style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}
