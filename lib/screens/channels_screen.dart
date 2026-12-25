import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'watch_screen.dart';

class ChannelsScreen extends StatelessWidget {
  const ChannelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('القنوات', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: state.channels.isEmpty
          ? const EmptyState(message: 'لا توجد قنوات متاحة بعد.')
          : GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.05,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: state.channels.length,
              itemBuilder: (_, i) => ChannelCard(
                channel: state.channels[i],
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChannelDetailScreen(channel: state.channels[i]),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class ChannelDetailScreen extends StatelessWidget {
  final Channel channel;

  const ChannelDetailScreen({super.key, required this.channel});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    Channel current = channel;
    for (final c in state.channels) {
      if (c.id == channel.id) {
        current = c;
        break;
      }
    }
    final vids = state.videos.where((v) => v.channelId == current.id).toList();
    final muted = mutedColor(context);
    return Scaffold(
      appBar: AppBar(title: Text(current.name)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppTheme.red,
                    child: Text(
                      current.name.isNotEmpty ? current.name[0] : 'ق',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(current.name,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                        if ((current.handle ?? '').isNotEmpty)
                          Text(current.handle!,
                              style: TextStyle(fontSize: 12, color: muted)),
                        const SizedBox(height: 4),
                        Text(current.description ?? '',
                            style: TextStyle(fontSize: 13, color: muted)),
                        const SizedBox(height: 6),
                        Text('${vids.length} فيديو',
                            style: TextStyle(fontSize: 12, color: muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (vids.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(message: 'لا توجد فيديوهات في هذه القناة بعد.'),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.82,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 14,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final v = vids[i];
                    return VideoCard(
                      video: v,
                      onTap: () {
                        state.playVideo(v);
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => WatchScreen(videoId: v.id)),
                        );
                      },
                    );
                  },
                  childCount: vids.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
