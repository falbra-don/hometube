import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../storage_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'watch_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const String _historyKey = 'ht_search_history_v1';

  final TextEditingController _controller = TextEditingController();
  List<String> _history = [];
  String _submitted = '';

  @override
  void initState() {
    super.initState();
    _history = StorageService.getStringList(_historyKey);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _saveQuery(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    final list = [q, ..._history.where((h) => h.toLowerCase() != q.toLowerCase())];
    final limited = list.take(15).toList();
    _history = limited;
    StorageService.setStringList(_historyKey, limited);
  }

  void _runSearch(String raw) {
    final q = raw.trim();
    _saveQuery(q);
    _controller.text = q;
    _controller.selection = TextSelection.collapsed(offset: q.length);
    setState(() => _submitted = q);
  }

  void _fill(String text) {
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    setState(() => _submitted = '');
  }

  void _openVideo(Video video) {
    final state = context.read<AppState>();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WatchScreen(videoId: video.id)),
    );
    state.playVideo(video);
  }

  List<Video> _filter(AppState state, String q) {
    final ql = q.trim().toLowerCase();
    if (ql.isEmpty) return state.videos;
    return state.videos.where((v) {
      return v.title.toLowerCase().contains(ql) ||
          (v.description ?? '').toLowerCase().contains(ql) ||
          (v.channelName ?? '').toLowerCase().contains(ql);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final muted = mutedColor(context);
    final q = _controller.text.trim();
    final ql = q.toLowerCase();
    final hist = _history.where((h) => ql.isEmpty || h.toLowerCase().contains(ql)).toList();
    final dynamicSet = <String>{};
    if (q.isNotEmpty) {
      for (final v in state.videos) {
        if (v.title.toLowerCase().contains(ql)) dynamicSet.add(v.title);
        if ((v.channelName ?? '').toLowerCase().contains(ql) && (v.channelName ?? '').isNotEmpty) {
          dynamicSet.add(v.channelName!);
        }
      }
    }
    final suggestions = dynamicSet
        .where((t) => !hist.any((h) => h.toLowerCase() == t.toLowerCase()))
        .take(6)
        .toList();
    final results = _submitted.isNotEmpty ? _filter(state, _submitted) : state.videos;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _runSearch,
          onChanged: (_) => setState(() => _submitted = ''),
          decoration: InputDecoration(
            hintText: 'ابحث في الفيديوهات والقنوات...',
            isDense: true,
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: _controller.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _controller.clear();
                      setState(() => _submitted = '');
                    },
                  )
                : null,
          ),
        ),
      ),
      body: _submitted.isEmpty
          ? ListView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              children: [
                if (hist.isEmpty && suggestions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      q.isEmpty
                          ? 'اكتب كلمة للبحث في الفيديوهات والقنوات'
                          : 'اضغط Enter للبحث عن «$q»',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  ),
                ...hist.map((term) => ListTile(
                      dense: true,
                      leading: Icon(Icons.history, color: muted),
                      title: Text(term, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        tooltip: 'إدراج في حقل البحث',
                        icon: Icon(Icons.north_west, size: 18, color: muted),
                        onPressed: () => _fill(term),
                      ),
                      onTap: () => _runSearch(term),
                    )),
                ...suggestions.map((term) => ListTile(
                      dense: true,
                      leading: Icon(Icons.search, color: muted),
                      title: Text(term, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        tooltip: 'إدراج في حقل البحث',
                        icon: Icon(Icons.north_west, size: 18, color: muted),
                        onPressed: () => _fill(term),
                      ),
                      onTap: () => _runSearch(term),
                    )),
                if (q.isNotEmpty && hist.isEmpty && suggestions.isEmpty)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.search),
                    title: Text('بحث عن «$q»'),
                    onTap: () => _runSearch(q),
                  ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Text(
                    'نتائج البحث عن «$_submitted»: ${results.length}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                Expanded(
                  child: results.isEmpty
                      ? const EmptyState(message: 'لا توجد نتائج مطابقة.')
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: results.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final v = results[i];
                            return InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _openVideo(v),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 140,
                                    child: VideoThumbnail(
                                      video: v,
                                      height: 79,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          v.title,
                                          style: const TextStyle(
                                              fontSize: 13, fontWeight: FontWeight.w600),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          v.channelName ?? '',
                                          style: TextStyle(fontSize: 11, color: muted),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          state.formatViews(v.viewsCount),
                                          style: TextStyle(fontSize: 11, color: muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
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
