import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/services/launcher_service.dart';
import '../../../../core/services/push_notifications_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../home/data/models/blood_alert.dart';
import '../../../home/presentation/providers/blood_alert_provider.dart';
import '../../data/models/chat_message.dart';
import '../../data/models/donor_response.dart';
import '../providers/donation_providers.dart';

/// Conversation privée entre l'auteur d'une alerte et un donneur en route.
class AlertChatScreen extends ConsumerStatefulWidget {
  const AlertChatScreen({
    super.key,
    required this.alertId,
    required this.donorUid,
  });

  final String alertId;
  final String donorUid;

  @override
  ConsumerState<AlertChatScreen> createState() => _AlertChatScreenState();
}

class _AlertChatScreenState extends ConsumerState<AlertChatScreen> {
  final _input = TextEditingController();
  late final _key = PushNotificationsService.conversationKey(
    widget.alertId,
    widget.donorUid,
  );

  /// Dernier message déjà marqué comme lu (évite de réécrire en boucle tant
  /// que l'heure du serveur n'est pas revenue).
  DateTime? _markedUpTo;

  Conversation get _conversation =>
      (alertId: widget.alertId, donorUid: widget.donorUid);

  @override
  void initState() {
    super.initState();
    PushNotificationsService.activeConversation = _key;
    _input.addListener(() => setState(() {}));
    // Ouvrir la conversation, ou y recevoir un message, la marque comme lue.
    ref.listenManual(
      conversationResponseProvider(_conversation),
      (_, next) => _markReadIfNeeded(next.value),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    if (PushNotificationsService.activeConversation == _key) {
      PushNotificationsService.activeConversation = null;
    }
    _input.dispose();
    super.dispose();
  }

  void _markReadIfNeeded(DonorResponse? response) {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null || response == null || !response.hasUnreadFor(me)) return;
    final at = response.lastMessageAt;
    if (at == null || at == _markedUpTo) return;
    _markedUpTo = at;
    ref
        .read(donationRepositoryProvider)
        .markRead(widget.alertId, widget.donorUid, me)
        .catchError((Object _) {});
  }

