import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'watch_screen.dart';

class AdminContentScreen extends StatefulWidget {
  const AdminContentScreen({super.key});

  @override
  State<AdminContentScreen> createState() => _AdminContentScreenState();
}

class _AdminContentScreenState extends State<AdminContentScreen> {
  final TextEditingController _ytUrl = TextEditingController();
  List<Map<String, dynamic>> _jobs = [];
  bool _inspecting = false;
  bool _hadActiveJobs = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadJobs());
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) _loadJobs(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ytUrl.dispose();
    super.dispose();
  }

  Future<void> _loadJobs({bool silent = false}) async {
    if (!mounted) return;
    final state = context.read<AppState>();
    if (!state.live || !state.isAdmin) return;
    final jobs = await state.loadYtJobs();
    if (!mounted) return;
    final activeJobs = jobs
        .where((j) => (j['status'] ?? '') == 'queued' || (j['status'] ?? '') == 'downloading')
        .toList();
    final hasActive = activeJobs.isNotEmpty;
    setState(() {
      _jobs = jobs.where((j) => (j['status'] ?? '') != 'done').toList();
    });
    if (_hadActiveJobs && !hasActive) {
      await state.refreshCatalog();
    }
    _hadActiveJobs = hasActive;
  }

  Future<void> _addCategory() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة اهتمام جديد'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'مثال: التقنية، العلوم، اللغات...'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('إضافة الاهتمام'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    try {
      await context.read<AppState>().createCategory(name);
      if (mounted) showToast(context, 'تمت إضافة الاهتمام');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _openChannelDialog([Channel? existing]) async {
    final state = context.read<AppState>();
    final cats = state.categories.where((c) => c.id != 'cat_all').toList();
    if (cats.isEmpty) {
      showToast(context, 'أضف اهتماماً أولاً قبل إنشاء قناة', error: true);
      return;
    }
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _ChannelDialog(existing: existing, categories: cats),
    );
    if (!mounted || result != true) return;
    showToast(context, existing == null ? 'تمت إضافة القناة' : 'تم حفظ تعديلات القناة');
  }

  Future<void> _openVideoDialog([Video? existing]) async {
    final state = context.read<AppState>();
    if (state.channels.isEmpty) {
      showToast(context, 'أضف قناة أولاً قبل إضافة فيديو', error: true);
      return;
    }
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _VideoDialog(existing: existing, channels: state.channels),
    );
    if (!mounted || result != true) return;
    showToast(context, existing == null ? 'تم حفظ الفيديو بنجاح' : 'تم تحديث الفيديو بنجاح');
  }

  Future<void> _deleteCategory(String id) async {
    final ok = await showConfirmDialog(context, 'هل تريد حذف هذا الاهتمام؟');
    if (!ok) return;
    try {
      await context.read<AppState>().deleteCategory(id);
      if (mounted) showToast(context, 'تم حذف الاهتمام');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _deleteChannel(Channel ch) async {
    final ok = await showConfirmDialog(context, 'هل تريد حذف هذه القناة؟');
    if (!ok) return;
    try {
      await context.read<AppState>().deleteChannel(ch.id);
      if (mounted) showToast(context, 'تم حذف القناة');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _deleteVideo(Video v) async {
    final ok = await showConfirmDialog(context, 'هل تريد حذف هذا الفيديو؟');
    if (!ok) return;
    try {
      await context.read<AppState>().deleteVideo(v.id);
      if (mounted) showToast(context, 'تم حذف الفيديو');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _inspectYoutube() async {
    if (_inspecting) return;
    final url = _ytUrl.text.trim();
    if (url.isEmpty) {
      showToast(context, 'أدخل رابط فيديو يوتيوب أولاً', error: true);
      return;
    }
    final state = context.read<AppState>();
    if (!state.live) {
      showToast(context, 'التنزيل من يوتيوب يتطلب الاتصال بالخادم', error: true);
      return;
    }
    setState(() => _inspecting = true);
    try {
      final info = await state.inspectYouTube(url);
      if (!mounted) return;
      _ytUrl.clear();
      final payload = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _YtDialog(info: info, sourceUrl: url),
      );
      if (payload == null || !mounted) return;
      await state.startYouTubeDownload(payload);
      if (!mounted) return;
      showToast(context, 'تمت إضافة الفيديو إلى قائمة التنزيل');
      await _loadJobs();
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _inspecting = false);
    }
  }

  Future<void> _cancelJob(String id) async {
    try {
      await context.read<AppState>().cancelYtJob(id);
      await _loadJobs();
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'queued':
        return 'في الانتظار';
      case 'downloading':
        return 'جاري التنزيل';
      case 'done':
        return 'مكتمل';
      case 'error':
        return 'فشل';
      case 'canceled':
        return 'ملغى';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final muted = mutedColor(context);
    final cats = state.categories.where((c) => c.id != 'cat_all').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المحتوى', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              await state.refreshCatalog();
              await _loadJobs();
              if (mounted) showToast(context, 'تم تحديث المحتوى');
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text('الاهتمامات - القنوات - الفيديوهات',
              style: TextStyle(fontSize: 13, color: muted)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _addCategory,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('اهتمام جديد'),
              ),
              OutlinedButton.icon(
                onPressed: () => _openChannelDialog(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('قناة جديدة'),
              ),
              ElevatedButton.icon(
                onPressed: () => _openVideoDialog(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('إضافة / رفع فيديو'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('تنزيل فيديو من يوتيوب إلى المكتبة المحلية',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ),
                      Text('يتطلب yt-dlp', style: TextStyle(fontSize: 11, color: muted)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _ytUrl,
                    keyboardType: TextInputType.url,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      hintText: 'الصق رابط فيديو يوتيوب',
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _inspecting ? null : _inspectYoutube,
                    child: _inspecting
                        ? const SizedBox(
                            width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('فحص الرابط'),
                  ),
                  if (_jobs.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ..._jobs.map((job) {
                      final status = (job['status'] ?? '').toString();
                      final title = (job['title'] ?? 'فيديو').toString();
                      final progressRaw = job['progress'];
                      double progress = 0;
                      if (progressRaw is num) {
                        progress = progressRaw > 1 ? progressRaw / 100 : progressRaw.toDouble();
                      }
                      progress = progress.clamp(0, 1).toDouble();
                      final canCancel = status == 'queued' || status == 'downloading';
                      return Card(
                        margin: const EdgeInsets.only(top: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(title,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold, fontSize: 12),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                  if (canCancel)
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'إلغاء',
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () => _cancelJob((job['id'] ?? '').toString()),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: status == 'done' ? 1 : progress,
                                  minHeight: 6,
                                  backgroundColor: chipColor(context),
                                  color: status == 'error'
                                      ? AppTheme.danger
                                      : status == 'done'
                                          ? AppTheme.green
                                          : AppTheme.red,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(_statusLabel(status),
                                      style: TextStyle(fontSize: 11, color: muted)),
                                  const Spacer(),
                                  if ((job['error'] ?? '').toString().isNotEmpty)
                                    Flexible(
                                      child: Text(
                                        job['error'].toString(),
                                        style: const TextStyle(
                                            fontSize: 11, color: AppTheme.danger),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (cats.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text('لا توجد اهتمامات بعد.', style: TextStyle(color: muted)),
            )
          else
            ...cats.map((cat) {
              final chans = state.channels.where((c) => c.categoryId == cat.id).toList();
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  title: Row(
                    children: [
                      Expanded(
                        child: Text('${cat.name} (${chans.length} قناة)',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        tooltip: 'حذف الاهتمام',
                        icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
                        onPressed: () => _deleteCategory(cat.id),
                      ),
                    ],
                  ),
                  children: [
                    if (chans.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text('لا توجد قنوات ضمن هذا الاهتمام بعد.',
                            style: TextStyle(fontSize: 12, color: muted)),
                      )
                    else
                      ...chans.map((ch) {
                        final vids =
                            state.videos.where((v) => v.channelId == ch.id).toList();
                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor(context)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(ch.name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold, fontSize: 14)),
                                        Text(
                                          '${ch.handle ?? ''} (${vids.length} فيديو)',
                                          style: TextStyle(fontSize: 11, color: muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'تعديل القناة',
                                    icon: const Icon(Icons.edit_outlined, size: 18),
                                    onPressed: () => _openChannelDialog(ch),
                                  ),
                                  IconButton(
                                    tooltip: 'حذف القناة',
                                    icon: const Icon(Icons.delete_outline,
                                        size: 18, color: AppTheme.danger),
                                    onPressed: () => _deleteChannel(ch),
                                  ),
                                ],
                              ),
                              if (vids.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Text('لا توجد فيديوهات في هذه القناة بعد.',
                                      style: TextStyle(fontSize: 12, color: muted)),
                                )
                              else
                                ...vids.map((v) => Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          GestureDetector(
                                            onTap: () {
                                              state.playVideo(v);
                                              Navigator.of(context).push(MaterialPageRoute(
                                                builder: (_) =>
                                                    WatchScreen(videoId: v.id),
                                              ));
                                            },
                                            child: SizedBox(
                                              width: 96,
                                              height: 54,
                                              child: VideoThumbnail(video: v, height: 54),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(v.title,
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w600),
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis),
                                                Text(
                                                  '${state.formatDateTime(v.createdAt)} · ${v.viewsCount} مشاهدة',
                                                  style: TextStyle(
                                                      fontSize: 10, color: muted),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                visualDensity: VisualDensity.compact,
                                                tooltip: 'تعديل الفيديو',
                                                icon: const Icon(Icons.edit_outlined, size: 18),
                                                onPressed: () => _openVideoDialog(v),
                                              ),
                                              IconButton(
                                                visualDensity: VisualDensity.compact,
                                                tooltip: 'حذف الفيديو',
                                                icon: const Icon(Icons.delete_outline,
                                                    size: 18, color: AppTheme.danger),
                                                onPressed: () => _deleteVideo(v),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    )),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              );
            }),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _ChannelDialog extends StatefulWidget {
  final Channel? existing;
  final List<InterestCategory> categories;

  const _ChannelDialog({this.existing, required this.categories});

  @override
  State<_ChannelDialog> createState() => _ChannelDialogState();
}

class _ChannelDialogState extends State<_ChannelDialog> {
  late final TextEditingController _name;
  late final TextEditingController _handle;
  late final TextEditingController _desc;
  late String _categoryId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.name ?? '');
    _handle = TextEditingController(text: widget.existing?.handle ?? '');
    _desc = TextEditingController(text: widget.existing?.description ?? '');
    _categoryId = widget.existing?.categoryId ?? widget.categories.first.id;
    if (!widget.categories.any((c) => c.id == _categoryId)) {
      _categoryId = widget.categories.first.id;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'اسم القناة مطلوب');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      if (widget.existing != null) {
        await state.updateChannel(
          widget.existing!.id,
          categoryId: _categoryId,
          name: _name.text,
          handle: _handle.text,
          description: _desc.text,
        );
      } else {
        await state.createChannel(
          categoryId: _categoryId,
          name: _name.text,
          handle: _handle.text,
          description: _desc.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'إضافة قناة جديدة' : 'تعديل إعدادات القناة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              value: _categoryId,
              decoration: const InputDecoration(labelText: 'الاهتمام'),
              onChanged: (v) => setState(() => _categoryId = v ?? _categoryId),
              items: widget.categories
                  .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                  .toList(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'اسم القناة',
                hintText: 'مثال: قناة بايثون بالعربي',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _handle,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(
                labelText: 'المعرّف',
                hintText: '@python_ar',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'وصف القناة'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('حفظ القناة'),
        ),
      ],
    );
  }
}

class _VideoDialog extends StatefulWidget {
  final Video? existing;
  final List<Channel> channels;

  const _VideoDialog({this.existing, required this.channels});

  @override
  State<_VideoDialog> createState() => _VideoDialogState();
}

class _VideoDialogState extends State<_VideoDialog> {
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late String _channelId;
  String _visibility = 'all';
  String? _videoPath;
  String? _thumbPath;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    _channelId = e?.channelId ?? widget.channels.first.id;
    if (!widget.channels.any((c) => c.id == _channelId)) {
      _channelId = widget.channels.first.id;
    }
    _visibility = e?.visibility == 'no_guests' ? 'no_guests' : 'all';
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    try {
      final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (file != null && mounted) setState(() => _videoPath = file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'تعذر اختيار الفيديو: $e');
    }
  }

  Future<void> _pickThumb() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file != null && mounted) setState(() => _thumbPath = file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'تعذر اختيار الصورة: $e');
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'عنوان الفيديو مطلوب');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      if (widget.existing != null) {
        await state.updateVideo(
          widget.existing!.id,
          channelId: _channelId,
          title: _title.text,
          description: _desc.text,
          visibility: _visibility,
          videoFilePath: _videoPath,
          thumbnailFilePath: _thumbPath,
        );
      } else {
        await state.createVideo(
          channelId: _channelId,
          title: _title.text,
          description: _desc.text,
          visibility: _visibility,
          videoFilePath: _videoPath,
          thumbnailFilePath: _thumbPath,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = mutedColor(context);
    final fileName = _videoPath == null ? null : _videoPath!.split('/').last;
    final thumbName = _thumbPath == null ? null : _thumbPath!.split('/').last;
    return AlertDialog(
      title: Text(widget.existing == null ? 'إضافة / رفع فيديو جديد' : 'تعديل الفيديو'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              value: _channelId,
              decoration: const InputDecoration(labelText: 'القناة'),
              onChanged: (v) => setState(() => _channelId = v ?? _channelId),
              items: widget.channels
                  .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                  .toList(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'عنوان الفيديو'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'وصف الفيديو'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _visibility,
              decoration: const InputDecoration(labelText: 'الظهور'),
              onChanged: (v) => setState(() => _visibility = v ?? 'all'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('للكل (الافتراضي)')),
                DropdownMenuItem(value: 'no_guests', child: Text('للكل عدا الضيوف')),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _saving ? null : _pickVideo,
              icon: const Icon(Icons.video_file_outlined, size: 18),
              label: Text(fileName == null ? 'اختيار ملف الفيديو (اختياري)' : 'الفيديو: $fileName',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: _saving ? null : _pickThumb,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(thumbName == null ? 'اختيار صورة مصغّرة (اختياري)' : 'الصورة: $thumbName',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            if (_saving)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _videoPath != null ? 'جاري رفع الفيديو...' : 'جاري الحفظ...',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('حفظ الفيديو'),
        ),
      ],
    );
  }
}

class _YtDialog extends StatefulWidget {
  final Map<String, dynamic> info;
  final String sourceUrl;

  const _YtDialog({required this.info, required this.sourceUrl});

  @override
  State<_YtDialog> createState() => _YtDialogState();
}

class _YtDialogState extends State<_YtDialog> {
  late final TextEditingController _title;
  late final TextEditingController _desc;
  String _channelId = '';
  String _categoryId = '';
  String _visibility = 'all';
  String _quality = 'best';

  List<Map<String, String>> get _qualities {
    final raw = widget.info['qualities'];
    if (raw is List && raw.isNotEmpty) {
      final list = <Map<String, String>>[];
      for (final q in raw) {
        if (q is Map) {
          list.add({
            'value': (q['value'] ?? 'best').toString(),
            'label': (q['label'] ?? q['value'] ?? 'أقصى جودة').toString(),
          });
        }
      }
      if (list.isNotEmpty) return list;
    }
    return const [
      {'value': 'best', 'label': 'أقصى جودة متاحة (افتراضي)'}
    ];
  }

  @override
  void initState() {
    super.initState();
    final info = widget.info;
    _title = TextEditingController(text: (info['title'] ?? '').toString());
    _desc = TextEditingController(text: (info['description'] ?? '').toString());
    final matched = (info['matched_channel_id'] ?? '').toString();
    if (matched.isNotEmpty) _channelId = matched;
    final suggested = (info['suggested_category_id'] ?? '').toString();
    _categoryId = suggested;
    final qs = _qualities;
    _quality = qs.first['value'] ?? 'best';
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final info = widget.info;
    final cats = state.categories.where((c) => c.id != 'cat_all').toList();
    final selectedCatId = cats.any((c) => c.id == _categoryId)
        ? _categoryId
        : (cats.isNotEmpty ? cats.first.id : null);
    final channelLabel =
        (info['matched_channel_name'] ?? info['channel_name'] ?? 'قناة يوتيوب').toString();
    final thumb = (info['thumbnail'] ?? '').toString();
    final muted = mutedColor(context);

    return AlertDialog(
      title: const Text('تأكيد بيانات الفيديو'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (thumb.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AppNetworkImage(thumb, height: 120, width: double.infinity),
              ),
            const SizedBox(height: 8),
            Text(
              matchedChannelText(info),
              style: TextStyle(fontSize: 11, color: muted),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'العنوان'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'الوصف'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _channelId,
              decoration: const InputDecoration(labelText: 'القناة'),
              onChanged: (v) => setState(() => _channelId = v ?? ''),
              items: [
                DropdownMenuItem(value: '', child: Text('تلقائي ($channelLabel)')),
                ...state.channels.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: selectedCatId,
              decoration: const InputDecoration(labelText: 'الاهتمام'),
              onChanged: (v) => setState(() => _categoryId = v ?? _categoryId),
              items: cats
                  .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                  .toList(),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _visibility,
              decoration: const InputDecoration(labelText: 'الظهور'),
              onChanged: (v) => setState(() => _visibility = v ?? 'all'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('للكل (الافتراضي)')),
                DropdownMenuItem(value: 'no_guests', child: Text('للكل عدا الضيوف')),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _quality,
              decoration: const InputDecoration(labelText: 'الجودة'),
              onChanged: (v) => setState(() => _quality = v ?? 'best'),
              items: _qualities
                  .map((q) => DropdownMenuItem(value: q['value'], child: Text(q['label'] ?? '')))
                  .toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: () {
            final url = (info['url'] ?? widget.sourceUrl).toString();
            Navigator.of(context).pop({
              'url': url,
              'title': _title.text.trim(),
              'description': _desc.text.trim(),
              'channel_id': _channelId,
              'channel_name': (info['channel_name'] ?? '').toString(),
              'category_id': selectedCatId ?? '',
              'thumbnail': (info['thumbnail'] ?? '').toString(),
              'visibility': _visibility,
              'quality': _quality,
            });
          },
          child: const Text('حفظ وبدء التنزيل'),
        ),
      ],
    );
  }

  String matchedChannelText(Map<String, dynamic> info) {
    if ((info['matched_channel_id'] ?? '').toString().isNotEmpty) {
      return 'تم العثور على القناة المحلية: ${info['matched_channel_name']} (سيُضاف تحتها تلقائياً)';
    }
    return 'قناة يوتيوب: ${info['channel_name'] ?? 'غير معروفة'} (سيتم إنشاؤها تلقائياً إن لم تختر قناة)';
  }
}
