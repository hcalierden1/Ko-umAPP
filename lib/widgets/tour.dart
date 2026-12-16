import 'package:flutter/material.dart';

/// One info box of the first-run guide. [tab] is the bottom-bar tab it
/// explains (highlighted), or null for a centred box.
class TourStep {
  final int? tab;
  final IconData icon;
  final String title, text;
  const TourStep(this.tab, this.icon, this.title, this.text);
}

const tourSteps = [
  TourStep(
    null,
    Icons.waving_hand_outlined,
    "Koçum'a hoş geldin",
    'Uygulamanın bölümlerini birkaç kutuda kısaca tanıtalım. '
        'Hepsini geçmek istersen Atla\'ya bas.',
  ),
  TourStep(
    0,
    Icons.today_outlined,
    'Bugün',
    'Günün özeti: hedefe ne kadar yaklaştığın, bugün kalan kalorin ve '
        'tahmini hedef tarihin. Profilini ve hedefini (kilo vermek / '
        'almak) sağ üstteki profil düğmesinden değiştirebilirsin.',
  ),
  TourStep(
    1,
    Icons.monitor_weight_outlined,
    'Kilo',
    'Tartılarını, vücut ölçülerini (kol, uyluk, baldır sağ ve sol ayrı) '
        've ilerleme fotoğraflarını buraya kaydet. Grafikte hepsinin '
        'zamanla nasıl değiştiğini görürsün.',
  ),
  TourStep(
    2,
    Icons.fitness_center,
    'Spor',
    'Program: haftalık spor programın. Pazartesiden pazara her günün '
        'altına o gün yaptığın hareketleri bir kere ekle; değiştirmek '
        'istediğinde düzenlersin. Seanslar: kardiyo ve yakılan kalori. '
        'Hareketler: her hareketin ağırlık geçmişi ve rekorların.',
  ),
  TourStep(
    3,
    Icons.restaurant_outlined,
    'Beslenme',
    'Yediklerini arayıp öğün öğün ekle. Günlük kalori hedefinden ne '
        'kadar kaldığını anında görürsün.',
  ),
  TourStep(
    4,
    Icons.auto_graph,
    'Tahmin',
    'Bu gidişle hedefine ne zaman ulaşacağını gösterir. "Daha az yesem '
        'ya da daha çok spor yapsam ne olur?" sorusunu burada dene.',
  ),
];

/// Dimmed overlay with one info box at a time. The highlighted tab sits
/// in the bottom bar, which has [tabCount] equal slots.
class TourOverlay extends StatelessWidget {
  final int step;
  final int tabCount;
  final double barHeight;
  final VoidCallback onNext, onBack, onSkip;
  const TourOverlay({
    super.key,
    required this.step,
    required this.tabCount,
    required this.barHeight,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final s = tourSteps[step];
    final scheme = Theme.of(context).colorScheme;
    final last = step == tourSteps.length - 1;
    return LayoutBuilder(
      builder: (context, c) {
        final slot = c.maxWidth / tabCount;
        final hole = s.tab == null
            ? null
            : Rect.fromLTWH(
                slot * s.tab! + 4,
                c.maxHeight - barHeight + 4,
                slot - 8,
                barHeight - 8 - MediaQuery.paddingOf(context).bottom,
              );

        final card = Material(
          color: scheme.surface,
          elevation: 6,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(s.icon, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${step + 1}/${tourSteps.length}',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ),
                const SizedBox(height: 10),
                Text(s.text, style: const TextStyle(height: 1.4)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (!last)
                      TextButton(onPressed: onSkip, child: const Text('Atla')),
                    const Spacer(),
                    if (step > 0)
                      TextButton(onPressed: onBack, child: const Text('Geri')),
                    const SizedBox(width: 4),
                    FilledButton(
                      onPressed: onNext,
                      child: Text(last ? 'Başla' : 'İleri'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        return Stack(
          children: [
            // Blocks taps on the app while the guide is open.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: CustomPaint(painter: _DimPainter(hole)),
              ),
            ),
            if (hole == null)
              Center(
                child: Padding(padding: const EdgeInsets.all(24), child: card),
              )
            else ...[
              // Little arrow pointing at the tab.
              Positioned(
                left: hole.center.dx - 10,
                top: hole.top - 14,
                child: Icon(
                  Icons.arrow_drop_down,
                  size: 20,
                  color: scheme.surface,
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: c.maxHeight - hole.top + 6,
                child: card,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _DimPainter extends CustomPainter {
  final Rect? hole;
  _DimPainter(this.hole);

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Path()..addRect(Offset.zero & size);
    final path = hole == null
        ? dim
        : Path.combine(
            PathOperation.difference,
            dim,
            Path()..addRRect(
              RRect.fromRectAndRadius(hole!, const Radius.circular(16)),
            ),
          );
    canvas.drawPath(path, Paint()..color = Colors.black54);
    if (hole != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(hole!, const Radius.circular(16)),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole;
}
