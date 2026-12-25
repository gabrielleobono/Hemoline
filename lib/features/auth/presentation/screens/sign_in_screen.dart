import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../account_gate.dart';
import '../providers/auth_providers.dart';
import '../../../../core/api/nkulsante_api.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/launcher_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/nkulsante_logo.dart';

/// Écran de connexion, ouvert uniquement quand une action demande un compte.
/// Un logo, deux titres, une phrase qui dit pourquoi, un seul bouton.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.reason = AccountReason.general});

  final AccountReason reason;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

/// Titre, sous-titre et explication selon l'action demandée.
(String, String, String) _copyFor(AccountReason reason) => switch (reason) {
  AccountReason.createAlert => (
    'Publier une alerte',
    'Connectez-vous pour continuer',
    'Chaque alerte est liée à un compte : c’est ce qui évite les fausses '
        'demandes.',
  ),
  AccountReason.donate => (
    'Merci de venir donner',
    'Connectez-vous pour confirmer',
    'L’hôpital saura que vous arrivez, et nous vérifions le délai entre deux '
        'dons.',
  ),
  AccountReason.report => (
    'Signaler une alerte',
    'Connectez-vous pour continuer',
    'Un signalement lié à un compte reste fiable pour notre équipe.',
  ),
  AccountReason.profile || AccountReason.general => (
    'Devenez donneur',
    'Rejoignez le réseau NkulSanté',
    'Recevez les alertes de votre groupe sanguin quand un hôpital proche a '
        'besoin de vous.',
  ),
};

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
    final url = NkulSanteApi.sitePage(path);
    if (url.isEmpty || !await LauncherService.openWebPage(url)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir la page.')),
      );
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop(false);
    } else {
      context.go(AppRoutes.home);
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
      // Nouveau compte : on complète d'abord le profil. Sinon on revient à
      // l'action qui avait demandé la connexion.
      var hasProfile = true;
      try {
        hasProfile =
            (await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .get())
                .exists;
      } catch (_) {
        // Hors ligne : le routeur refera la vérification plus tard.
      }
      if (!mounted) return;
      if (!hasProfile) {
        context.go(AppRoutes.completeProfile);
        return;
      }
      markProfileComplete();
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go(AppRoutes.home);
      }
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
          return 'Ce compte a été désactivé. Contactez le support NkulSanté.';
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (title, subtitle, body) = _copyFor(widget.reason);
    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        // Ouvert sans écran en dessous : « retour » ramène à l'accueil au
        // lieu de quitter l'app.
        if (!didPop) context.go(AppRoutes.home);
      },
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: _close,
                    style: IconButton.styleFrom(
                      backgroundColor: palette.surface,
                      side: BorderSide(color: palette.border),
                    ),
                    icon: Icon(Icons.close_rounded, color: palette.textPrimary),
                    tooltip: 'Fermer',
                  ),
                ),
                const Spacer(flex: 2),
                const NkulSanteLogo(size: 72),
                const SizedBox(height: 32),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 32,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                    color: palette.textPrimary.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: palette.textSecondary,
                  ),
                ),
                const Spacer(flex: 3),
                if (_errorMessage != null) ...[
                  Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _GoogleButton(
                  loading: _isSubmitting,
                  onPressed: _isSubmitting ? null : _signInWithGoogle,
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text.rich(
                    textAlign: TextAlign.center,
                    TextSpan(
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: palette.textSecondary,
                      ),
                      children: [
                        const TextSpan(
                          text: 'En continuant, vous acceptez les ',
                        ),
                        TextSpan(
                          text: 'Conditions',
                          recognizer: _termsTap,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        const TextSpan(text: ' et la '),
                        TextSpan(
                          text: 'Confidentialité',
                          recognizer: _privacyTap,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        const TextSpan(text: '.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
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
      height: 58,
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
