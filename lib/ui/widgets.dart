import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/match.dart';

/// Takim adindan sabit bir renk uretir (logo olmadan ayirt edilebilirlik icin).
Color teamColor(String name) {
  var h = 0;
  for (final c in name.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return HSLColor.fromAHSL(1, (h % 360).toDouble(), 0.55, 0.40).toColor();
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final w = parts.first;
    return (w.length >= 2 ? w.substring(0, 2) : w).toUpperCase();
  }
  return (parts[0][0] + parts[1][0]).toUpperCase();
}

class TeamBadge extends StatelessWidget {
  final String name;
  final double size;
  const TeamBadge({super.key, required this.name, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: teamColor(name),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white24, width: 1.5),
      ),
      child: Text(
        initials(name),
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: size * 0.38),
      ),
    );
  }
}

/// Son maclarin W/D/L noktalari.
class FormDots extends StatelessWidget {
  final List<String> form;
  const FormDots({super.key, required this.form});

  @override
  Widget build(BuildContext context) {
    Color c(String r) => r == 'W' ? Colors.green : r == 'D' ? Colors.amber : Colors.redAccent;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final r in form)
        Container(
          margin: const EdgeInsets.only(left: 2),
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: c(r), shape: BoxShape.circle),
        ),
    ]);
  }
}

/// Iki taraf icin karsilastirma cubugu.
/// Iki taraf icin karsilastirma cubugu.
class StatBar extends StatelessWidget {
  final String label;
  final num home, away;
  final String suffix;
  const StatBar({super.key, required this.label, required this.home, required this.away, this.suffix = ''});

  @override
  Widget build(BuildContext context) {
    final total = (home + away) == 0 ? 1 : (home + away);
    final hf = (home / total * 100).round().clamp(1, 99).toInt();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(children: [
        Row(children: [
          SizedBox(width: 36, child: Text('$home$suffix', style: const TextStyle(fontWeight: FontWeight.bold))),
          Expanded(child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
          SizedBox(
              width: 36,
              child: Text('$away$suffix', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Row(children: [
            Expanded(flex: hf, child: Container(height: 5, color: scheme.primary)),
            const SizedBox(width: 2),
            Expanded(flex: 100 - hf, child: Container(height: 5, color: scheme.tertiary)),
          ]),
        ),
      ]),
    );
  }
}

/// Futbol sahasi ve oyuncu dizilisi (Surukle-birak destekli)
class TacticalPitchView extends StatelessWidget {
  final Formation formation;
  final List<Player> xiPlayers;
  final int captainId;
  final void Function(int draggedPlayerId, int targetPlayerId) onSwap;
  final void Function(Player p)? onTapPlayer;

  const TacticalPitchView({
    super.key,
    required this.formation,
    required this.xiPlayers,
    required this.captainId,
    required this.onSwap,
    this.onTapPlayer,
  });

  @override
  Widget build(BuildContext context) {
    // Mevkilere gore ayristiralim
    final gks = xiPlayers.where((p) => p.grp == 'GK').toList();
    final defs = xiPlayers.where((p) => p.grp == 'DEF').toList();
    final mids = xiPlayers.where((p) => p.grp == 'MID').toList();
    final fwds = xiPlayers.where((p) => p.grp == 'FWD').toList();

    return AspectRatio(
      aspectRatio: 1.25,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1E5622),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white70, width: 2),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4)),
          ],
        ),
        child: Stack(
          children: [
            // Saha cizgileri
            Positioned.fill(
              child: CustomPaint(
                painter: PitchPainter(),
              ),
            ),
            // Oyuncu satirlari
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildPlayerRow(fwds),
                  _buildPlayerRow(mids),
                  _buildPlayerRow(defs),
                  _buildPlayerRow(gks),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerRow(List<Player> players) {
    if (players.isEmpty) return const SizedBox(height: 52);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: players.map((p) => _buildPlayerNode(p)).toList(),
    );
  }

  Widget _buildPlayerNode(Player p) {
    final isCap = p.id == captainId;
    return DragTarget<int>(
      onAcceptWithDetails: (details) {
        if (details.data != p.id) {
          onSwap(details.data, p.id);
        }
      },
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        final avatar = GestureDetector(
          onTap: onTapPlayer != null ? () => onTapPlayer!(p) : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isHovered ? Colors.amber : (isCap ? Colors.amberAccent : Colors.white),
                    width: isHovered ? 2.5 : 1.5,
                  ),
                  boxShadow: [
                    if (isHovered)
                      BoxShadow(color: Colors.amber.withValues(alpha: 0.6), blurRadius: 10, spreadRadius: 2)
                    else
                      BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 4),
                  ],
                ),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: _posColor(p.grp),
                  child: Text(
                    p.grp,
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${_shortName(p.name)} (${p.ca})${isCap ? ' ©' : ''}',
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );

        return Draggable<int>(
          data: p.id,
          feedback: Material(
            color: Colors.transparent,
            child: Opacity(
              opacity: 0.85,
              child: Transform.scale(scale: 1.15, child: avatar),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.35, child: avatar),
          child: avatar,
        );
      },
    );
  }

  Color _posColor(String grp) {
    switch (grp) {
      case 'GK':
        return Colors.orange.shade700;
      case 'DEF':
        return Colors.blue.shade700;
      case 'MID':
        return Colors.green.shade800;
      case 'FWD':
        return Colors.red.shade700;
      default:
        return Colors.blueGrey;
    }
  }

  String _shortName(String full) {
    final parts = full.trim().split(' ');
    if (parts.length <= 1) return full;
    return '${parts.first[0]}. ${parts.last}';
  }
}

/// Saha cizgilerini cizen CustomPainter
class PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Orta cizgi
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), paint);

    // Orta daire
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), size.width * 0.16, paint);
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), 2, paint..style = PaintingStyle.fill);
    paint.style = PaintingStyle.stroke;

    // Ceza sahalari (Ust ve Alt)
    final boxW = size.width * 0.46;
    final boxH = size.height * 0.18;
    final smallW = size.width * 0.24;
    final smallH = size.height * 0.08;

    // Alt ceza sahasi
    canvas.drawRect(
      Rect.fromCenter(center: Offset(size.width / 2, size.height - boxH / 2), width: boxW, height: boxH),
      paint,
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(size.width / 2, size.height - smallH / 2), width: smallW, height: smallH),
      paint,
    );

    // Ust ceza sahasi
    canvas.drawRect(
      Rect.fromCenter(center: Offset(size.width / 2, boxH / 2), width: boxW, height: boxH),
      paint,
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(size.width / 2, smallH / 2), width: smallW, height: smallH),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

