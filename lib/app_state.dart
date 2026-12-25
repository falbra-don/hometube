import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'api_service.dart';
import 'models.dart';
import 'storage_service.dart';

T? _first<T>(Iterable<T> items) {
  for (final item in items) {
    return item;
  }
  return null;
}

class AppState extends ChangeNotifier {
  static const _kServer = 'ht_server';
  static const _kToken = 'ht_token';
  static const _kUser = 'ht_user';
  static const _kTheme = 'ht_theme';
  static const _kHistory = 'ht_history';
  static const _kPlaylists = 'ht_playlists';

  ApiService _api = ApiService(baseUrl: '');
  ApiService get api => _api;

  bool live = false;
  bool online = true;
  bool restoring = true;
  bool reconnecting = false;
  bool lightMode = false;
  bool historyEnabled = false;
  bool descExpanded = false;

  String serverUrl = '';
  String token = '';
  AppUser? user;

  List<Category> categories = [const Category(id: 'cat_all', name: 'الكل')];
  List<Channel> channels = [];
  List<Video> videos = [];
  List<AppUser> users = [];
  List<String> history = [];
  List<Playlist> playlists = [];

  String selectedCategory = 'cat_all';
  String searchQuery = '';
  String? currentVideoId;

  Timer? _reconnectTimer;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _disposed = false;

  bool get isAdmin => user?.isAdmin ?? false;
  bool get isAdminOrParent => user?.isAdminOrParent ?? false;

