import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/blood_compatibility.dart';
import '../../../../core/widgets/hemo_ui.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../widgets/eligibility_quiz.dart';

/// Guide du donneur : compatibilité (on choisit un groupe, on voit à qui il
/// donne et de qui il reçoit) et quiz d'éligibilité. Fonctionne hors-ligne.
class DonorGuideScreen extends ConsumerStatefulWidget {
  const DonorGuideScreen({super.key});

  @override
  ConsumerState<DonorGuideScreen> createState() => _DonorGuideScreenState();
}

class _DonorGuideScreenState extends ConsumerState<DonorGuideScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final myGroup = BloodCompatibility.fromLabel(
      ref.watch(donorProfileProvider).value?.bloodGroup ?? '',
    );

    return HemoPage(
      title: 'Guide du donneur',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: _Segmented(
              labels: const ['Compatibilité', 'Puis-je donner ?'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            // Les deux onglets restent montés : le quiz garde sa conversation.
            child: IndexedStack(
              index: _tab,
              children: [
                _CompatibilityTab(myGroup: myGroup),
                const EligibilityQuiz(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: i == index ? Colors.white : palette.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CompatibilityTab extends StatefulWidget {
  const _CompatibilityTab({required this.myGroup});

  final BloodGroup? myGroup;

  @override
  State<_CompatibilityTab> createState() => _CompatibilityTabState();
}

class _CompatibilityTabState extends State<_CompatibilityTab> {
  BloodGroup? _picked;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final group = _picked ?? widget.myGroup ?? BloodGroup.oPositive;
    final givesTo = [
      for (final receiver in BloodGroup.values)
        if (BloodCompatibility.canDonateTo(donor: group, receiver: receiver))
          receiver,
    ];
    final receivesFrom = [
      for (final donor in BloodGroup.values)
        if (BloodCompatibility.canDonateTo(donor: donor, receiver: group))
          donor,
    ];
    final note = switch (group) {
      BloodGroup.oNegative => 'Donneur universel',
      BloodGroup.abPositive => 'Receveur universel',
      _ => null,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      children: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.15,
          children: [
            for (final g in BloodGroup.values)
              _GroupTile(
                label: g.label,
                selected: g == group,
                mine: g == widget.myGroup,
                onTap: () => setState(() => _picked = g),
              ),
          ],
        ),
        if (widget.myGroup != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Votre groupe',
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        if (note != null) ...[
          Text(
            note,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
        ],
        _Relation(
          icon: Icons.volunteer_activism_rounded,
          title: '${group.label} donne à',
          groups: givesTo,
        ),
        const SizedBox(height: 12),
        _Relation(
          icon: Icons.water_drop_rounded,
          title: '${group.label} reçoit de',
          groups: receivesFrom,
        ),
      ],
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.label,
    required this.selected,
    required this.mine,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool mine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primary : palette.border,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : palette.textPrimary,
                ),
              ),
            ),
            if (mine)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Relation extends StatelessWidget {
  const _Relation({
    required this.icon,
    required this.title,
    required this.groups,
  });

  final IconData icon;
  final String title;
  final List<BloodGroup> groups;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.primary),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in groups)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    g.label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
