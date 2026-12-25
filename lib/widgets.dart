import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'models.dart';
import 'theme.dart';

void showToast(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(message),
    duration: const Duration(seconds: 3),
    backgroundColor: error ? const Color(0xFFB91C1C) : AppTheme.red,
  ));
}

Future<bool> showConfirmDialog(
  BuildContext context,
  String message, {
  String yesLabel = 'نعم، حذف',
  String noLabel = 'إلغاء',
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(destructive ? 'تأكيد الحذف' : 'تأكيد'),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(noLabel),
        ),
        ElevatedButton(
          style: destructive
              ? ElevatedButton.styleFrom(backgroundColor: const Color(0xFFB91C1C))
              : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(yesLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

class CustomChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback? onTap;
  final Color? activeColor;

  const CustomChip({
    super.key,
    required this.label,
    this.active = false,
    this.onTap,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkMode(context);
    final accent = activeColor ?? AppTheme.red;
    final bg = active ? accent : chipColor(context);
    final fg = active ? Colors.white : (dark ? AppTheme.textDark : AppTheme.textLight);
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: borderColor(context)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class AppNetworkImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;

  const AppNetworkImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) {
      return Container(
        width: width,
        height: height,
        color: chipColor(context),
        alignment: Alignment.center,
        child: Icon(Icons.image_not_supported_outlined, color: mutedColor(context)),
      );
    }
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => Container(
        width: width,
        height: height,
        color: chipColor(context),
        alignment: Alignment.center,
        child: Icon(Icons.broken_image_outlined, color: mutedColor(context)),
      ),
    );
  }
}

class VideoThumbnail extends StatelessWidget {
  final Video video;
  final double? height;
  final BorderRadius borderRadius;

  const VideoThumbnail({
    super.key,
    required this.video,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final url = state.resolveUrl(video.thumbnailUrl);
    final stack = Stack(
      fit: StackFit.expand,
      children: [
        if (url.isNotEmpty)
          AppNetworkImage(url)
        else
          Container(
            color: chipColor(context),
            alignment: Alignment.center,
            child: const Icon(Icons.play_circle_fill, color: AppTheme.red, size: 44),
          ),
        if (video.durationSeconds > 0)
          Positioned(
            bottom: 6,
            right: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.82),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                state.formatDuration(video.durationSeconds),
                style: const TextStyle(
                    color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ),
      ],
    );
    return ClipRRect(
      borderRadius: borderRadius,
      child: height == null
          ? stack
          : SizedBox(height: height, width: double.infinity, child: stack),
    );
  }
}

class VideoCard extends StatelessWidget {
  final Video video;
  final VoidCallback onTap;

  const VideoCard({super.key, required this.video, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final muted = mutedColor(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: VideoThumbnail(video: video, height: double.infinity),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: chipColor(context),
                child: Text(
                  (video.channelName ?? 'ق').isNotEmpty ? video.channelName![0] : 'ق',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600, height: 1.35),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${video.channelName ?? ''} - ${state.formatViews(video.viewsCount)}',
                      style: TextStyle(fontSize: 11, color: muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ChannelCard extends StatelessWidget {
  final Channel channel;
  final VoidCallback onTap;

  const ChannelCard({super.key, required this.channel, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    String catName = '';
    for (final c in state.categories) {
      if (c.id == channel.categoryId) {
        catName = c.name;
        break;
      }
    }
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppTheme.red,
                    child: Text(
                      channel.name.isNotEmpty ? channel.name[0] : 'ق',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      channel.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (catName.isNotEmpty)
                Text(catName,
                    style: TextStyle(fontSize: 11, color: mutedColor(context))),
              const SizedBox(height: 2),
              Text(
                channel.description ?? '',
                style: TextStyle(fontSize: 12, color: mutedColor(context)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String message;
  const EmptyState({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: mutedColor(context), fontSize: 14),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  const SectionTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }
}