  Future<void> init() async {
    await StorageService.init();
    lightMode = StorageService.getString(_kTheme) == 'light';
    serverUrl = StorageService.getString(_kServer) ?? '';
    token = StorageService.getString(_kToken) ?? '';
    final rawUser = StorageService.getString(_kUser);
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map) {
          user = AppUser.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }
    final rawHistory = StorageService.getString(_kHistory);
    if (rawHistory != null && rawHistory.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawHistory);
        if (decoded is List) history = decoded.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    final rawPlaylists = StorageService.getString(_kPlaylists);
    if (rawPlaylists != null && rawPlaylists.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPlaylists);
        if (decoded is List) {
          playlists = decoded
              .whereType<Map>()
              .map((e) => Playlist.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      } catch (_) {}
    }
    ensureDefaultPlaylist();
    _initConnectivity();
    await tryRestoreSession();
  }

  void _initConnectivity() {
    try {
      Connectivity().checkConnectivity().then((res) {
        final isOn = !res.contains(ConnectivityResult.none);
        if (isOn != online) {
          online = isOn;
          notifyListeners();
        }
      }).catchError((_) {});
      _connSub = Connectivity().onConnectivityChanged.listen((res) {
        final isOn = !res.contains(ConnectivityResult.none);
        if (isOn != online) {
          online = isOn;
          notifyListeners();
          if (isOn && !live && reconnecting) tryRestoreSession(silent: true);
        }
      });
    } catch (_) {}
  }

  Future<void> _saveSession() async {
    await StorageService.setString(_kServer, serverUrl);
    await StorageService.setString(_kToken, token);
    if (user != null) {
      await StorageService.setString(_kUser, jsonEncode(user!.toJson()));
    }
  }

  Future<void> _clearSession() async {
    await StorageService.remove(_kServer);
    await StorageService.remove(_kToken);
    await StorageService.remove(_kUser);
  }

  void _startReconnect() {
    if (_reconnectTimer != null) return;
    _reconnectTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (live) {
        _stopReconnect();
        return;
      }
      tryRestoreSession(silent: true);
    });
  }

  void _stopReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  Future<void> tryRestoreSession({bool silent = false}) async {
    if (serverUrl.isEmpty || token.isEmpty) {
      restoring = false;
      notifyListeners();
      return;
    }
    if (!silent) {
      restoring = true;
      notifyListeners();
    }
    _api = ApiService(baseUrl: serverUrl, token: token);
    try {
      final me = await _api.get('/api/v1/auth/me', timeout: const Duration(seconds: 6));
      final u = me['user'] ?? me;
      if (u is Map) {
        user = AppUser.fromJson(Map<String, dynamic>.from(u));
      }
      live = true;
      reconnecting = false;
      restoring = false;
      _stopReconnect();
      await _saveSession();
      try {
        await loadAllData();
      } catch (_) {}
      await loadPlaylists();
      if (isAdminOrParent) {
        try {
          await loadUsers();
        } catch (_) {}
      }
      if (isAdmin) {
        try {
          await loadAdminSettings();
        } catch (_) {}
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _clearSession();
        token = '';
        user = null;
        live = false;
        reconnecting = false;
        _stopReconnect();
      } else {
        reconnecting = true;
        _startReconnect();
      }
    } catch (_) {
      reconnecting = true;
      _startReconnect();
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  Future<void> connect({
    required String url,
    required String mode,
    String username = '',
    String password = '',
    String code = '',
  }) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(normalized);
    if (normalized.isEmpty ||
        uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw ApiException('أدخل عنوان خادم صالح يبدأ بـ http:// أو https://');
    }
    final temp = ApiService(baseUrl: normalized);
    Map<String, dynamic> res;
    if (mode == 'creds') {
      if (username.trim().isEmpty || password.isEmpty) {
        throw ApiException('أدخل اسم المستخدم وكلمة المرور');
      }
      res = await temp.post('/api/v1/auth/login',
          body: {'username': username.trim(), 'password': password});
    } else if (mode == 'pair') {
      final c = code.trim().toUpperCase();
      if (c.isEmpty) throw ApiException('أدخل رمز الإقران');
      res = await temp.post('/api/v1/auth/pair', body: {'code': c});
    } else {
      final c = code.trim().toUpperCase();
      if (c.isEmpty) throw ApiException('أدخل رمز دخول الضيف');
      res = await temp.post('/api/v1/auth/guest', body: {'token': c});
    }
    final newToken = (res['token'] ?? '').toString();
    final userJson = res['user'];
    if (newToken.isEmpty || userJson is! Map) {
      throw ApiException('استجابة الخادم غير صالحة');
    }
    serverUrl = normalized;
    token = newToken;
    user = AppUser.fromJson(Map<String, dynamic>.from(userJson));
    _api = ApiService(baseUrl: normalized, token: token);
    live = true;
    reconnecting = false;
    restoring = false;
    _stopReconnect();
    await _saveSession();
    try {
      await loadAllData();
      await loadPlaylists();
      if (isAdminOrParent) {
        try {
          await loadUsers();
        } catch (_) {}
      }
      if (isAdmin) {
        try {
          await loadAdminSettings();
        } catch (_) {}
      }
    } catch (e) {
      live = false;
      token = '';
      user = null;
      _api = ApiService(baseUrl: normalized);
      await _clearSession();
      rethrow;
    }
    notifyListeners();
  }

  Future<void> logout() async {
    _stopReconnect();
    await _clearSession();
    live = false;
    token = '';
    user = null;
    categories = [const Category(id: 'cat_all', name: 'الكل')];
    channels = [];
    videos = [];
    users = [];
    selectedCategory = 'cat_all';
    searchQuery = '';
    currentVideoId = null;
    historyEnabled = false;
    reconnecting = false;
    notifyListeners();
  }

  Future<void> loadAllData() async {
    final results = await Future.wait([
      _api.get('/api/v1/categories'),
      _api.get('/api/v1/channels'),
      _api.get('/api/v1/recommendations/home'),
    ]);
    final rawCats = results[0]['items'];
    if (rawCats is List) {
      final list = rawCats
          .whereType<Map>()
          .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (!list.any((c) => c.id == 'cat_all')) {
        list.insert(0, const Category(id: 'cat_all', name: 'الكل'));
      }
      categories = list;
    }
    final rawChannels = results[1]['items'];
    if (rawChannels is List) {
      channels = rawChannels
          .whereType<Map>()
          .map((e) => Channel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    final rawVideos = results[2]['items'];
    if (rawVideos is List) {
      videos = rawVideos
          .whereType<Map>()
          .map((e) => Video.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    notifyListeners();
  }

  Future<void> refreshCatalog() async {
    if (!live) return;
    try {
      await loadAllData();
    } catch (_) {}
  }

  Future<void> loadPlaylists() async {
    if (!live || token.isEmpty) {
      ensureDefaultPlaylist();
      notifyListeners();
      return;
    }
    try {
      final res = await _api.get('/api/v1/playlists');
      final items = res['items'];
      if (items is List) {
        playlists = items
            .whereType<Map>()
            .map((e) => Playlist.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    ensureDefaultPlaylist();
    await _persistPlaylists();
    notifyListeners();
  }

  void ensureDefaultPlaylist() {
    final exists = playlists.any((p) => p.id == 'pl_watch_later' || p.title == 'المشاهدة لاحقاً');
    if (!exists) {
      playlists.insert(0, Playlist(id: 'pl_watch_later', title: 'المشاهدة لاحقاً'));
    }
  }

  Future<void> _persistPlaylists() async {
    await StorageService.setString(
        _kPlaylists, jsonEncode(playlists.map((p) => p.toJson()).toList()));
  }

  Future<void> _persistHistory() async {
    await StorageService.setString(_kHistory, jsonEncode(history));
  }

  Future<void> addToPlaylist(String playlistId, String videoId) async {
    final pl = _first(playlists.where((p) => p.id == playlistId));
    if (pl == null) return;
    if (live && token.isNotEmpty) {
      final res = await _api.post(
          '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/items',
          body: {'video_id': videoId});
      final ids = res['video_ids'];
      if (ids is List) {
        pl.videoIds = ids.map((e) => e.toString()).toList();
      } else if (!pl.videoIds.contains(videoId)) {
        pl.videoIds.add(videoId);
      }
    } else {
      if (!pl.videoIds.contains(videoId)) pl.videoIds.add(videoId);
    }
    await _persistPlaylists();
    notifyListeners();
  }

  Future<void> removeFromPlaylist(String playlistId, String videoId) async {
    final pl = _first(playlists.where((p) => p.id == playlistId));
    if (pl == null) return;
    if (live && token.isNotEmpty) {
      final res = await _api.delete(
          '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/items/${Uri.encodeComponent(videoId)}');
      final ids = res['video_ids'];
      if (ids is List) {
        pl.videoIds = ids.map((e) => e.toString()).toList();
      } else {
        pl.videoIds.remove(videoId);
      }
    } else {
      pl.videoIds.remove(videoId);
    }
    await _persistPlaylists();
    notifyListeners();
  }

  Future<void> renamePlaylist(String playlistId, String newTitle) async {
    final title = newTitle.trim();
    if (title.isEmpty) return;
    final pl = _first(playlists.where((p) => p.id == playlistId));
    if (pl == null) return;
    if (live && token.isNotEmpty) {
      final res = await _api.patch(
          '/api/v1/playlists/${Uri.encodeComponent(playlistId)}',
          body: {'title': title});
      pl.title = (res['title'] ?? title).toString();
    } else {
      pl.title = title;
    }
    await _persistPlaylists();
    notifyListeners();
  }

  Future<void> deletePlaylist(String playlistId) async {
    if (live && token.isNotEmpty) {
      await _api.delete('/api/v1/playlists/${Uri.encodeComponent(playlistId)}');
    }
    playlists.removeWhere((p) => p.id == playlistId);
    await _persistPlaylists();
    notifyListeners();
  }

  Future<Playlist> createPlaylist(String title) async {
    final clean = title.trim();
    if (clean.isEmpty) throw ApiException('أدخل اسماً للقائمة');
    Playlist created;
    if (live && token.isNotEmpty) {
      final res = await _api.post('/api/v1/playlists', body: {'title': clean});
      created = Playlist.fromJson(res);
      if (created.id.isEmpty) {
        created = Playlist(id: 'pl_${DateTime.now().millisecondsSinceEpoch}', title: clean);
      }
    } else {
      created = Playlist(id: 'pl_${DateTime.now().millisecondsSinceEpoch}', title: clean);
    }
    playlists.add(created);
    await _persistPlaylists();
    notifyListeners();
    return created;
  }

  Future<void> clearHistory() async {
    history = [];
    await _persistHistory();
    notifyListeners();
  }

  Future<void> playVideo(Video video) async {
    currentVideoId = video.id;
    descExpanded = false;
    video.viewsCount += 1;
    history.remove(video.id);
    history.insert(0, video.id);
    if (history.length > 20) history = history.sublist(0, 20);
    await _persistHistory();
    notifyListeners();
  }

  Video? findVideo(String? id) {
    if (id == null) return null;
    for (final v in videos) {
      if (v.id == id) return v;
    }
    return null;
  }

  Future<void> toggleLike(String videoId) async {
    final v = findVideo(videoId);
    if (v == null) return;
    if (live && token.isNotEmpty) {
      final res = await _api.post('/api/v1/videos/${Uri.encodeComponent(videoId)}/like');
      v.isLiked = (res['is_liked'] ?? v.isLiked) == true;
      v.isDisliked = (res['is_disliked'] ?? v.isDisliked) == true;
      if (res['likes_count'] != null) v.likesCount = _asInt(res['likes_count'], v.likesCount);
      if (res['dislikes_count'] != null) {
        v.dislikesCount = _asInt(res['dislikes_count'], v.dislikesCount);
      }
    } else if (v.isLiked) {
      v.isLiked = false;
      v.likesCount = v.likesCount > 0 ? v.likesCount - 1 : 0;
    } else {
      v.isLiked = true;
      v.likesCount += 1;
      if (v.isDisliked) {
        v.isDisliked = false;
        v.dislikesCount = v.dislikesCount > 0 ? v.dislikesCount - 1 : 0;
      }
    }
    notifyListeners();
  }

  Future<void> toggleDislike(String videoId) async {
    final v = findVideo(videoId);
    if (v == null) return;
    if (live && token.isNotEmpty) {
      final res = await _api.post('/api/v1/videos/${Uri.encodeComponent(videoId)}/dislike');
      v.isLiked = (res['is_liked'] ?? v.isLiked) == true;
      v.isDisliked = (res['is_disliked'] ?? v.isDisliked) == true;
      if (res['likes_count'] != null) v.likesCount = _asInt(res['likes_count'], v.likesCount);
      if (res['dislikes_count'] != null) {
        v.dislikesCount = _asInt(res['dislikes_count'], v.dislikesCount);
      }
    } else if (v.isDisliked) {
      v.isDisliked = false;
      v.dislikesCount = v.dislikesCount > 0 ? v.dislikesCount - 1 : 0;
    } else {
      v.isDisliked = true;
      v.dislikesCount += 1;
      if (v.isLiked) {
        v.isLiked = false;
        v.likesCount = v.likesCount > 0 ? v.likesCount - 1 : 0;
      }
    }
    notifyListeners();
  }

  static int _asInt(dynamic v, int fallback) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  // ===================== ADMIN: USERS =====================
  Future<void> loadUsers() async {
    if (!live) return;
    final res = await _api.get('/api/v1/admin/users');
    final items = res['items'];
    if (items is List) {
      users = items
          .whereType<Map>()
          .map((e) => AppUser.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    }
  }

  Future<void> saveUser({
    String? editId,
    required String displayName,
    required String username,
    required String role,
    String password = '',
    String currentPassword = '',
  }) async {
    final existing = editId == null ? null : _first(users.where((u) => u.id == editId));
    final editingAdmin = existing != null && existing.isAdmin;
    Map<String, dynamic> payload;
    if (editingAdmin) {
      payload = {'username': username.trim()};
      if (password.isNotEmpty) {
        if (currentPassword.isEmpty) {
          throw ApiException('يجب إدخال كلمة المرور الحالية لتغيير كلمة مرور المدير');
        }
        if (password.length < 4) {
          throw ApiException('كلمة المرور الجديدة يجب أن تكون 4 أحرف على الأقل');
        }
        payload['current_password'] = currentPassword;
        payload['password'] = password;
      }
    } else {
      payload = {
        'display_name': displayName.trim(),
        'username': username.trim(),
        'role': role,
      };
      if (password.isNotEmpty) payload['password'] = password;
      if (editId == null && password.length < 4) {
        throw ApiException('كلمة المرور يجب أن تكون 4 أحرف على الأقل');
      }
    }
    if (live) {
      if (editId != null) {
        final updated = await _api.put(
            '/api/v1/admin/users/${Uri.encodeComponent(editId)}',
            body: payload);
        final merged = {...existing!.toJson(), ...updated};
        final idx = users.indexWhere((u) => u.id == editId);
        if (idx != -1) users[idx] = AppUser.fromJson(merged);
      } else {
        final created = await _api.post('/api/v1/admin/users', body: payload);
        users.add(AppUser.fromJson(created));
      }
    } else {
      if (editId != null) {
        final idx = users.indexWhere((u) => u.id == editId);
        if (idx != -1) {
          final merged = {...users[idx].toJson(), ...payload};
          users[idx] = AppUser.fromJson(merged);
        }
      } else {
        users.add(AppUser.fromJson({
          'id': 'usr_${DateTime.now().millisecondsSinceEpoch}',
          'display_name': displayName.trim(),
          'username': username.trim(),
          'role': role,
          'active_pair_code': _randomPairCode(),
        }));
      }
    }
    notifyListeners();
  }

  Future<void> deleteUser(String userId) async {
    if (live) {
      await _api.delete('/api/v1/admin/users/${Uri.encodeComponent(userId)}');
    }
    users.removeWhere((u) => u.id == userId);
    notifyListeners();
  }

  Future<String> generatePairCode(String userId) async {
    if (!live) throw ApiException('يتطلب الاتصال بالخادم');
    final res = await _api.post('/api/v1/auth/pair-code',
        body: {'user_id': userId, 'ttl_minutes': 60});
    final code = (res['code'] ?? '').toString();
    final target = _first(users.where((u) => u.id == userId));
    if (target != null && code.isNotEmpty) {
      target.pairCode = code;
      notifyListeners();
    }
    return code;
  }

  String _randomPairCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final now = DateTime.now().microsecondsSinceEpoch;
    final buf = StringBuffer();
    var seed = now;
    for (var i = 0; i < 8; i++) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      buf.write(chars[seed % chars.length]);
    }
    return buf.toString();
  }

  Future<void> loadAdminSettings() async {
    if (!live || !isAdmin) return;
    try {
      final s = await _api.get('/api/v1/admin/settings');
      historyEnabled = s['history_enabled'] == true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setHistoryEnabled(bool enabled) async {
    final s = await _api.put('/api/v1/admin/settings',
        body: {'history_enabled': enabled});
    historyEnabled = s['history_enabled'] == true;
    notifyListeners();
  }

  Future<String> getGuestQr() async {
    final gc = await _api.get('/api/v1/admin/guest-qr');
    return (gc['token'] ?? '').toString();
  }

  Future<String> rotateGuestQr() async {
    final gc = await _api.post('/api/v1/admin/guest-qr/rotate');
    return (gc['token'] ?? '').toString();
  }

  Future<List<GuestLog>> loadGuestLogs() async {
    if (!live) return [];
    try {
      final d = await _api.get('/api/v1/admin/guest-logs');
      final items = d['items'];
      if (items is List) {
        return items
            .whereType<Map>()
            .map((e) => GuestLog.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  // ===================== ADMIN: CONTENT =====================
  Future<void> createCategory(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) throw ApiException('أدخل اسم الاهتمام');
    Map<String, dynamic> created;
    if (live) {
      created = await _api.post('/api/v1/categories', body: {'name': clean});
    } else {
      created = {'id': 'cat_${DateTime.now().millisecondsSinceEpoch}', 'name': clean};
    }
    categories.add(Category.fromJson(created));
    notifyListeners();
  }

  Future<void> deleteCategory(String id) async {
    if (live) await _api.delete('/api/v1/categories/${Uri.encodeComponent(id)}');
    categories.removeWhere((c) => c.id == id);
    notifyListeners();
  }

  Future<void> createChannel({
    required String categoryId,
    required String name,
    String handle = '',
    String description = '',
  }) async {
    final payload = {
      'category_id': categoryId,
      'name': name.trim(),
      'handle': handle.trim(),
      'description': description.trim(),
    };
    Map<String, dynamic> created;
    if (live) {
      created = await _api.post('/api/v1/channels', body: payload);
    } else {
      created = {'id': 'chn_${DateTime.now().millisecondsSinceEpoch}', ...payload};
    }
    channels.add(Channel.fromJson(created));
    notifyListeners();
  }

  Future<void> updateChannel(String id,
      {required String categoryId,
      required String name,
      String handle = '',
      String description = ''}) async {
    if (live) {
      await _api.put('/api/v1/channels/${Uri.encodeComponent(id)}', body: {
        'name': name.trim(),
        'handle': handle.trim(),
        'description': description.trim(),
        'category_id': categoryId,
      });
    }
    final idx = channels.indexWhere((c) => c.id == id);
    if (idx != -1) {
      channels[idx] = Channel(
        id: id,
        categoryId: categoryId,
        name: name.trim(),
        handle: handle.trim(),
        description: description.trim(),
        avatarUrl: channels[idx].avatarUrl,
      );
    }
    notifyListeners();
  }

  Future<void> deleteChannel(String id) async {
    if (live) await _api.delete('/api/v1/channels/${Uri.encodeComponent(id)}');
    channels.removeWhere((c) => c.id == id);
    notifyListeners();
  }

  Future<void> createVideo({
    required String channelId,
    required String title,
    String description = '',
    String visibility = 'all',
    String? videoFilePath,
    String? thumbnailFilePath,
  }) async {
    final ch = _first(channels.where((c) => c.id == channelId));
    final catId = ch?.categoryId ?? '';
    Map<String, dynamic> created;
    if (live && videoFilePath != null && videoFilePath.isNotEmpty) {
      created = await _api.multipart(
        '/api/v1/videos/upload',
        fields: {
          'title': title.trim(),
          'description': description.trim(),
          'channel_id': channelId,
          'category_id': catId,
          'visibility': visibility,
        },
        files: {
          'file': videoFilePath,
          if (thumbnailFilePath != null && thumbnailFilePath.isNotEmpty)
            'thumbnail': thumbnailFilePath,
        },
      );
      if (created['thumbnail_url'] != null) {
        created['thumbnail_url'] =
            '${created['thumbnail_url']}?t=${DateTime.now().millisecondsSinceEpoch}';
      }
    } else if (live) {
      created = await _api.post('/api/v1/videos', body: {
        'title': title.trim(),
        'description': description.trim(),
        'channel_id': channelId,
        'category_id': catId,
        'visibility': visibility,
      });
    } else {
      created = {
        'id': 'vid_${DateTime.now().millisecondsSinceEpoch}',
        'title': title.trim(),
        'description': description.trim(),
        'channel_id': channelId,
        'category_id': catId,
        'visibility': visibility,
        'duration_seconds': 0,
        'views_count': 0,
        'likes_count': 0,
        'dislikes_count': 0,
        'created_at': DateTime.now().toIso8601String(),
      };
    }
    final video = Video.fromJson({
      ...created,
      if (!created.containsKey('channel_name')) 'channel_name': ch?.name ?? '',
      if (!created.containsKey('category_name')) 'category_name': _categoryName(catId),
    });
    videos.insert(0, video);
    notifyListeners();
  }

  Future<void> updateVideo(
    String id, {
    required String channelId,
    required String title,
    String description = '',
    String visibility = 'all',
    String? videoFilePath,
    String? thumbnailFilePath,
  }) async {
    final ch = _first(channels.where((c) => c.id == channelId));
    final existing = findVideo(id);
    Map<String, dynamic> updated = {};
    if (live) {
      updated = await _api.put('/api/v1/videos/${Uri.encodeComponent(id)}', body: {
        'title': title.trim(),
        'description': description.trim(),
        'channel_id': channelId,
        if (ch != null) 'category_id': ch.categoryId,
        'visibility': visibility,
      });
      if ((videoFilePath != null && videoFilePath.isNotEmpty) ||
          (thumbnailFilePath != null && thumbnailFilePath.isNotEmpty)) {
        final files = <String, String>{};
        if (videoFilePath != null && videoFilePath.isNotEmpty) files['file'] = videoFilePath;
        if (thumbnailFilePath != null && thumbnailFilePath.isNotEmpty) {
          files['thumbnail'] = thumbnailFilePath;
        }
        try {
          final replaced = await _api.multipart(
              '/api/v1/videos/${Uri.encodeComponent(id)}/replace-file',
              files: files);
          updated = {...updated, ...replaced};
        } catch (_) {}
      }
    }
    final idx = videos.indexWhere((v) => v.id == id);
    if (idx != -1) {
      final merged = {
        ...videos[idx].toJsonForUpdate(),
        ...updated,
        'title': title.trim(),
        'description': description.trim(),
        'channel_id': channelId,
        'channel_name': ch?.name ?? videos[idx].channelName,
        'category_name': ch != null ? _categoryName(ch.categoryId) : videos[idx].categoryName,
        'visibility': visibility,
      };
      if (updated['thumbnail_url'] != null) {
        merged['thumbnail_url'] =
            '${updated['thumbnail_url']}?t=${DateTime.now().millisecondsSinceEpoch}';
      }
      videos[idx] = Video.fromJson(merged);
    }
    notifyListeners();
  }

  String _categoryName(String id) {
    for (final c in categories) {
      if (c.id == id) return c.name;
    }
    return '';
  }

  Future<void> deleteVideo(String id) async {
    if (live) await _api.delete('/api/v1/videos/${Uri.encodeComponent(id)}');
    videos.removeWhere((v) => v.id == id);
    for (final pl in playlists) {
      pl.videoIds.remove(id);
    }
    await _persistPlaylists();
    notifyListeners();
  }

  // ===================== ADMIN: YOUTUBE =====================
  Future<Map<String, dynamic>> inspectYouTube(String url) async {
    if (!live) throw ApiException('التنزيل من يوتيوب يتطلب الاتصال بالخادم');
    final clean = url.trim();
    if (clean.isEmpty) throw ApiException('أدخل رابط فيديو يوتيوب أولاً');
    return _api.post('/api/v1/admin/youtube/inspect',
        body: {'url': clean}, timeout: const Duration(seconds: 90));
  }

  Future<void> startYouTubeDownload(Map<String, dynamic> payload) async {
    await _api.post('/api/v1/admin/youtube/download',
        body: payload, timeout: const Duration(seconds: 30));
  }

  Future<List<Map<String, dynamic>>> loadYtJobs() async {
    if (!live) return [];
    try {
      final d = await _api.get('/api/v1/admin/youtube/jobs');
      final items = d['items'];
      if (items is List) {
        return items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> cancelYtJob(String id) async {
    await _api.post('/api/v1/admin/youtube/jobs/${Uri.encodeComponent(id)}/cancel',
        timeout: const Duration(seconds: 15));
  }

  // ===================== PARENT STATS =====================
  Future<Map<String, dynamic>> loadParentStats() async {
    return _api.get('/api/v1/parent/stats');
  }

  Future<Map<String, dynamic>> loadDetailedStats(String userId, String range) async {
    return _api.get('/api/v1/parent/stats/${Uri.encodeComponent(userId)}',
        query: {'range': range});
  }

  // ===================== FORMATTERS =====================
  String resolveUrl(String? path) {
    if (path == null) return '';
    final p = path.trim();
    if (p.isEmpty) return '';
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    if (p.contains('..')) return '';
    if (p.startsWith('/')) {
      return '${serverUrl.replaceAll(RegExp(r'/+$'), '')}$p';
    }
    return '${serverUrl.replaceAll(RegExp(r'/+$'), '')}/$p';
  }

  String formatDuration(int sec) {
    final total = sec.clamp(0, 86400).toInt();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    return h > 0
        ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '$m:${s.toString().padLeft(2, '0')}';
  }

  String formatHoursMins(num sec) {
    final total = sec.round().clamp(0, 1 << 30).toInt();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    if (h > 0) return '$h س $m د';
    return '$m د';
  }

  String formatViews(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M مشاهدة';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K مشاهدة';
    return '$v مشاهدة';
  }

  String formatDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return 'تاريخ غير محدد';
    try {
      final d = DateTime.parse(iso).toLocal();
      return DateFormat.yMMMd('ar').add_jm().format(d);
    } catch (_) {
      return 'تاريخ غير محدد';
    }
  }

  String normalizeArabic(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[\u0640\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp('[ىئ]'), 'ي')
        .replaceAll('ؤ', 'و')
        .trim();
  }

  List<Video> get filteredVideos {
    var list = videos;
    if (selectedCategory != 'cat_all') {
      list = list.where((v) => v.categoryId == selectedCategory).toList();
    }
    final q = normalizeArabic(searchQuery);
    if (q.isNotEmpty) {
      list = list.where((v) {
        final hay = normalizeArabic(
            '${v.title} ${v.description ?? ''} ${v.channelName ?? ''} ${v.categoryName ?? ''}');
        return hay.contains(q);
      }).toList();
    }
    return list;
  }

  void selectCategory(String id) {
    selectedCategory = id;
    notifyListeners();
  }

  void setSearchQuery(String q) {
    searchQuery = q;
    notifyListeners();
  }

  void setDescExpanded(bool v) {
    descExpanded = v;
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    lightMode = !lightMode;
    await StorageService.setString(_kTheme, lightMode ? 'light' : 'dark');
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopReconnect();
    _connSub?.cancel();
    super.dispose();
  }
}

extension on Video {
  Map<String, dynamic> toJsonForUpdate() => {
        'id': id,
        'title': title,
        'description': description,
        'channel_id': channelId,
        'channel_name': channelName,
        'category_id': categoryId,
        'category_name': categoryName,
        'thumbnail_url': thumbnailUrl,
        'stream_url': streamUrl,
        'hls_url': hlsUrl,
        'duration_seconds': durationSeconds,
        'views_count': viewsCount,
        'likes_count': likesCount,
        'dislikes_count': dislikesCount,
        'is_liked': isLiked,
        'is_disliked': isDisliked,
        'created_at': createdAt,
        'visibility': visibility,
      };
}
