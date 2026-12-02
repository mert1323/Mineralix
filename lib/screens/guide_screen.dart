import 'package:flutter/material.dart' hide MaterialType;
import 'package:provider/provider.dart';
import '../models/mineral.dart';
import '../providers/mineral_provider.dart';
import '../widgets/mineral_card.dart';
import 'mineral_detail_screen.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  Future<void> _handleSync(BuildContext context) async {
    final provider = context.read<MineralProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await provider.syncWithRemote();
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text(result.message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MineralProvider>();
    final items = provider.minerals;
    final categories = provider.categories;
    final selectedCategory = provider.selectedCategory;
    final selectedType = provider.selectedMaterialType;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mineral & Kayaç Kitapçığı'),
        actions: [
          if (provider.isSyncing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Çevrimiçi Güncellemeleri Kontrol Et',
              icon: const Icon(Icons.sync),
              onPressed: () => _handleSync(context),
            ),
        ],
      ),
      body: Column(
        children: [
          if (provider.error != null)
            MaterialBanner(
              content: Text(provider.error!),
              actions: [
                TextButton(
                  onPressed: provider.initData,
                  child: const Text('Yeniden Dene'),
                ),
              ],
            ),
          if (provider.syncMessage != null)
            MaterialBanner(
              content: Text(provider.syncMessage!),
              actions: [
                TextButton(
                  onPressed: provider.clearSyncMessage,
                  child: const Text('Kapat'),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: SearchBar(
              hintText: 'Türkçe, uluslararası ad veya formül ara...',
              leading: const Icon(Icons.search),
              onChanged: provider.setSearchQuery,
              elevation: WidgetStateProperty.all(1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('Tümü'),
                    selected: selectedType == null,
                    onSelected: (_) => provider.setMaterialType(null),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Mineraller'),
                    selected: selectedType == MaterialType.mineral,
                    onSelected: (_) =>
                        provider.setMaterialType(MaterialType.mineral),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Kayaçlar'),
                    selected: selectedType == MaterialType.rock,
                    onSelected: (_) =>
                        provider.setMaterialType(MaterialType.rock),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('Yalnızca Doğrulanmış'),
                    selected: provider.verifiedOnly,
                    onSelected: provider.setVerifiedOnly,
                  ),
                ],
              ),
            ),
          ),
          if (categories.isNotEmpty)
            SizedBox(
              height: 46,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: categories.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: const Text('Tüm Kategoriler'),
                        selected: selectedCategory == null,
                        onSelected: (val) {
                          if (val) provider.setCategory(null);
                        },
                      ),
                    );
                  }
                  final category = categories[index - 1];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(category),
                      selected: selectedCategory == category,
                      onSelected: (val) {
                        provider.setCategory(val ? category : null);
                      },
                    ),
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${selectedCategory ?? (selectedType?.labelTr ?? "Tüm Kayıtlar")} (${items.length})',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading && items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.search_off,
                                size: 52,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.35),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Arama veya filtrelere uygun kayıt bulunamadı.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final mineral = items[index];
                          return MineralCard(
                            mineral: mineral,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    MineralDetailScreen(mineral: mineral),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
