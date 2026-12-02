import 'package:flutter/material.dart';
import '../widgets/education_card.dart';

class EducationScreen extends StatelessWidget {
  const EducationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Eğitim ve Güvenlik')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Card(
              color: Colors.amber.shade50,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Colors.orange.shade800),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Güvenlik İlkesi: Bilinmeyen taşları asla tatmayın, kırmayın, tozunu solumayın veya korumasız asit/kimyasal testleri uygulamayın.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.brown.shade900,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          EducationCard(
            icon: Icons.fitness_center,
            title: 'Sertlik (Mohs Ölçeği ve Referanslar)',
            description:
                'Tırnak, bakır, çelik ve cam testlerinin anlamı ve sınırları',
            onTap: () => _showDetail(
              context,
              title: 'Mohs Sertlik Ölçeği ve Güvenli Test',
              content: _hardnessContent,
            ),
          ),
          EducationCard(
            icon: Icons.brightness_high,
            title: 'Parlaklık (Luster)',
            description:
                'Metalik, camsı, inci, ipeksi, reçinemsi, yağlı ve mat görünümler',
            onTap: () => _showDetail(
              context,
              title: 'Parlaklık Türleri',
              content: _lusterContent,
            ),
          ),
          EducationCard(
            icon: Icons.brush,
            title: 'Çizgi Rengi (Streak)',
            description:
                'Sırsız seramik plakada toz rengi gözlemi ve dikkat edilecekler',
            onTap: () => _showDetail(
              context,
              title: 'Çizgi Rengi (Streak)',
              content: _streakContent,
            ),
          ),
          EducationCard(
            icon: Icons.explore,
            title: 'Manyetik Özellik, Dilinim ve Özgül Ağırlık',
            description:
                'Mıknatıs testi, düz yüzey ayrılması ve yoğunluk hissi',
            onTap: () => _showDetail(
              context,
              title: 'Manyetiklik, Dilinim, Kırılma ve Özgül Ağırlık',
              content: _otherPropertiesContent,
            ),
          ),
          EducationCard(
            icon: Icons.layers,
            title: 'Mineral ve Kayaç Farkı',
            description:
                'Neden kayaçlar tek bir kimyasal formüle sahip değildir?',
            onTap: () => _showDetail(
              context,
              title: 'Mineral ile Kayaç Arasındaki Farklar',
              content: _mineralVsRockContent,
            ),
          ),
          EducationCard(
            icon: Icons.health_and_safety,
            title: 'Güvenli Saha Testleri ve Yasak Davranışlar',
            description:
                'Asit/kimyasal, tatma ve toz soluma riskleri ile güvenli alternatifler',
            onTap: () => _showDetail(
              context,
              title: 'Mineral Testlerinde Güvenlik Rehberi',
              content: _safetyContent,
            ),
          ),
        ],
      ),
    );
  }

  void _showDetail(
    BuildContext context, {
    required String title,
    required String content,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Text(
                    content,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          height: 1.6,
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _hardnessContent = '''
Mohs sertlik ölçeği, 1812 yılında Friedrich Mohs tarafından geliştirilmiş göreli bir çizilme direnci ölçeğidir (1'den 10'a kadar).

Ölçek Referansları:
• 1 - Talk (tırnakla çok kolay çizilir)
• 2 - Jips (tırnakla çizilir)
• 3 - Kalsit (bakır parayla çizilir)
• 4 - Florit (çakı ile kolayca çizilir)
• 5 - Apatit (çakı/çelik bıçakla zor çizilir)
• 6 - Ortoklas Feldspat (çelik eğe ile çizilir, camı hafifçe çizer)
• 7 - Kuvars (camı ve çeliği kolayca çizer)
• 8 - Topaz
• 9 - Korund
• 10 - Elmas

Günlük Referans Malzemeler Nasıl Kullanılır?
• Tırnak (~2.5): Tırnağınız taşı çiziyorsa sertlik yaklaşık 1.0 - 2.5 aralığındadır.
• Bakır Para (~3.5): Tırnak çizmiyor ancak bakır para çiziyorsa yaklaşık 2.5 - 3.5 aralığındadır.
• Çelik Çakı (~5.5): Çakı taşı çiziyor, taş camı çizmiyorsa yaklaşık 3.5 - 5.5 aralığındadır.
• Cam (~5.5): Taş camı çiziyorsa sertlik yaklaşık 5.5 ve üzerindedir (kesin bir tek sayı vermez!).

Testin Sınırlamaları:
• Cam çizme testi tek başına kesin Mohs değeri (örneğin mutlaka 6 veya 7) üretmez; yalnızca 5.5 üzeri bir aralığa işaret eder.
• Ayrışmış, tozlu veya gevşek bağlı yüzeyler olduğundan daha yumuşak görünebilir.
• Çizik sanılan iz bazen karşıdaki yumuşak cismin taş yüzeyinde bıraktığı toz izi olabilir; izi parmakla silerek gerçek çizik olup olmadığını kontrol edin.
• Kayaçlarda sertlik, içerdikleri farklı minerallere göre noktadan noktaya değişebilir.''';

  static const _lusterContent = '''
Parlaklık (luster), mineralin taze kırılmış yüzeyinin ışığı yansıtma biçimini tanımlar.

Temel Türler:
• Metalik (Metallic): Cilalı metal gibi opak ve kuvvetli yansıtıcı (pirit, magnetit, galen, hematit).
• Camsı (Vitreous): Kırık cam gibi parlak yansıma (kuvars, kalsit, florit, feldspat).
• İnci (Pearly): İnci kabuğu veya yapraksı katman parıltısı (talk, muskovit, biyotit).
• İpeksi (Silky): Paralel lifli yüzeylerde ipek kumaş benzeri parıltı (malakit, lifsi jips).
• Reçinemsi (Resinous): Çam reçinesi veya kehribar görünümü (sfalerit, kükürt).
• Yağlı / Mumsu (Greasy / Waxy): İnce yağ veya balmumu tabakası kaplıymış gibi görünüm (turkuaz, serpantin).
• Mat / Topraksı (Dull / Earthy): Işığı dağıtır, parlaklık vermez (kaolinit, bazalt, kireçtaşı).

İpucu: Dış yüzeydeki kir veya oksidasyon parlaklığı gizleyebilir; mümkünse taşın doğal temiz yüzeyini gün ışığında inceleyin.''';

  static const _streakContent = '''
Çizgi rengi (streak), mineralin sırsız beyaz porselen plakaya sürtüldüğünde bıraktığı toz rengidir.

Neden Önemlidir?
• Dış renk kirliliklerden etkilenebilir ama toz rengi çok daha kararlıdır.
• Hematit dışarıdan metalik gri/siyah görünse bile kırmızı-kahverengi çizgi bırakır.
• Magnetit siyah, pirit yeşilimsi-siyah çizgi verir.
• Götit koyu kahverengi görünse de sarı-kahverengi çizgi bırakır.

Sınırlamalar ve Güvenlik:
• Mohs sertliği ~6.5-7 üzerinde olan mineraller (ör. kuvars, topaz, korund) porselen plakayı çizer ve toz bırakmaz.
• Test sonrası oluşan mineral tozunu kesinlikle solumayın ve testten sonra ellerinizi yıkayın.''';

  static const _otherPropertiesContent = '''
Manyetik Özellik:
• Güçlü mıknatıs yaklaştırıldığında magnetit belirgin şekilde çekilir.
• Bazalt veya kromit gibi kayaç ve mineraller ise yalnızca çok zayıf tepki verebilir.

Dilinim (Cleavage) ve Kırılma (Fracture):
• Dilinim: Mineralin kristal düzlemleri boyunca düz, ayna gibi yüzeyler vererek ayrılmasıdır (kalsit 3 yönlü eşkenar, halit ve galen 90° kübik, mika ince yapraksı).
• Konkoidal Kırılma: Dilinimi olmayan kuvars ve obsidyende görülen midye kabuğu biçimli kavisli kırılmadır.

Özgül Ağırlık:
• Benzer boyuttaki bir taşa göre elde hissedilen ağırlık farkıdır. Kuvars/feldspat orta (~2.6), barit (~4.5) ve galen (~7.5) belirgin şekilde ağır, ponza ise (<1.0) çok hafiftir.''';

  static const _mineralVsRockContent = '''
Mineral:
• Doğal olarak oluşan, inorganik, katı, belirli bir kimyasal formüle ve düzenli kristal yapısına sahip homojen maddedir (ör. Kuvars SiO2, Kalsit CaCO3).

Kayaç:
• Bir veya birden fazla mineralin (veya volkanik camın/organik kalıntıların) doğal yollarla bir araya gelmesiyle oluşmuş topluluktur (ör. Granit = Kuvars + Feldspat + Mika).
• Birden fazla mineralden oluştukları için kayaçlara tek bir kimyasal formül veya tek bir kristal sistemi atanmaz.
• Kayaçlar oluşumlarına göre Magmatik (Granit, Bazalt, Obsidyen), Tortul (Kireçtaşı, Kumtaşı, Şeyl) ve Metamorfik (Mermer, Arduvaz, Gnays, Kuvarsit) olarak üçe ayrılır.''';

  static const _safetyContent = '''
Mineral ve kayaçları incelerken aşağıdaki güvenlik kurallarına uyun:

KESİNLİKLE YAPILMAMASI GEREKENLER:
• Bilinmeyen taşları tatmayın veya dilinizle test etmeyin (galen gibi kurşunlu mineraller veya zehirli tuzlar sağlık riski taşır).
• Taşları kırıp toz çıkarmayın ve tozunu solumayın (lifsi serpantin/asbest ve silika tozu akciğerler için tehlikelidir).
• Hidroklorik asit (HCl) gibi güçlü kimyasalları ev ortamında veya korumasız kullanmayın.

GÜVENLİ ALTERNATİFLER:
• Sertlik için yalnızca tırnak, bakır para, kör uçlu çelik ve sabit bir cam parçasını kontrollü kullanın.
• Obsidyen ve kuvars kırıkları jilet kadar keskindir; keskin kenarlara dikkat edin.
• Testlerden sonra ellerinizi mutlaka sabunlu suyla yıkayın.''';
}
