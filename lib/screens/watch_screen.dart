import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class WatchScreen extends StatefulWidget {
  final String videoId;

  const WatchScreen({super.key, required this.videoId});

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  static const MethodChannel _pipChannel = MethodChannel('com.mahmoud.hometube/pip');

  VideoPlayerController? _controller;
  ChewieController? _chewie;
  bool _expanded = false;
  bool _busy = false;
  bool _inPip = false;
  bool _pipSupported = false;

  @override
  void initState() {
    super.initState();
    _pipChannel.setMethodCallHandler((call) async {
      if (call.method == 'pipModeChanged' && mounted) {
        setState(() => _inPip = call.arguments == true);
      }
    });
    _pipChannel.invokeMethod<bool>('isPipSupported').then((value) {
      if (mounted) setState(() => _pipSupported = value == true);
    }).catchError((_) {});
    final state = context.read<AppState>();
    final video = state.findVideo(widget.videoId);
    if (video != null) {
      _initPlayer(video);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) state.playVideo(video);
      });
    }
  }

  void _initPlayer(Video video) {
    final state = context.read<AppState>();
    final url = state.live ? state.resolveUrl(video.hlsUrl ?? video.streamUrl) : '';
    if (url.isEmpty) return;
    final parsed = Uri.tryParse(url);
    if (parsed == null) return;
    _controller = VideoPlayerController.networkUrl(parsed);
    _chewie = ChewieController(
      videoPlayerController: _controller!,
      autoPlay: true,
      looping: false,
      aspectRatio: 16 / 9,
      showControls: true,
      materialProgressColors: ChewieProgressColors(
        playedColor: AppTheme.red,
        handleColor: AppTheme.red,
        backgroundColor: AppTheme.borderDark,
        bufferedColor: AppTheme.mutedDark,
      ),
      placeholder: Container(color: Colors.black),
      autoInitialize: true,
    );
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _enterPip() async {
    if (!_pipSupported) {
      showToast(context, 'ميزة تشغيل الفيديو في نافذة صغيرة (PiP) غير مدعومة على هذا الجهاز',
          error: true);
      return;
    }
    try {
      final ratio = _controller?.value.aspectRatio ?? (16 / 9);
      final ok = await _pipChannel.invokeMethod<bool>(
        'enterPip',
        {'aspectRatio': ratio > 0 ? ratio : 16 / 9},
      );
      if (ok != true && mounted) {
        showToast(context, 'تعذر تشغيل النافذة الصغيرة', error: true);
      }
    } catch (_) {
      if (mounted) showToast(context, 'تعذر تشغيل النافذة الصغيرة', error: true);
    }
  }

  Future<void> _like(AppState state, Video video) async {
    try {
      await state.toggleLike(video.id);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _dislike(AppState state, Video video) async {
    try {
      await state.toggleDislike(video.id);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _share(AppState state, Video video) async {
    try {
      final link = state.resolveUrl(video.hlsUrl ?? video.streamUrl);
      final text = link.isEmpty ? video.title : '${video.title}\n$link';
      await Share.share(text);
    } catch (_) {
      if (mounted) showToast(context, 'تعذر المشاركة', error: true);
    }
  }

  Future<void> _openPlaylistPicker(AppState state, Video video) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await state.loadPlaylists();
      if (!mounted) return;
      if (state.playlists.isEmpty) {
        showToast(context, 'لا توجد قوائم تشغيل بعد');
        return;
      }
      if (state.playlists.length == 1) {
        final pl = state.playlists.first;
        if (pl.videoIds.contains(video.id)) {
          showToast(context, 'الفيديو محفوظ مسبقاً في: ${pl.title}');
        } else {
          await state.addToPlaylist(pl.id, video.id);
          if (mounted) showToast(context, 'تمت الإضافة إلى قائمة: ${pl.title}');
        }
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) {
          return StatefulBuilder(
            builder: (ctx, setSheetState) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('حفظ الفيديو في قائمة تشغيل',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          children: state.playlists.map((pl) {
                            final checked = pl.videoIds.contains(video.id);
                            return CheckboxListTile(
                              value: checked,
                              title: Text(pl.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${pl.videoIds.length} فيديو'),
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (value) async {
                                try {
                                  if (value == true) {
                                    await state.addToPlaylist(pl.id, video.id);
                                  } else {
                                    await state.removeFromPlaylist(pl.id, video.id);
                                  }
                                } catch (e) {
                                  if (mounted) showToast(context, e.toString(), error: true);
                                }
                                setSheetState(() {});
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openSuggested(Video v) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => WatchScreen(videoId: v.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final video = state.findVideo(widget.videoId);
    if (video == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('مشاهدة')),
        body: const EmptyState(message: 'الفيديو غير متوفر حالياً.'),
      );
    }
    final muted = mutedColor(context);
    final suggestions = state.videos.where((v) => v.id != video.id).toList();

    if (_inPip && _chewie != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: AspectRatio(
            aspectRatio: _controller?.value.aspectRatio ?? 16 / 9,
            child: Chewie(controller: _chewie!),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(video.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_pipSupported && _chewie != null)
            IconButton(
              tooltip: 'تشغيل في نافذة صغيرة (PiP)',
              icon: const Icon(Icons.picture_in_picture_alt),
              onPressed: _enterPip,
            ),
        ],
      ),
      body: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _chewie != null
                ? Container(color: Colors.black, child: Chewie(controller: _chewie!))
                : Container(
                    color: Colors.black,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.play_circle_fill, color: AppTheme.red, size: 56),
                        const SizedBox(height: 10),
                        Text(
                          video.title,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(video.title,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(
                    '${state.formatViews(video.viewsCount)} · تاريخ النشر: ${state.formatDateTime(video.createdAt)}',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: chipColor(context),
                        child: Text(video.channelName?.isNotEmpty == true
                            ? video.channelName![0]
                            : 'ق'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(video.channelName ?? '',
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text(video.categoryName ?? '',
                                style: TextStyle(fontSize: 12, color: muted)),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          IconButton(
                            tooltip: 'إعجاب',
                            icon: Icon(
                              video.isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                              color: video.isLiked ? AppTheme.blueSoft : null,
                            ),
                            onPressed: () => _like(state, video),
                          ),
                          Text('${video.likesCount}', style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                      Column(
                        children: [
                          IconButton(
                            tooltip: 'عدم إعجاب',
                            icon: Icon(
                              video.isDisliked ? Icons.thumb_down : Icons.thumb_down_outlined,
                              color: video.isDisliked ? AppTheme.danger : null,
                            ),
                            onPressed: () => _dislike(state, video),
                          ),
                          Text('${video.dislikesCount}', style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _busy ? null : () => _openPlaylistPicker(state, video),
                          icon: const Icon(Icons.playlist_add, size: 18),
                          label: const Text('حفظ'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => _share(state, video),
                        icon: const Icon(Icons.share, size: 18),
                        label: const Text('مشاركة'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _expanded = !_expanded),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              video.description?.trim().isNotEmpty == true
                                  ? video.description!
                                  : 'لا يوجد وصف لهذا الفيديو.',
                              style: const TextStyle(fontSize: 13, height: 1.5),
                              maxLines: _expanded ? null : 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _expanded ? 'عرض أقل' : 'عرض المزيد',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('الفيديوهات المقترحة',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (suggestions.isEmpty)
                    Text('لا توجد فيديوهات أخرى.', style: TextStyle(color: muted))
                  else
                    ...suggestions.map((v) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _openSuggested(v),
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
                                      Text(v.title,
                                          style: const TextStyle(
                                              fontSize: 13, fontWeight: FontWeight.w600),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 3),
                                      Text(v.channelName ?? '',
                                          style: TextStyle(fontSize: 11, color: muted),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      Text(state.formatViews(v.viewsCount),
                                          style: TextStyle(fontSize: 11, color: muted)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
