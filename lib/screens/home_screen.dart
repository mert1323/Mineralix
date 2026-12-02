import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/mineral_provider.dart';
import 'education_screen.dart';
import 'guide_screen.dart';
import 'identify_screen.dart';

class HomeScreen extends StatelessWidget {
  final void Function(int tabIndex)? onNavigate;

  const HomeScreen({super.key, this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mineralProvider = context.watch<MineralProvider>();
    final totalCount = mineralProvider.allRecords.length;
    final mineralCount =
        mineralProvider.allRecords.where((m) => m.isMineral).length;
    final rockCount = mineralProvider.allRecords.where((m) => m.isRock).length;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            theme.colorScheme.primary.withValues(alpha: 0.08),
            theme.colorScheme.surface,
          ],
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mineralix',
                style: theme.textTheme.headlineLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Mineralleri ve kayaçları keşfet, tanı ve öğren',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 24),
              _WelcomeCard(
                theme: theme,
                totalCount: totalCount,
                mineralCount: mineralCount,
                rockCount: rockCount,
                isLoading: mineralProvider.isLoading,
              ),
              const SizedBox(height: 24),
              Text(
                'Hızlı Erişim',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              _QuickAccessButton(
                icon: Icons.search,
                title: 'Mineral ve Kayaç Tanı',
                subtitle:
                    'Fotoğraf yükle ve bildiğin fiziksel özellikleri adım adım test et',
                color: theme.colorScheme.primary,
                onTap: () {
                  if (onNavigate != null) {
                    onNavigate!(1);
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const IdentifyScreen()),
                    );
                  }
                },
              ),
              const SizedBox(height: 12),
              _QuickAccessButton(
                icon: Icons.menu_book,
                title: 'Mineral & Kayaç Kitapçığı',
                subtitle: 'Çevrimdışı veri tabanında ara, filtrele ve incele',
                color: theme.colorScheme.secondary,
                onTap: () {
                  if (onNavigate != null) {
                    onNavigate!(2);
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const GuideScreen()),
                    );
                  }
                },
              ),
              const SizedBox(height: 12),
              _QuickAccessButton(
                icon: Icons.school,
                title: 'Eğitim ve Güvenlik',
                subtitle:
                    'Mohs sertliği, parlaklık, çizgi rengi ve güvenli saha kuralları',
                color: theme.colorScheme.tertiary,
                onTap: () {
                  if (onNavigate != null) {
                    onNavigate!(3);
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const EducationScreen(),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  final ThemeData theme;
  final int totalCount;
  final int mineralCount;
  final int rockCount;
  final bool isLoading;

  const _WelcomeCard({
    required this.theme,
    required this.totalCount,
    required this.mineralCount,
    required this.rockCount,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [
              theme.colorScheme.primary,
              theme.colorScheme.primary.withValues(alpha: 0.85),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.diamond, color: Colors.white, size: 38),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isLoading
                        ? 'Veri tabanı yükleniyor...'
                        : 'Çevrimdışı Hazır: $mineralCount Mineral · $rockCount Kayaç',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Hoş Geldiniz!',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              totalCount > 0
                  ? 'Cihazınızda $totalCount mineral ve kayaç kaydı çevrimdışı kullanıma hazır. Tanıma sihirbazı ile bildiğiniz fiziksel testleri seçerek olası adayları inceleyebilirsiniz.'
                  : 'Elinizdeki minerali veya kayacı tanımak için sihirbazı kullanın veya kitapçıktan bilgi edinin.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white.withValues(alpha: 0.92),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAccessButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _QuickAccessButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.65),
                          ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
