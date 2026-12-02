import 'dart:io';
import 'package:flutter/material.dart' hide MaterialType;
import 'package:provider/provider.dart';
import '../models/mineral.dart';
import '../models/physical_criteria.dart';
import '../providers/identify_provider.dart';
import '../providers/mineral_provider.dart';
import '../services/identification_engine.dart';
import '../services/photo_service.dart';
import 'result_screen.dart';

class IdentifyScreen extends StatefulWidget {
  const IdentifyScreen({super.key});

  @override
  State<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _IdentifyScreenState extends State<IdentifyScreen> {
  final PageController _pageController = PageController();
  final PhotoService _photoService = PhotoService();
  final IdentificationEngine _engine = IdentificationEngine();
  bool _isLoading = false;

  static const _colorOptions = [
    'beyaz',
    'siyah',
    'gri',
    'kırmızı',
    'turuncu',
    'sarı',
    'yeşil',
    'mavi',
    'mor',
    'pembe',
    'kahverengi',
    'şeffaf',
    'altın',
  ];

  static const _streakOptions = [
    'beyaz',
    'siyah',
    'kırmızı',
    'sarı',
    'yeşil',
    'mavi',
    'gri',
    'kahverengi',
  ];

  static const _lusterOptions = [
    (
      'Metallic',
      'Metalik',
      'Cilalı metal gibi kuvvetli yansıtıcı (pirit, hematit, magnetit).',
      Icons.brightness_high,
    ),
    (
      'Vitreous',
      'Camsı (Vitreous)',
      'Kırık cam gibi parlak yansıma (kuvars, kalsit, florit).',
      Icons.water_drop_outlined,
    ),
    (
      'Pearly',
      'İnci (Pearly)',
      'İnci kabuğu veya yapraksı katman parıltısı (talk, mika).',
      Icons.auto_awesome_outlined,
    ),
    (
      'Silky',
      'İpeksi (Silky)',
      'Paralel lifli yüzeylerde ipeksi parıltı (malakit).',
      Icons.waves,
    ),
    (
      'Resinous',
      'Reçinemsi (Resinous)',
      'Çam reçinesi / kehribar görünümü (sfalerit, kükürt).',
      Icons.flare_outlined,
    ),
    (
      'Greasy',
      'Yağlı / Mumsu (Greasy)',
      'Hafif yağ veya balmumu kaplı gibi görünüm (turkuaz, serpantin).',
      Icons.blur_on,
    ),
    (
      'Dull/Earthy',
      'Mat / Topraksı (Dull)',
      'Işığı dağıtır, parlaklık vermez (kaolinit, bazalt, kireçtaşı).',
      Icons.texture,
    ),
  ];

  static const _fractureOptions = [
    'Konkoidal',
    'Düzensiz',
    'Topraksı',
    'Kıymıksı',
    'Yapraksı',
  ];

  static const _transparencyOptions = [
    'Saydam',
    'Yarı saydam',
    'Opak',
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(BuildContext context, PhotoSource source) async {
    final identifyProvider = context.read<IdentifyProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final selected = await _photoService.pickAndValidate(source);
      if (selected != null) {
        identifyProvider.setImagePath(selected.path);
      }
    } on PhotoValidationException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _submit(BuildContext context) async {
    final identifyProvider = context.read<IdentifyProvider>();
    final mineralProvider = context.read<MineralProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isLoading = true);
    try {
      final output = await _engine.identify(
        criteria: identifyProvider.toCriteria(),
        imagePath: identifyProvider.imagePath,
        catalogOverride: mineralProvider.allRecords,
      );

      if (!mounted) return;
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(output: output),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Tanıma değerlendirmesi sırasında bir hata oluştu.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _jumpToStep(IdentifyProvider provider, int step) {
    provider.goToStep(step);
    _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<IdentifyProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mineral & Kayaç Tanı'),
        actions: [
          TextButton(
            onPressed: () {
              provider.reset();
              _pageController.jumpToPage(0);
            },
            child: const Text(
              'Sıfırla',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Adım ${provider.currentStep + 1}/${IdentifyProvider.totalSteps}',
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      'Yalnızca bildiklerinizi girin (tüm adımlar isteğe bağlı)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value:
                      (provider.currentStep + 1) / IdentifyProvider.totalSteps,
                  borderRadius: BorderRadius.circular(4),
                  minHeight: 6,
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildPhotoAndTypeStep(context, provider),
                _buildHardnessStep(context, provider),
                _buildLusterStep(context, provider),
                _buildMagneticStep(context, provider),
                _buildColorAndStreakStep(context, provider),
                _buildCleavageFractureStep(context, provider),
                _buildSpecificGravityStep(context, provider),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              children: [
                if (provider.currentStep > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _jumpToStep(
                        provider,
                        provider.currentStep - 1,
                      ),
                      child: const Text('Geri'),
                    ),
                  ),
                if (provider.currentStep > 0) const SizedBox(width: 10),
                if (!provider.isLastStep)
                  Expanded(
                    child: TextButton(
                      onPressed: () => _jumpToStep(
                        provider,
                        provider.currentStep + 1,
                      ),
                      child: const Text('Atla / İleri'),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _isLoading ? null : () => _submit(context),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            provider.isLastStep
                                ? 'Sonuçları Değerlendir'
                                : 'Şimdi Sonuçları Gör',
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoAndTypeStep(
    BuildContext context,
    IdentifyProvider provider,
  ) {
    final theme = Theme.of(context);
    final imagePath = provider.imagePath;

    return _StepContainer(
      title: '1. Fotoğraf ve Tür Seçimi (İsteğe Bağlı)',
      guide: const _TestGuideInfo(
        purpose:
            'Taşınızın fotoğrafını saklayabilir ve yalnızca mineral ya da kayaç adaylarına odaklanabilirsiniz.',
        howTo:
            'Gün ışığında, taşın taze kırılmış veya temiz yüzeyini net biçimde fotoğraflayın.',
        materials: 'Telefon kamerası veya galeriden mevcut fotoğraf.',
        limitations:
            'Görsel analiz henüz etkin değil: Yapay zekâ görsel modeli eklenene kadar adaylar yalnızca fiziksel özellikleriniz üzerinden hesaplanır.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (imagePath != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(imagePath),
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => provider.setImagePath(null),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Fotoğrafı Kaldır'),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(context, PhotoSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Kamera'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(context, PhotoSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galeri'),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Görsel analiz henüz etkin değil. Sahte yapay zekâ tahmini üretilmez.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Örnek Türü Filtresi (İsteğe Bağlı)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Mineral + Kayaç'),
                selected: provider.materialTypeFilter == null,
                onSelected: (_) => provider.setMaterialTypeFilter(null),
              ),
              ChoiceChip(
                label: const Text('Yalnızca Mineral'),
                selected: provider.materialTypeFilter == MaterialType.mineral,
                onSelected: (_) =>
                    provider.setMaterialTypeFilter(MaterialType.mineral),
              ),
              ChoiceChip(
                label: const Text('Yalnızca Kayaç'),
                selected: provider.materialTypeFilter == MaterialType.rock,
                onSelected: (_) =>
                    provider.setMaterialTypeFilter(MaterialType.rock),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHardnessStep(BuildContext context, IdentifyProvider provider) {
    return _StepContainer(
      title: '2. Sertlik Testi (Mohs Ölçeği)',
      guide: const _TestGuideInfo(
        purpose:
            'Mineral veya kayacın başka bir malzemeyi çizme ya da çizilme direncini aralık olarak belirler.',
        howTo:
            'Sırayla tırnak (~2.5), bakır para (~3.5), çelik bıçak (~5.5) ve sabit cam (~5.5) ile kontrollü çizme testi yapın. Oluşan izi parmakla silip gerçek çizik olup olmadığını doğrulayın.',
        materials: 'Tırnak, bakır para, kör çelik bıçak, cam parçası.',
        limitations:
            'Cam çizme testi tek başına kesin bir Mohs değeri vermez, yalnızca 5.5 üzeri bir aralığa işaret eder. Kayaçlarda sertlik bileşenlere göre değişebilir.',
        safetyWarning:
            'Cam kenarlarına dikkat edin; taşları kırmayın, tatmayın ve asit kullanmayın.',
      ),
      child: Column(
        children: HardnessTestResult.values
            .map(
              (opt) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _OptionTile(
                  label: opt.labelTr,
                  selected: provider.hardnessTest == opt,
                  onTap: () => provider.setHardnessTest(opt),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildLusterStep(BuildContext context, IdentifyProvider provider) {
    return _StepContainer(
      title: '3. Parlaklık (Luster)',
      guide: const _TestGuideInfo(
        purpose: 'Mineral yüzeyinin ışığı nasıl yansıttığını belirler.',
        howTo:
            'Taşın temiz veya taze kırılmış yüzeyini gün ışığında hafifçe çevirerek yansıma karakterini gözlemleyin.',
        materials: 'Gün ışığı veya el feneri.',
        limitations:
            'Toz, kir veya paslanmış yüzeyler gerçek parlaklığı gizleyebilir.',
      ),
      child: Column(
        children: [
          ..._lusterOptions.map(
            (opt) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _OptionTile(
                label: opt.$2,
                subtitle: opt.$3,
                icon: opt.$4,
                selected: provider.luster == opt.$1,
                onTap: () => provider.setLuster(opt.$1),
              ),
            ),
          ),
          _OptionTile(
            label: 'Bilinmiyor / Emin değilim',
            icon: Icons.help_outline,
            selected: provider.luster == null,
            onTap: () => provider.setLuster(null),
          ),
        ],
      ),
    );
  }

  Widget _buildMagneticStep(BuildContext context, IdentifyProvider provider) {
    return _StepContainer(
      title: '4. Manyetik Özellik Testi',
      guide: const _TestGuideInfo(
        purpose:
            'Magnetit gibi manyetik demir oksitleri benzer görünümlü diğer minerallerden hızla ayırır.',
        howTo:
            'Küçük bir mıknatısı taşın yüzeyine yaklaştırın. Hafif çekim olup olmadığını kontrol etmek için küçük bir parçayı düz zeminde test edebilirsiniz.',
        materials: 'Güçlü mıknatıs (neodimyum veya standart mıknatıs).',
        limitations:
            'Bazalt veya kromit yalnızca çok zayıf tepki verebilir; zayıf mıknatıslarla fark edilmeyebilir.',
      ),
      child: Column(
        children: MagneticBehavior.values
            .map(
              (opt) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _OptionTile(
                  label: opt.labelTr,
                  selected: provider.magneticBehavior == opt,
                  onTap: () => provider.setMagneticBehavior(opt),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildColorAndStreakStep(
    BuildContext context,
    IdentifyProvider provider,
  ) {
    final theme = Theme.of(context);
    return _StepContainer(
      title: '5. Dış Renk ve Çizgi Rengi (Streak)',
      guide: const _TestGuideInfo(
        purpose:
            'Dış renk değişebilse de toz çizgi rengi özellikle hematit, magnetit ve pirit ayrımında çok güvenilirdir.',
        howTo:
            'Taşı sırsız beyaz porselen (veya fayansın sırsız arka yüzü) üzerinde hafifçe sürterek bıraktığı toz rengini gözlemleyin.',
        materials: 'Sırsız beyaz seramik plaka.',
        limitations:
            'Mohs 6.5 üzerindeki taşlar seramiği çizer ve toz bırakmaz.',
        safetyWarning:
            'Oluşan tozu kesinlikle solumayın ve testten sonra ellerinizi yıkayın.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Gördüğünüz Renkler (Birden fazla seçebilirsiniz)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _colorOptions
                .map(
                  (color) => FilterChip(
                    label: Text(color),
                    selected: provider.colors.contains(color),
                    onSelected: (_) => provider.toggleColor(color),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'Çizgi Rengi (İsteğe Bağlı)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Bilinmiyor'),
                selected: provider.streak == null,
                onSelected: (_) => provider.setStreak(null),
              ),
              ..._streakOptions.map(
                (s) => ChoiceChip(
                  label: Text(s),
                  selected: provider.streak == s,
                  onSelected: (_) => provider.setStreak(s),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCleavageFractureStep(
    BuildContext context,
    IdentifyProvider provider,
  ) {
    final theme = Theme.of(context);
    return _StepContainer(
      title: '6. Dilinim, Kırılma ve Saydamlık',
      guide: const _TestGuideInfo(
        purpose:
            'Kalsit/halit gibi düz yüzeyli ayrılan mineralleri kuvars gibi kabuksu kırılanlardan ayırır.',
        howTo:
            'Işığı çevirerek taşın ayna gibi düz kırılma düzlemleri (dilinim) mi yoksa kavisli/pürüzlü yüzeyler mi gösterdiğine bakın.',
        materials: 'Göz veya büyüteç (10x lup).',
        limitations:
            'Kayaçlarda mineral düzeyindeki dilinim her zaman seçilemez; taşları kırmaya çalışmayın.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dilinim Gözlemi',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          ...CleavageObservation.values.map(
            (opt) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _OptionTile(
                label: opt.labelTr,
                selected: provider.cleavage == opt,
                onTap: () => provider.setCleavage(opt),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Kırılma Biçimi',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Bilinmiyor'),
                selected: provider.fracture == null,
                onSelected: (_) => provider.setFracture(null),
              ),
              ..._fractureOptions.map(
                (f) => ChoiceChip(
                  label: Text(f),
                  selected: provider.fracture == f,
                  onSelected: (_) => provider.setFracture(f),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Saydamlık',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Bilinmiyor'),
                selected: provider.transparency == null,
                onSelected: (_) => provider.setTransparency(null),
              ),
              ..._transparencyOptions.map(
                (t) => ChoiceChip(
                  label: Text(t),
                  selected: provider.transparency == t,
                  onSelected: (_) => provider.setTransparency(t),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSpecificGravityStep(
    BuildContext context,
    IdentifyProvider provider,
  ) {
    return _StepContainer(
      title: '7. Özgül Ağırlık (İsteğe Bağlı)',
      guide: const _TestGuideInfo(
        purpose:
            'Benzer görünümdeki taşlarda (ör. barit vs kalsit, ponza vs kuvars) yoğunluk farkını yakalar.',
        howTo:
            'Taşı avucunuzda tartarak boyutuna göre olağandışı hafif mi yoksa ağır mı hissettirdiğini değerlendirin.',
        materials:
            'El ile karşılaştırma veya hassas terazi + su taşması ölçümü.',
        limitations:
            'Çok küçük parçalarda elde ağırlık tahmini yanıltıcı olabilir; emin değilseniz "Bilinmiyor" seçin.',
      ),
      child: Column(
        children: SpecificGravityLevel.values
            .map(
              (opt) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _OptionTile(
                  label: opt.labelTr,
                  selected: provider.specificGravityLevel == opt,
                  onTap: () => provider.setSpecificGravityLevel(opt),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _StepContainer extends StatelessWidget {
  final String title;
  final _TestGuideInfo guide;
  final Widget child;

  const _StepContainer({
    required this.title,
    required this.guide,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              guide,
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _TestGuideInfo extends StatelessWidget {
  final String purpose;
  final String howTo;
  final String materials;
  final String limitations;
  final String? safetyWarning;

  const _TestGuideInfo({
    required this.purpose,
    required this.howTo,
    required this.materials,
    required this.limitations,
    this.safetyWarning,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      initiallyExpanded: false,
      leading: Icon(Icons.menu_book_outlined, color: theme.colorScheme.primary),
      title: Text(
        'Test Rehberi, Malzemeler ve Sınırlamalar',
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ne işe yarar: $purpose', style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Text('Nasıl yapılır: $howTo', style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Text('Malzeme: $materials', style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Text('Sınırlamalar: $limitations',
                  style: theme.textTheme.bodySmall),
              if (safetyWarning != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          size: 16, color: Colors.orange.shade800),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          safetyWarning!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.brown.shade900,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _OptionTile({
    required this.label,
    this.subtitle,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.primary.withValues(alpha: 0.1)
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outline.withValues(alpha: 0.3),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.normal,
                        color: selected ? theme.colorScheme.primary : null,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check, size: 18, color: theme.colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
