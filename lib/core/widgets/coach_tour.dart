import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_palette.dart';

/// Une étape du tutoriel : l'élément à mettre en lumière et le texte de la
/// bulle qui l'accompagne.
class CoachStep {
  const CoachStep({
    required this.target,
    required this.title,
    required this.body,
  });

  /// Clé posée sur l'élément à montrer. S'il n'est pas à l'écran, l'étape
  /// est sautée.
  final GlobalKey target;
  final String title;
  final String body;
}

/// Tutoriel guidé façon jeu mobile : l'écran s'assombrit, l'élément concerné
/// reste éclairé et pulse, une bulle explique à quoi il sert. Toucher l'écran
/// passe à l'étape suivante ; « Passer » ferme tout.
///
/// À placer au-dessus de l'écran, dans un `Stack` qui le recouvre en entier.
class CoachTour extends StatefulWidget {
  const CoachTour({super.key, required this.steps, required this.onFinished});

  final List<CoachStep> steps;

  /// Appelé une seule fois, à la dernière étape ou sur « Passer ».
  final VoidCallback onFinished;

  @override
  State<CoachTour> createState() => _CoachTourState();
}

class _CoachTourState extends State<CoachTour>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();
  int _index = -1;
  Rect? _rect;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(0));
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    widget.onFinished();
  }

  /// Affiche l'étape [index], ou la première suivante dont l'élément est
  /// réellement à l'écran.
  Future<void> _goTo(int index) async {
    for (var i = index; i < widget.steps.length; i++) {
      final target = widget.steps[i].target.currentContext;
      if (target == null) continue;
      await Scrollable.ensureVisible(
        target,
        alignment: 0.3,
        duration: const Duration(milliseconds: 250),
      );
      if (!mounted) return;
      final rect = _measure(widget.steps[i].target);
      if (rect == null) continue;
      setState(() {
        _index = i;
        _rect = rect;
      });
      return;
    }
    if (mounted) _finish();
  }

  Rect? _measure(GlobalKey key) {
    final target = key.currentContext?.findRenderObject();
    final host = context.findRenderObject();
    if (target is! RenderBox || host is! RenderBox || !target.hasSize) {
      return null;
    }
    return target.localToGlobal(Offset.zero, ancestor: host) & target.size;
  }

  @override
  Widget build(BuildContext context) {
    final rect = _rect;
    if (_index < 0 || rect == null) return const SizedBox.shrink();
    final step = widget.steps[_index];
    final isLast = _index == widget.steps.length - 1;
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    // Bulle sous l'élément s'il est dans la moitié haute, au-dessus sinon.
    final below = rect.center.dy < size.height / 2;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Semantics(
        container: true,
        liveRegion: true,
        label: '${step.title}. ${step.body}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _goTo(_index + 1),
          child: Stack(
            children: [
              Positioned.fill(
                child: TweenAnimationBuilder<Rect?>(
                  tween: RectTween(end: rect),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  builder: (context, hole, _) => AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) => CustomPaint(
                      painter: _SpotlightPainter(
                        hole: (hole ?? rect).inflate(8),
                        pulse: _pulse.value,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: padding.top + 8,
                right: 12,
                child: TextButton(
                  onPressed: _finish,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: const Text('Passer'),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                top: below ? rect.bottom + 22 : null,
                bottom: below ? null : size.height - rect.top + 22,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _Bubble(
                        key: ValueKey(_index),
                        step: step,
                        position: '${_index + 1} / ${widget.steps.length}',
                        action: isLast ? "C'est parti" : 'Suivant',
                        onNext: () => _goTo(_index + 1),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.step,
    required this.position,
    required this.action,
    required this.onNext,
  });

  final CoachStep step;
  final String position;
  final String action;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surface,
      elevation: 12,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              step.title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                step.body,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  color: palette.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  position,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onNext,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(action),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Voile sombre percé d'un rectangle arrondi autour de l'élément, avec un
/// anneau qui s'élargit et s'efface en boucle pour attirer l'œil.
class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({required this.hole, required this.pulse});

  final Rect hole;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(18);
    final cutout = RRect.fromRectAndRadius(hole, radius);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRRect(cutout),
      ),
      Paint()..color = const Color(0xCC0B1220),
    );
    canvas.drawRRect(
      cutout,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(hole.inflate(14 * pulse), radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: 0.7 * (1 - pulse)),
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) =>
      old.hole != hole || old.pulse != pulse;
}
