int _toInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  return 0;
}

bool _toBool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return false;
}

class InterestCategory {
  final String id;
  final String name;
  const InterestCategory({required this.id, required this.name});

  factory InterestCategory.fromJson(Map<String, dynamic> j) => InterestCategory(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

class Channel {
  final String id;
  final String categoryId;
  final String name;
  final String? handle;
  final String? description;
  final String? avatarUrl;

  const Channel({
    required this.id,
    required this.categoryId,
    required this.name,
    this.handle,
    this.description,
    this.avatarUrl,
  });

  factory Channel.fromJson(Map<String, dynamic> j) => Channel(
        id: (j['id'] ?? '').toString(),
        categoryId: (j['category_id'] ?? j['categoryId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        handle: j['handle']?.toString(),
        description: j['description']?.toString(),
        avatarUrl: (j['avatar_url'] ?? j['avatarUrl'])?.toString(),
      );
}

class Video {
  final String id;
  final String title;
  final String? description;
  final String channelId;
  final String? channelName;
  final String? categoryId;
  final String? categoryName;
  final String? thumbnailUrl;
  final String? streamUrl;
  final String? hlsUrl;
  final int durationSeconds;
  int viewsCount;
  int likesCount;
  int dislikesCount;
  bool isLiked;
  bool isDisliked;
  final String? createdAt;
  final String? visibility;

  Video({
    required this.id,
    required this.title,
    this.description,
    required this.channelId,
    this.channelName,
    this.categoryId,
    this.categoryName,
    this.thumbnailUrl,
    this.streamUrl,
    this.hlsUrl,
    this.durationSeconds = 0,
    this.viewsCount = 0,
    this.likesCount = 0,
    this.dislikesCount = 0,
    this.isLiked = false,
    this.isDisliked = false,
    this.createdAt,
    this.visibility,
  });

  factory Video.fromJson(Map<String, dynamic> j) => Video(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        description: j['description']?.toString(),
        channelId: (j['channel_id'] ?? j['channelId'] ?? '').toString(),
        channelName: (j['channel_name'] ?? j['channelName'])?.toString(),
        categoryId: (j['category_id'] ?? j['categoryId'])?.toString(),
        categoryName: (j['category_name'] ?? j['categoryName'])?.toString(),
        thumbnailUrl: (j['thumbnail_url'] ?? j['thumbnailUrl'])?.toString(),
        streamUrl: (j['stream_url'] ?? j['streamUrl'])?.toString(),
        hlsUrl: (j['hls_url'] ?? j['hlsUrl'])?.toString(),
        durationSeconds: _toInt(j['duration_seconds'] ?? j['durationSeconds']),
        viewsCount: _toInt(j['views_count'] ?? j['viewsCount']),
        likesCount: _toInt(j['likes_count'] ?? j['likesCount']),
        dislikesCount: _toInt(j['dislikes_count'] ?? j['dislikesCount']),
        isLiked: _toBool(j['is_liked'] ?? j['isLiked']),
        isDisliked: _toBool(j['is_disliked'] ?? j['isDisliked']),
        createdAt: j['created_at']?.toString(),
        visibility: j['visibility']?.toString(),
      );

  Video copyWith({String? channelName, String? categoryName, String? thumbnailUrl}) {
    return Video(
      id: id,
      title: title,
      description: description,
      channelId: channelId,
      channelName: channelName ?? this.channelName,
      categoryId: categoryId,
      categoryName: categoryName ?? this.categoryName,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      streamUrl: streamUrl,
      hlsUrl: hlsUrl,
      durationSeconds: durationSeconds,
      viewsCount: viewsCount,
      likesCount: likesCount,
      dislikesCount: dislikesCount,
      isLiked: isLiked,
      isDisliked: isDisliked,
      createdAt: createdAt,
      visibility: visibility,
    );
  }
}

class AppUser {
  final String id;
  final String username;
  final String displayName;
  final String role;
  String? pairCode;

  AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    this.pairCode,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: (j['id'] ?? '').toString(),
        username: (j['username'] ?? '').toString(),
        displayName: (j['display_name'] ?? j['displayName'] ?? j['username'] ?? '').toString(),
        role: (j['role'] ?? 'user').toString(),
        pairCode: (j['active_pair_code'] ?? j['pairCode'])?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'display_name': displayName,
        'role': role,
        'active_pair_code': pairCode,
      };

  bool get isAdmin => role == 'admin';
  bool get isParent => role == 'parent';
  bool get isAdminOrParent => role == 'admin' || role == 'parent';
}

class Playlist {
  String id;
  String title;
  List<String> videoIds;

  Playlist({required this.id, required this.title, List<String>? videoIds})
      : videoIds = videoIds ?? [];

  factory Playlist.fromJson(Map<String, dynamic> j) {
    final rawIds = j['video_ids'];
    return Playlist(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? 'قائمة').toString(),
      videoIds: rawIds is List ? rawIds.map((e) => e.toString()).toList() : [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'video_ids': videoIds,
      };
}

class GuestLog {
  final String ip;
  final String loggedInAt;
  GuestLog({required this.ip, required this.loggedInAt});
  factory GuestLog.fromJson(Map<String, dynamic> j) => GuestLog(
        ip: (j['ip'] ?? '-').toString(),
        loggedInAt: (j['logged_in_at'] ?? '').toString(),
      );
}
