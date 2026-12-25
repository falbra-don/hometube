import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'search_screen.dart';
import 'watch_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _submitSearch(String value) {
    context.read<AppState>().setSearchQuery(value.trim());
  }

  void _clearSearch() {
    _search.clear();
    context.read<AppState>().setSearchQuery('');
  }

  void _openVideo(Video video) {
    final state = context.read<AppState>();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WatchScreen(videoId: video.id)),
    );
    state.playVideo(video);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final list = state.filteredVideos;
    final muted = mutedColor(context);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 30,
              height: 22,
              decoration: BoxDecoration(
                color: AppTheme.red,
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 8),
            const Text('HomeTube', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'البحث',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),
          IconButton(
            tooltip: 'تبديل المظهر',
            icon: Icon(state.lightMode ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
            onPressed: () => state.toggleTheme(),
          ),
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: () => state.refreshCatalog(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: _submitSearch,
              decoration: InputDecoration(
                hintText: 'ابحث في الفيديوهات...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _search.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: _clearSearch,
                      )
                    : null,
                isDense: true,
              ),
              onChanged: (v) => setState(() {}),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: state.categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = state.categories[i];
                return CustomChip(
                  label: c.name,
                  active: state.selectedCategory == c.id,
                  onTap: () => state.selectCategory(c.id),
                );
              },
            ),
          ),
          if (state.searchQuery.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'نتائج البحث عن: ${state.searchQuery}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(onPressed: _clearSearch, child: const Text('إلغاء البحث')),
                ],
              ),
            ),
          Expanded(
            child: list.isEmpty
                ? const EmptyState(message: 'لا توجد فيديوهات مطابقة حالياً.')
                : RefreshIndicator(
                    onRefresh: () => state.refreshCatalog(),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final count = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
                        return GridView.builder(
                          padding: const EdgeInsets.all(12),
                          physics: const AlwaysScrollableScrollPhysics(),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: count,
                            childAspectRatio: 0.82,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 14,
                          ),
                          itemCount: list.length,
                          itemBuilder: (_, i) => VideoCard(
                            video: list[i],
                            onTap: () => _openVideo(list[i]),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
