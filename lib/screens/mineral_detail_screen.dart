import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/mineral.dart';
import '../widgets/mineral_image.dart';

class MineralDetailScreen extends StatelessWidget {
  final Mineral mineral;

  const MineralDetailScreen({super.key, required this.mineral});

  Future<void> _openSourceUrl(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kaynak bağlantısı açılamadı.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasIntlName = mineral.nameTr != null &&
        mineral.nameTr!.trim().isNotEmpty &&
        mineral.nameTr!.trim().toLowerCase() !=
            mineral.name.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(title: Text(mineral.displayName)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MineralImage(
              mineral: mineral,
              width: double.infinity,
              height: 220,
              borderRadius: BorderRadius.circular(16),
            ),
            if (!mineral.hasVerifiedImage) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.image_not_supported_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Telif ve lisans doğrulaması tamamlanmış fotoğraf henüz eklenmedi.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _BadgeChip(
                  label: mineral.materialType.labelTr,
                  color: mineral.isRock
                      ? theme.colorScheme.secondary
                      : theme.colorScheme.primary,
                ),
                _VerificationBadge(status: mineral.verificationStatus),
                if (mineral.category != null)
                  _BadgeChip(
                    label: mineral.category!,
                    color: theme.colorScheme.tertiary,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              mineral.displayName,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            if (hasIntlName) ...[
              const SizedBox(height: 2),
              Text(
                'Uluslararası Ad: ${mineral.name}',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                ),
              ),
            ],
            if (mineral.alternativeNames.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Alternatif Adlar: ${mineral.alternativeNames.join(', ')}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
            if (mineral.chemicalFormula != null) ...[
              const SizedBox(height: 6),
              Text(
                mineral.chemicalFormula!,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.secondary,
                ),
              ),
            ],
            if (mineral.chemicalComposition != null) ...[
              const SizedBox(height: 4),
              Text(
                'Bileşim: ${mineral.chemicalComposition!}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (mineral.preferredDescription != null)
              Text(
                mineral.preferredDescription!,
                style: theme.textTheme.bodyLarge?.copyWith(
                  height: 1.55,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
                ),
              )
            else
              Text(
                'Bu kayıt için doğrulanmış Türkçe açıklama henüz girilmemiştir.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            const SizedBox(height: 24),
            Text(
              'Fiziksel Özellikler',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _PropertyCard(
              icon: Icons.fitness_center,
              title: 'Sertlik (Mohs)',
              value: mineral.hardnessLabel ?? 'Bilimsel aralık belirtilmedi',
            ),
            _PropertyCard(
              icon: Icons.brightness_high,
              title: 'Parlaklık',
              value: mineral.luster ?? 'Belirtilmedi',
            ),
            _PropertyCard(
              icon: Icons.palette,
              title: 'Renkler',
              value: mineral.colors.isNotEmpty
                  ? mineral.colors.join(', ')
                  : 'Belirtilmedi',
            ),
            _PropertyCard(
              icon: Icons.gesture,
              title: 'Çizgi Rengi (Streak)',
              value: mineral.streak ??
                  (mineral.isRock
                      ? 'Çoklu mineral içeren kayaçlarda değişken'
                      : 'Belirtilmedi'),
            ),
            _PropertyCard(
              icon: Icons.explore,
              title: 'Manyetik Özellik',
              value: mineral.magneticBehavior.labelTr,
            ),
            _PropertyCard(
              icon: Icons.hexagon_outlined,
              title: 'Kristal Sistemi',
              value: mineral.crystalSystem ??
                  (mineral.isRock
                      ? 'Kayaç (çoklu mineral / amorf)'
                      : 'Belirtilmedi'),
            ),
            _PropertyCard(
              icon: Icons.call_split,
              title: 'Dilinim',
              value: mineral.cleavage ??
                  (mineral.isRock
                      ? 'Kayaç düzeyinde uygulanmaz'
                      : 'Belirtilmedi'),
            ),
            _PropertyCard(
              icon: Icons.broken_image,
              title: 'Kırılma',
              value: mineral.fracture ?? 'Belirtilmedi',
            ),
            _PropertyCard(
              icon: Icons.scale,
              title: 'Özgül Ağırlık',
              value: mineral.specificGravityLabel ?? 'Belirtilmedi',
            ),
            if (mineral.transparency != null)
              _PropertyCard(
                icon: Icons.visibility_outlined,
                title: 'Saydamlık',
                value: mineral.transparency!,
              ),
            if (mineral.tenacity != null)
              _PropertyCard(
                icon: Icons.handyman_outlined,
                title: 'Dayanım (Tenacity)',
                value: mineral.tenacity!,
              ),
            if (mineral.formation != null ||
                mineral.commonUses.isNotEmpty ||
                mineral.identificationNotes != null) ...[
              const SizedBox(height: 16),
              Text(
                'Jeoloji ve Tanıma Notları',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              if (mineral.formation != null)
                _PropertyCard(
                  icon: Icons.landscape_outlined,
                  title: 'Oluşum',
                  value: mineral.formation!,
                ),
              if (mineral.commonUses.isNotEmpty)
                _PropertyCard(
                  icon: Icons.precision_manufacturing_outlined,
                  title: 'Kullanım Alanları',
                  value: mineral.commonUses.join(', '),
                ),
              if (mineral.identificationNotes != null)
                _PropertyCard(
                  icon: Icons.tips_and_updates_outlined,
                  title: 'Ayırt Edici Notlar',
                  value: mineral.identificationNotes!,
                ),
            ],
            const SizedBox(height: 16),
            Text(
              'Kaynak ve Doğrulama',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Doğrulama Durumu: ${mineral.verificationStatus.labelTr}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Kaynak: ${mineral.sourceName ?? 'Kaynak belirtilmedi'}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (mineral.sourceReference != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Referans: ${mineral.sourceReference!}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                    if (mineral.sourceUrl != null) ...[
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () =>
                            _openSourceUrl(context, mineral.sourceUrl!),
                        child: Row(
                          children: [
                            Icon(
                              Icons.open_in_new,
                              size: 16,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                mineral.sourceUrl!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final String label;
  final Color color;

  const _BadgeChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _VerificationBadge extends StatelessWidget {
  final VerificationStatus status;

  const _VerificationBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      VerificationStatus.verified => Colors.green.shade700,
      VerificationStatus.partiallyVerified => Colors.orange.shade800,
      VerificationStatus.unverified => Colors.grey.shade700,
    };

    return _BadgeChip(label: status.labelTr, color: color);
  }
}

class _PropertyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _PropertyCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: theme.colorScheme.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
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
