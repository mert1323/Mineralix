import 'package:flutter/material.dart';
import '../models/mineral.dart';
import 'mineral_image.dart';

class MineralCard extends StatelessWidget {
  final Mineral mineral;
  final VoidCallback? onTap;
  final Widget? trailing;

  const MineralCard({
    super.key,
    required this.mineral,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDistinctInternationalName = mineral.nameTr != null &&
        mineral.nameTr!.trim().isNotEmpty &&
        mineral.nameTr!.trim().toLowerCase() !=
            mineral.name.trim().toLowerCase();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              MineralImage(
                mineral: mineral,
                width: 52,
                height: 52,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            hasDistinctInternationalName
                                ? '${mineral.displayName} (${mineral.name})'
                                : mineral.displayName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _VerificationDot(status: mineral.verificationStatus),
                      ],
                    ),
                    if (mineral.chemicalFormula != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        mineral.chemicalFormula!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.secondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      [
                        mineral.materialType.labelTr,
                        if (mineral.hardnessLabel != null)
                          'Mohs ${mineral.hardnessLabel}',
                        if (mineral.luster != null) mineral.luster!,
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
              if (onTap != null && trailing == null)
                Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerificationDot extends StatelessWidget {
  final VerificationStatus status;

  const _VerificationDot({required this.status});

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icon) = switch (status) {
      VerificationStatus.verified => (Colors.green.shade700, Icons.verified),
      VerificationStatus.partiallyVerified => (
          Colors.orange.shade700,
          Icons.info_outline
        ),
      VerificationStatus.unverified => (
          Colors.grey.shade600,
          Icons.help_outline
        ),
    };

    return Tooltip(
      message: status.labelTr,
      child: Icon(icon, size: 16, color: color),
    );
  }
}