  void _send(String me, [String? preset]) {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty) return;
    ref
        .read(donationRepositoryProvider)
        .send(
          alertId: widget.alertId,
          donorUid: widget.donorUid,
          senderId: me,
          text: text,
        );
    if (preset == null) _input.clear();
  }

  Future<void> _markDonated() async {
    final palette = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        title: const Text('Don reçu ?'),
        content: const Text('Ce donneur sera compté parmi les dons reçus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.success),
            child: const Text('Don reçu'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref
          .read(donationRepositoryProvider)
          .setStatus(widget.alertId, widget.donorUid, DonorResponse.donated);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pas de connexion. Réessayez.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final me = ref.watch(currentUserIdProvider).asData?.value;
    final alert = ref.watch(bloodAlertByIdProvider(widget.alertId)).value;
    final response = ref.watch(conversationResponseProvider(_conversation));
    final messages = ref.watch(chatMessagesProvider(_conversation));

    final isDonor = me != null && me == widget.donorUid;
    final isCreator = me != null && alert != null && me == alert.createdBy;
    final donor = response.value;

    if (response.hasError || messages.hasError) {
      return _Unavailable(palette: palette);
    }
    if (me == null || alert == null || !response.hasValue) {
      return Scaffold(
        backgroundColor: palette.background,
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }
    if ((!isDonor && !isCreator) || donor == null) {
      return _Unavailable(palette: palette);
    }

    // Accusé de lecture : jusqu'où l'autre a lu.
    final otherReadAt = isDonor ? donor.creatorReadAt : donor.donorReadAt;
    final list = messages.value ?? const <ChatMessage>[];

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: 'Retour',
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        title: _Header(alert: alert, donor: donor, isDonor: isDonor),
        actions: [
          if (isDonor && alert.contactPhone.isNotEmpty)
            IconButton(
              tooltip: 'Appeler',
              icon: Icon(Icons.call_rounded, color: palette.textPrimary),
              onPressed: () => LauncherService.callPhone(alert.contactPhone),
            ),
          if (isCreator && donor.isComing)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: _markDonated,
                icon: const Icon(Icons.task_alt_rounded, size: 18),
                label: const Text('Don reçu'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.success,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: palette.border),
        ),
      ),
      body: Column(
        children: [
          if (!donor.isComing || alert.status != 'open')
            _StatusStrip(alert: alert, donor: donor, isDonor: isDonor),
          Expanded(
            child: list.isEmpty
                ? _EmptyChat(
                    isDonor: isDonor,
                    name: isDonor ? 'l’auteur de l’alerte' : donor.donorName,
                    onQuickReply: (text) => _send(me, text),
                  )
                : _MessageList(
                    messages: list,
                    me: me,
                    otherReadAt: otherReadAt,
                  ),
          ),
          _Composer(controller: _input, onSend: () => _send(me)),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.alert,
    required this.donor,
    required this.isDonor,
  });

  final BloodAlert alert;
  final DonorResponse donor;
  final bool isDonor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final title = isDonor ? alert.hospitalName : donor.label;
    final subtitle = isDonor
        ? 'Auteur de l’alerte ${alert.recipientBloodGroup}'
        : switch (donor.status) {
            DonorResponse.donated => 'Don reçu',
            DonorResponse.cancelled => 'Ne viendra pas',
            _ => 'En route',
          };
    final initial = (isDonor ? alert.recipientBloodGroup : donor.donorName)
        .trim();
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
          child: Text(
            isDonor
                ? initial
                : (initial.isEmpty ? '?' : initial[0].toUpperCase()),
            style: TextStyle(
              fontSize: isDonor ? 13 : 17,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bandeau d'état quand la conversation n'est plus « en route ».
class _StatusStrip extends StatelessWidget {
  const _StatusStrip({
    required this.alert,
    required this.donor,
    required this.isDonor,
  });

  final BloodAlert alert;
  final DonorResponse donor;
  final bool isDonor;

  @override
  Widget build(BuildContext context) {
    final (color, icon, text) = donor.isDonated
        ? (
            AppColors.success,
            Icons.favorite_rounded,
            isDonor ? 'Don reçu. Merci pour votre geste !' : 'Don reçu',
          )
        : donor.isCancelled
        ? (
            AppColors.warning,
            Icons.event_busy_rounded,
            isDonor
                ? 'Vous avez annulé votre venue'
                : 'Ce donneur ne viendra pas',
          )
        : (
            context.palette.textSecondary,
            Icons.lock_clock_rounded,
            'Alerte clôturée',
          );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      color: color.withValues(alpha: 0.1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({
    required this.isDonor,
    required this.name,
    required this.onQuickReply,
  });

  final bool isDonor;
  final String name;
  final ValueChanged<String> onQuickReply;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final suggestions = isDonor
        ? const [
            'J’arrive dans 15 minutes.',
            'Où dois-je me présenter ?',
            'Je suis à l’accueil.',
          ]
        : const [
            'Merci ! Présentez-vous à l’accueil des urgences.',
            'Quand pensez-vous arriver ?',
          ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 56, 32, 24),
      children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              size: 36,
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          name.isEmpty ? 'Écrivez au donneur' : 'Écrivez à $name',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isDonor
              ? 'Prévenez de votre heure d’arrivée ou posez une question.'
              : 'Indiquez-lui où se présenter en arrivant.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            height: 1.4,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final text in suggestions)
              ActionChip(
                label: Text(text),
                onPressed: () => onQuickReply(text),
                backgroundColor: palette.surface,
                side: BorderSide(color: palette.border),
                labelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.messages,
    required this.me,
    required this.otherReadAt,
  });

  final List<ChatMessage> messages;
  final String me;
  final DateTime? otherReadAt;

  static String _day(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Aujourd’hui';
    if (diff == 1) return 'Hier';
    return DateFormat('d MMMM', 'fr').format(d);
  }

  @override
  Widget build(BuildContext context) {
    // Liste inversée : le plus récent en bas, collé au champ de saisie.
    final reversed = messages.reversed.toList();
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      itemCount: reversed.length,
      itemBuilder: (context, i) {
        final message = reversed[i];
        final older = i + 1 < reversed.length ? reversed[i + 1] : null;
        final newer = i > 0 ? reversed[i - 1] : null;
        final newDay =
            older == null || _day(older.sentAt) != _day(message.sentAt);
        final mine = message.senderId == me;
        final groupedWithNewer =
            newer != null &&
            newer.senderId == message.senderId &&
            _day(newer.sentAt) == _day(message.sentAt);
        final read =
            otherReadAt != null && !otherReadAt!.isBefore(message.sentAt);
        return Column(
          children: [
            if (newDay) _DaySeparator(label: _day(message.sentAt)),
            _Bubble(
              message: message,
              mine: mine,
              read: read,
              tail: !groupedWithNewer,
            ),
          ],
        );
      },
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.read,
    required this.tail,
  });

  final ChatMessage message;
  final bool mine;
  final bool read;

  /// Dernier message d'une suite du même expéditeur : coin pointu et marge.
  final bool tail;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = mine ? Colors.white : palette.textPrimary;
    final meta = mine
        ? Colors.white.withValues(alpha: 0.75)
        : palette.textSecondary;
    const r = Radius.circular(20);
    const small = Radius.circular(6);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: EdgeInsets.only(bottom: tail ? 10 : 3),
        padding: const EdgeInsets.fromLTRB(14, 9, 12, 7),
        decoration: BoxDecoration(
          color: mine ? AppColors.primary : palette.surface,
          border: mine ? null : Border.all(color: palette.border),
          borderRadius: BorderRadius.only(
            topLeft: r,
            topRight: r,
            bottomLeft: !mine && tail ? small : r,
            bottomRight: mine && tail ? small : r,
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Text(
              message.text,
              style: TextStyle(fontSize: 15.5, height: 1.35, color: fg),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    DateFormat.Hm('fr').format(message.sentAt),
                    style: TextStyle(fontSize: 11, color: meta),
                  ),
                  if (mine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.pending
                          ? Icons.schedule_rounded
                          : read
                          ? Icons.done_all_rounded
                          : Icons.done_rounded,
                      size: 15,
                      color: read && !message.pending ? Colors.white : meta,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final canSend = controller.text.trim().isNotEmpty;
    return Container(
      color: palette.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: ChatMessage.maxLength,
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.multiline,
                  style: TextStyle(fontSize: 16, color: palette.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Message',
                    hintStyle: TextStyle(color: palette.textSecondary),
                    counterText: '',
                    filled: true,
                    fillColor: palette.background,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedScale(
                scale: canSend ? 1 : 0.9,
                duration: const Duration(milliseconds: 150),
                child: IconButton.filled(
                  tooltip: 'Envoyer',
                  onPressed: canSend ? onSend : null,
                  icon: const Icon(Icons.send_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: palette.border,
                    disabledForegroundColor: palette.textSecondary,
                    fixedSize: const Size(48, 48),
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

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Retour',
          icon: Icon(Icons.arrow_back_rounded, color: palette.textPrimary),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Conversation indisponible.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: palette.textSecondary),
          ),
        ),
      ),
    );
  }
}
