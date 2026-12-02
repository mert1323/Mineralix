import 'package:flutter/material.dart';
import '../models/mineral.dart';
import '../services/identification_result_merger.dart';
import '../services/image_recognition_service.dart';
import '../widgets/mineral_image.dart';
import 'mineral_detail_screen.dart';

class ResultScreen extends StatelessWidget {
  final IdentificationOutput output;

  const ResultScreen({super.key, required this.output});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = output.results;

    return Scaffold(
      appBar: AppBar(title: const Text('Tanı Sonuçları')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        children: [
          _ImageAnalysisStatusCard(imageResult: output.imageResult),
          if (output.guidanceMessage != null) ...[
            const SizedBox(height: 10),
            Card(
              color: output.isInsufficientInput ||
                      output.hasVisualPhysicalConflict
                  ? Colors.amber.shade50
                  : theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          output.isInsufficientInput ||
                                  output.hasVisualPhysicalConflict
                              ? Icons.info_outline
                              : Icons.tips_and_updates_outlined,
                          color: Colors.orange.shade800,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            output.guidanceMessage!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (output.nextRecommendedTest != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Sonraki Önerilen Test: ${output.nextRecommendedTest!}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (results.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Column(
                children: [
                  Icon(
                    Icons.search_off,
                    size: 64,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Aday listeleyebilmek için daha fazla gözlem gerekli',
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    output.nextRecommendedTest ??
                        'En az iki fiziksel test sonucu girip tekrar deneyin.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else ...[
            Text(
              'Olası Eşleşmeler (İlk ${results.length} Aday)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Eşleşme puanı girdiğiniz gözlemlerle ağırlıklı uyumu gösterir; kesin bilimsel tanı veya istatistiksel olasılık değildir.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 10),
            ...results.map((result) => _CandidateCard(result: result)),
          ],
        ],
      ),
    );
  }
}

class _ImageAnalysisStatusCard extends StatelessWidget {
  final ImageRecognitionResult imageResult;

  const _ImageAnalysisStatusCard({required this.imageResult});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isActive = imageResult.status == ImageRecognitionStatus.success;

    return Card(
      color: isActive
          ? Colors.green.shade50
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isActive ? Icons.image_search : Icons.photo_camera_outlined,
              color:
                  isActive ? Colors.green.shade800 : theme.colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isActive ? 'Görsel Analiz Aktif' : 'Görsel Analiz Durumu',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    imageResult.statusMessage,
                    style: theme.textTheme.bodySmall,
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

class _CandidateCard extends StatelessWidget {
  final IdentifyResult result;

  const _CandidateCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mineral = result.mineral;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MineralDetailScreen(mineral: mineral),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MineralImage(
                    mineral: mineral,
                    width: 48,
                    height: 48,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mineral.displayName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${mineral.name} · ${mineral.materialType.labelTr} · ${mineral.verificationStatus.labelTr}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _ScoreBadge(score: result.matchScore),
                ],
              ),
              if (result.matchedFeatures.isNotEmpty) ...[
                const SizedBox(height: 10),
                _SectionBullets(
                  title: 'Eşleşen Özellikler',
                  items: result.matchedFeatures,
                  color: Colors.green.shade800,
                  icon: Icons.check_circle_outline,
                ),
              ],
              if (result.conflictingFeatures.isNotEmpty) ...[
                const SizedBox(height: 8),
                _SectionBullets(
                  title: 'Çelişen Özellikler',
                  items: result.conflictingFeatures,
                  color: Colors.red.shade700,
                  icon: Icons.warning_amber_rounded,
                ),
              ],
              if (result.missingInformation.isNotEmpty) ...[
                const SizedBox(height: 8),
                _SectionBullets(
                  title: 'Eksik Bilgiler',
                  items: result.missingInformation.take(3).toList(),
                  color: Colors.grey.shade700,
                  icon: Icons.help_outline,
                ),
              ],
              if (result.nextSuggestedTest != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Sonraki önerilen test: ${result.nextSuggestedTest!}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreBadge extends StatelessWidget {
  final double score;

  const _ScoreBadge({required this.score});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = score >= 70
        ? Colors.green.shade700
        : score >= 40
            ? theme.colorScheme.tertiary
            : theme.colorScheme.outline;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            '${score.round()} / 100',
            style: theme.textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'Eşleşme Puanı',
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionBullets extends StatelessWidget {
  final String title;
  final List<String> items;
  final Color color;
  final IconData icon;

  const _SectionBullets({
    required this.title,
    required this.items,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 4),
        ...items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
