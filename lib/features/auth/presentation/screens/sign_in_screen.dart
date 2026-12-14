import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../providers/auth_providers.dart';
import '../../../../core/api/vitallink_api.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/launcher_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';

/// Écran de connexion : compte Google (gratuit, contrairement aux codes SMS
/// facturés par Firebase), ou mode invité sans compte.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _isSubmitting = false;
  String? _errorMessage;

  late final TapGestureRecognizer _termsTap = TapGestureRecognizer()
    ..onTap = () => _openSitePage('conditions');
  late final TapGestureRecognizer _privacyTap = TapGestureRecognizer()
    ..onTap = () => _openSitePage('confidentialite');

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  Future<void> _openSitePage(String path) async {
    final url = VitalLinkApi.sitePage(path);
    if (url.isEmpty || !await LauncherService.openWebPage(url)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir la page.')),
      );
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final user = await ref.read(authControllerProvider).signInWithGoogle();
      if (!mounted) return;
      if (user == null) {
        // Sélecteur de compte fermé : pas une erreur.
        setState(() => _isSubmitting = false);
        return;
      }
      // Le routeur envoie vers « Compléter mon profil » si c'est un nouveau
      // compte, sinon vers l'accueil.
      context.go(AppRoutes.home);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = _messageFor(error);
      });
    }
  }

  String _messageFor(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'network-request-failed':
          return 'Pas de connexion internet. Réessayez quand le réseau revient.';
        case 'user-disabled':
          return 'Ce compte a été désactivé. Contactez le support VitalLink.';
        case 'account-exists-with-different-credential':
          return 'Cette adresse est déjà liée à un autre mode de connexion.';
      }
    }
    if (error is GoogleSignInException) {
      switch (error.code) {
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          return 'La connexion Google n’est pas encore configurée sur cette '
              'version de l’app.';
        case GoogleSignInExceptionCode.interrupted:
          return 'La connexion a été interrompue. Réessayez.';
        default:
          break;
      }
    }
    return 'La connexion Google a échoué. Réessayez.';
  }

  void _continueAsGuest() {
    enterGuestMode();
    context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Row(
              children: [
                InkWell(
                  onTap: context.canPop() ? () => context.pop() : null,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.arrow_back, color: palette.textPrimary),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.water_drop,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VitalLink',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                      Text(
                        'Connexion',
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Bloc informatif (un seul type de compte dans l'app).
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.softBlue,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          'Don de sang',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "Réseau d'urgence",
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 32,
                    child: VerticalDivider(color: palette.border, width: 1),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          'Pharmacies',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.tealPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Gardes en direct',
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Créez votre compte donneur',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Un compte permet de recevoir les alertes de votre groupe '
              'sanguin et de répondre quand un hôpital proche a besoin de vous.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            _GoogleButton(
              loading: _isSubmitting,
              onPressed: _isSubmitting ? null : _signInWithGoogle,
            ),
            const SizedBox(height: 8),
            Text(
              'Aucun mot de passe à retenir. VitalLink reçoit seulement votre '
              'nom et votre adresse e-mail, jamais vos contacts ni vos messages.',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: const TextStyle(color: AppColors.primary, fontSize: 13),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: Divider(color: palette.border)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'ou',
                    style: TextStyle(color: palette.textSecondary),
                  ),
                ),
                Expanded(child: Divider(color: palette.border)),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _continueAsGuest,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.softBlue,
                  foregroundColor: AppColors.info,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Continuer sans compte (Mode Invité)',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Accès immédiat aux pharmacies de garde et alertes critiques.',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: TextStyle(fontSize: 11, color: palette.textSecondary),
                children: [
                  const TextSpan(text: 'En continuant, vous acceptez nos '),
                  TextSpan(
                    text: "Conditions d'utilisation",
                    recognizer: _termsTap,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const TextSpan(text: ' et notre '),
                  TextSpan(
                    text: 'Politique de confidentialité',
                    recognizer: _privacyTap,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const TextSpan(text: '.'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton « Continuer avec Google » conforme à la charte Google : fond
/// blanc (ou sombre en thème sombre), bordure fine, logo « G » en couleurs.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onPressed, required this.loading});

  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? const Color(0xFF131314) : Colors.white;
    final foreground = dark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F);
    final border = dark ? const Color(0xFF8E918F) : const Color(0xFF747775);

    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background,
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: foreground,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox.square(
                    dimension: 20,
                    child: CustomPaint(painter: _GoogleLogoPainter()),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Continuer avec Google',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Logo « G » de Google dessiné en vectoriel (évite d'embarquer une image).
class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = s * 0.2;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: (s - stroke) / 2);
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    double deg(double d) => d * math.pi / 180;
    // Angles en degrés, 0° = 3 h, sens horaire.
    canvas.drawArc(rect, deg(-40), deg(-95), false, arc(_red));
    canvas.drawArc(rect, deg(-135), deg(-90), false, arc(_yellow));
    canvas.drawArc(rect, deg(135), deg(-90), false, arc(_green));
    canvas.drawArc(rect, deg(45), deg(-45), false, arc(_blue));

    // Barre horizontale du G.
    final bar = Paint()..color = _blue;
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx,
        center.dy - stroke / 2,
        center.dx + s / 2,
        center.dy + stroke / 2,
      ),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
