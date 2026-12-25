import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_content_screen.dart';
import 'admin_users_screen.dart';
import 'parent_stats_screen.dart';
import 'watch_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  Future<void> _createPlaylist(AppState state) async {
    final title = await _promptText(context, title: 'إنشاء قائمة تشغيل جديدة', hint: 'اسم القائمة');
    if (title == null || title.trim().isEmpty) return;
    try {
      await state.createPlaylist(title);
      if (mounted) showToast(context, 'تم إنشاء القائمة بنجاح');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _renamePlaylist(AppState state, Playlist pl) async {
    final title = await _promptText(context,
        title: 'تعديل اسم القائمة', hint: 'الاسم الجديد للقائمة', initial: pl.title);
    if (title == null || title.trim().isEmpty) return;
    try {
      await state.renamePlaylist(pl.id, title);
      if (mounted) showToast(context, 'تم تغيير اسم القائمة إلى: ${title.trim()}');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _deletePlaylist(AppState state, Playlist pl) async {
    final ok = await showConfirmDialog(
      context,
      'هل أنت متأكد من حذف قائمة التشغيل "${pl.title}"؟',
    );
    if (!ok) return;
    try {
      await state.deletePlaylist(pl.id);
      if (mounted) showToast(context, 'تم حذف القائمة: ${pl.title}');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _removeFromPlaylist(AppState state, Playlist pl, Video v) async {
    try {
      await state.removeFromPlaylist(pl.id, v.id);
      if (mounted) showToast(context, 'تمت الإزالة من قائمة: ${pl.title}');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
    if (mounted) setState(() {});
  }

  void _openVideo(AppState state, Video v) {
    state.playVideo(v);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WatchScreen(videoId: v.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final muted = mutedColor(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مكتبتي', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'تحديث القوائم',
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              await state.loadPlaylists();
              if (mounted) showToast(context, 'تم تحديث قوائم التشغيل');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => state.loadPlaylists(),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: AppTheme.red,
                      child: Text(
                        (state.user?.displayName ?? 'م').isNotEmpty
                            ? (state.user?.displayName ?? 'م')[0]
                            : 'م',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(state.user?.displayName ?? 'مستخدم',
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text(
                            state.live ? 'متصل بالخادم: ${state.serverUrl}' : 'غير متصل بالخادم',
                            style: TextStyle(fontSize: 11, color: muted),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (state.user != null)
                            Text('الصلاحية: ${state.user!.role}',
                                style: TextStyle(fontSize: 11, color: muted)),
                        ],
                      ),
                    ),
                    if (state.live)
                      OutlinedButton(
                        onPressed: () => state.logout(),
                        child: const Text('تسجيل خروج'),
                      ),
                  ],
                ),
              ),
            ),
            if (state.isAdminOrParent) ...[
              const SizedBox(height: 12),
              const Text('الإدارة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (state.isAdmin)
                    CustomChip(
                      label: 'إدارة المستخدمين',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AdminUsersScreen()),
                      ),
                    ),
                  if (state.isAdmin)
                    CustomChip(
                      label: 'إدارة المحتوى',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AdminContentScreen()),
                      ),
                    ),
                  CustomChip(
                    label: 'إحصائيات الأبناء',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ParentStatsScreen()),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text('سجل المشاهدة',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                if (state.history.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      final ok = await showConfirmDialog(
                          context, 'هل تريد مسح سجل المشاهدة المحلي؟');
                      if (ok) {
                        await state.clearHistory();
                        if (mounted) showToast(context, 'تم مسح سجل المشاهدة');
                      }
                    },
                    child: const Text('مسح السجل'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (state.history.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('لا يوجد سجل مشاهدة بعد.',
                    style: TextStyle(color: muted, fontSize: 13)),
              )
            else
              ...state.history.take(20).map((vidId) {
                final v = state.findVideo(vidId);
                if (v == null) return const SizedBox.shrink();
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: () => _openVideo(state, v),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    leading: SizedBox(
                      width: 84,
                      height: 48,
                      child: VideoThumbnail(video: v, height: 48),
                    ),
                    title: Text(v.title,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    subtitle: Text(v.channelName ?? '',
                        style: TextStyle(fontSize: 11, color: muted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                );
              }),
            const Divider(height: 24),
            Row(
              children: [
                const Expanded(
                  child: Text('قوائم التشغيل المحفوظة',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                TextButton.icon(
                  onPressed: () => _createPlaylist(state),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('قائمة جديدة'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (state.playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('لا توجد قوائم تشغيل بعد.',
                    style: TextStyle(color: muted, fontSize: 13)),
              )
            else
              ...state.playlists.map((pl) {
                final vids = pl.videoIds
                    .map((id) => state.findVideo(id))
                    .whereType<Video>()
                    .toList();
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    leading: const Icon(Icons.playlist_play),
                    title: Text(pl.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${vids.length} فيديو',
                        style: TextStyle(fontSize: 11, color: muted)),
                    trailing: PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert),
                      onSelected: (value) {
                        if (value == 'rename') _renamePlaylist(state, pl);
                        if (value == 'delete') _deletePlaylist(state, pl);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'rename',
                          child: Row(children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('تعديل الاسم'),
                          ]),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(children: [
                            Icon(Icons.delete_outline, size: 18, color: AppTheme.danger),
                            SizedBox(width: 8),
                            Text('حذف القائمة', style: TextStyle(color: AppTheme.danger)),
                          ]),
                        ),
                      ],
                    ),
                    children: [
                      if (vids.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text('لا توجد فيديوهات بعد.',
                              style: TextStyle(color: muted, fontSize: 13)),
                        )
                      else
                        ...vids.map((v) => ListTile(
                              onTap: () => _openVideo(state, v),
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                              leading: SizedBox(
                                width: 72,
                                height: 42,
                                child: VideoThumbnail(video: v, height: 42),
                              ),
                              title: Text(v.title,
                                  style: const TextStyle(fontSize: 13),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis),
                              trailing: IconButton(
                                tooltip: 'إزالة من القائمة',
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => _removeFromPlaylist(state, pl, v),
                              ),
                            )),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

Future<String?> _promptText(
  BuildContext context, {
  required String title,
  String hint = '',
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}
