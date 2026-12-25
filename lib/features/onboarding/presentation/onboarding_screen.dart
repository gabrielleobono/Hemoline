import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/services/app_prefs.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/widgets/nkulsante_logo.dart';

/// Présentation affichée au tout premier lancement : ce que fait l'app, en
/// trois écrans d'une phrase chacun. Aucun compte n'est demandé à la fin :
/// on entre directement dans l'app.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Slide {
  const _Slide({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.chips,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final List<(IconData, String)> chips;
}

const _slides = [
  _Slide(
    color: AppColors.primary,
    icon: Icons.water_drop_rounded,
    title: 'Donnez votre sang.\nSauvez une vie.',
    subtitle: 'Soyez prévenu quand un hôpital proche cherche votre groupe.',
    chips: [(Icons.bloodtype_rounded, 'O+'), (Icons.near_me_rounded, '1,2 km')],
  ),
  _Slide(
    color: AppColors.tealPrimary,
    icon: Icons.local_pharmacy_rounded,
    title: 'Pharmacies\nde garde en direct.',
    subtitle: 'Trouvez celle qui est ouverte, maintenant.',
    chips: [(Icons.circle, 'Ouverte'), (Icons.schedule_rounded, '24 h/24')],
  ),
  _Slide(
    color: Color(0xFF4F46E5),
    icon: Icons.document_scanner_rounded,
    title: 'Scannez\nvotre ordonnance.',
    subtitle: 'NkulSanté trouve vos médicaments près de vous.',
    chips: [
      (Icons.check_circle_rounded, 'Paracétamol'),
      (Icons.storefront_rounded, '3 pharmacies'),
    ],
  ),
];

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final _pageController = PageController();
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();
  int _index = 0;

  bool get _isLast => _index == _slides.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    _loop.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await AppPrefs.setOnboardingDone();
    if (mounted) context.go(AppRoutes.home);
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final slide = _slides[_index];
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 12, 0),
              child: Row(
                children: [
                  const NkulSanteLogo(size: 30),
                  const SizedBox(width: 10),
                  Text(
                    'NkulSanté',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: palette.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  AnimatedOpacity(
                    opacity: _isLast ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: TextButton(
                      onPressed: _isLast ? null : _finish,
                      style: TextButton.styleFrom(
                        foregroundColor: palette.textSecondary,
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Passer'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => _SlideView(
                  slide: _slides[i],
                  loop: _loop,
                  page: _pageController,
                  index: i,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 8, 24, 28),
              child: Row(
                children: [
                  for (var i = 0; i < _slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                      margin: const EdgeInsets.only(right: 6),
                      width: i == _index ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index ? slide.color : palette.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  const Spacer(),
                  _NextButton(
                    color: slide.color,
                    expanded: _isLast,
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({
    required this.slide,
    required this.loop,
    required this.page,
    required this.index,
  });

  final _Slide slide;
  final Animation<double> loop;
  final PageController page;
  final int index;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AnimatedBuilder(
      animation: page,
      builder: (context, child) {
        // Décalage de -1 à 1 par rapport à l'écran visible : sert à l'effet
        // de profondeur (l'illustration glisse moins vite que le texte).
        final offset = page.hasClients && page.position.haveDimensions
            ? (page.page ?? 0) - index
            : 0.0;
        final width = MediaQuery.sizeOf(context).width;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Transform.translate(
                offset: Offset(offset * width * 0.45, 0),
                child: Opacity(
                  opacity: (1 - offset.abs()).clamp(0.0, 1.0),
                  child: Center(
                    child: _Illustration(slide: slide, loop: loop),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slide.title,
                    style: TextStyle(
                      fontSize: 30,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    slide.subtitle,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.45,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Illustration vectorielle animée : ondes qui se propagent autour d'un
/// grand disque coloré, et deux pastilles qui flottent doucement.
class _Illustration extends StatelessWidget {
  const _Illustration({required this.slide, required this.loop});

  final _Slide slide;
  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const box = 300.0;
    return SizedBox.square(
      dimension: box,
      child: AnimatedBuilder(
        animation: loop,
        builder: (context, _) {
          final t = loop.value;
          final float = math.sin(t * 2 * math.pi);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 236,
                height: 236,
                decoration: BoxDecoration(
                  color: slide.color.withValues(alpha: 0.07),
                  shape: BoxShape.circle,
                ),
              ),
              for (var k = 0; k < 3; k++) _ring((t + k / 3) % 1),
              Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(slide.color, Colors.white, 0.18)!,
                      slide.color,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: slide.color.withValues(alpha: 0.38),
                      blurRadius: 32,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Icon(slide.icon, color: Colors.white, size: 60),
              ),
              Positioned(
                left: 0,
                top: 44 + float * 6,
                child: _FloatingChip(
                  icon: slide.chips[0].$1,
                  label: slide.chips[0].$2,
                  color: slide.color,
                  surface: palette.surface,
                  text: palette.textPrimary,
                ),
              ),
              Positioned(
                right: 0,
                bottom: 40 - float * 6,
                child: _FloatingChip(
                  icon: slide.chips[1].$1,
                  label: slide.chips[1].$2,
                  color: slide.color,
                  surface: palette.surface,
                  text: palette.textPrimary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _ring(double progress) {
    final size = 132 + 150 * progress;
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: slide.color.withValues(alpha: 0.28 * (1 - progress)),
            width: 1.5,
          ),
        ),
      ),
    );
  }
}

class _FloatingChip extends StatelessWidget {
  const _FloatingChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.surface,
    required this.text,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color surface;
  final Color text;

  @override
  Widget build(BuildContext context) {
    final isDot = icon == Icons.circle;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: isDot ? 10 : 18,
            color: isDot ? AppColors.success : color,
          ),
          SizedBox(width: isDot ? 8 : 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bouton rond « suivant » qui s'élargit en « Commencer » au dernier écran.
class _NextButton extends StatelessWidget {
  const _NextButton({
    required this.color,
    required this.expanded,
    required this.onPressed,
  });

  final Color color;
  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      width: expanded ? 172 : 62,
      height: 62,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(31),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(31),
          onTap: onPressed,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: expanded
                  ? const Text(
                      'Commencer',
                      key: ValueKey('start'),
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : const Icon(
                      Icons.arrow_forward_rounded,
                      key: ValueKey('next'),
                      color: Colors.white,
                      size: 26,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
