import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/firestore_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/models/chat_message.dart';
import '../../data/models/donor_response.dart';
import '../../data/repositories/donation_repository.dart';

final donationRepositoryProvider = Provider<DonationRepository>((ref) {
  return DonationRepository(ref.watch(firestoreProvider));
});

/// Une conversation : une alerte et un donneur engagé.
typedef Conversation = ({String alertId, String donorUid});

/// Mon engagement sur une alerte (`null` si je ne me suis pas engagé).
final myResponseProvider = StreamProvider.family<DonorResponse?, String>((
  ref,
  alertId,
) async* {
  final uid = await ref.watch(currentUserIdProvider.future);
  yield* ref.watch(donationRepositoryProvider).watchResponse(alertId, uid);
});

/// Donneurs engagés sur une alerte, pour son auteur : non lus d'abord.
final alertDonorsProvider = StreamProvider.family<List<DonorResponse>, String>((
  ref,
  alertId,
) async* {
  final uid = await ref.watch(currentUserIdProvider.future);
  yield* ref.watch(donationRepositoryProvider).watchResponses(alertId, uid);
});

/// Engagement du donneur d'une conversation (statut, accusés de lecture).
final conversationResponseProvider =
    StreamProvider.family<DonorResponse?, Conversation>((ref, c) {
      return ref
          .watch(donationRepositoryProvider)
          .watchResponse(c.alertId, c.donorUid);
    });

final chatMessagesProvider =
    StreamProvider.family<List<ChatMessage>, Conversation>((ref, c) {
      return ref
          .watch(donationRepositoryProvider)
          .watchMessages(c.alertId, c.donorUid);
    });
