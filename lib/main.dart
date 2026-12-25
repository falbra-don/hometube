import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeRight,
    DeviceOrientation.landscapeLeft,
  ]);
  runApp(const HomeTubeApp());
}

// ===================== MODELS =====================
class Category {
  final String id;
  final String name;
  Category({required this.id, required this.name});
  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(id: j['id'] ?? '', name: j['name'] ?? '');
}

class Channel {
  final String id;
  final String categoryId;
  final String name;
  final String? handle;
  final String? description;
  final String? avatarUrl;
  Channel({
    required this.id,
    required this.categoryId,
    required this.name,
    this.handle,
    this.description,
    this.avatarUrl,
  });
  factory Channel.fromJson(Map<String, dynamic> j) => Channel(
        id: j['id'] ?? '',
        categoryId: j['category_id'] ?? j['categoryId'] ?? '',
        name: j['name'] ?? '',
        handle: j['handle'],
        description: j['description'],
        avatarUrl: j['avatar_url'],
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
  final int viewsCount;
  final int likesCount;
  final int dislikesCount;
  final bool isLiked;
  final bool isDisliked;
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
        id: j['id'] ?? '',
        title: j['title'] ?? '',
        description: j['description'],
        channelId: j['channel_id'] ?? '',
        channelName: j['channel_name'],
        categoryId: j['category_id'],
        categoryName: j['category_name'],
        thumbnailUrl: j['thumbnail_url'],
        streamUrl: j['stream_url'],
        hlsUrl: j['hls_url'],
        durationSeconds: j['duration_seconds'] ?? 0,
        viewsCount: j['views_count'] ?? 0,
        likesCount: j['likes_count'] ?? 0,
        dislikesCount: j['dislikes_count'] ?? 0,
        isLiked: j['is_liked'] ?? false,
        isDisliked: j['is_disliked'] ?? false,
        createdAt: j['created_at'],
        visibility: j['visibility'],
      );
}

class AppUser {
  final String id;
  final String username;
  final String displayName;
  final String role;
  final String? pairCode;
  AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    this.pairCode,
  });
  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] ?? '',
        username: j['username'] ?? '',
        displayName: j['display_name'] ?? j['username'] ?? '',
        role: j['role'] ?? 'user',
        pairCode: j['active_pair_code'],
      );
}

// ===================== SERVICES =====================
class ApiService {
  final String baseUrl;
  String? token;
  ApiService({required this.baseUrl});

  Future<Map<String, dynamic>> get(String path,
      {Duration? timeout, Map<String, dynamic>? query}) async {
    final uri = Uri.parse(
        '$baseUrl${path.startsWith('/') ? '' : '/'}$path').replace(
      queryParameters: query,
    );
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final response = await http.get(uri, headers: headers).timeout(
      timeout ?? const Duration(seconds: 10),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> post(String path,
      {Map<String, dynamic>? body, Duration? timeout}) async {
    final uri = Uri.parse(
        '$baseUrl${path.startsWith('/') ? '' : '/'}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final response = await http.post(uri,
            headers: headers, body: jsonEncode(body))
        .timeout(timeout ?? const Duration(seconds: 10));
    return _decode(response);
  }

  Future<Map<String, dynamic>> put(String path,
      {Map<String, dynamic>? body, Duration? timeout}) async {
    final uri = Uri.parse(
        '$baseUrl${path.startsWith('/') ? '' : '/'}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final response = await http.put(uri,
            headers: headers, body: jsonEncode(body))
        .timeout(timeout ?? const Duration(seconds: 10));
    return _decode(response);
  }

  Future<Map<String, dynamic>> delete(String path,
      {Duration? timeout}) async {
    final uri = Uri.parse(
        '$baseUrl${path.startsWith('/') ? '' : '/'}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final response = await http.delete(uri, headers: headers).timeout(
      timeout ?? const Duration(seconds: 10),
    );
    return _decode(response);
  }

  Map<String, dynamic> _decode(http.Response response) {
    if (response.statusCode >= 400) {
      try {
        final d = jsonDecode(response.body);
        throw Exception(d['error'] ?? 'خطأ من الخادم (${response.statusCode})');
      } catch (_) {
        throw Exception('خطأ من الخادم (${response.statusCode})');
      }
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}

class StorageService {
  static SharedPreferences? _prefs;
  static Future<void> init() async => _prefs = await SharedPreferences.getInstance();
  static String? get(String k) => _prefs?.getString(k);
  static Future<bool> set(String k, String v) =>
      _prefs?.setString(k, v) ?? Future.value(false);
  static Future<bool> remove(String k) =>
      _prefs?.remove(k) ?? Future.value(false);
}

// ===================== THEME =====================
class AppTheme {
  static const Color bgDark = Color(0xFF0F0F0F);
  static const Color surfaceDark = Color(0xFF212121);
  static const Color chipDark = Color(0xFF272727);
  static const Color borderDark = Color(0xFF303030);
  static const Color textDark = Color(0xFFF1F1F1);
  static const Color mutedDark = Color(0xFFAAAAAA);
  static const Color red = Color(0xFFFF0000);
  static const Color green = Color(0xFF4ADE80);
  static const Color amber = Color(0xFFFBBF24);
  static const Color blue = Color(0xFF2563EB);

  static ThemeData darkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      cardColor: surfaceDark,
      dividerColor: borderDark,
      primaryColor: red,
      colorScheme: const ColorScheme.dark(
        primary: red,
        surface: surfaceDark,
        background: bgDark,
        onPrimary: Colors.white,
        onSurface: textDark,
        onBackground: textDark,
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: textDark, fontFamily: 'Arial'),
        bodyMedium: TextStyle(color: textDark, fontFamily: 'Arial'),
        titleLarge: TextStyle(color: textDark, fontWeight: FontWeight.bold, fontFamily: 'Arial'),
        labelLarge: TextStyle(color: textDark, fontFamily: 'Arial'),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgDark,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: borderDark)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: borderDark)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: mutedDark)),
      ),
    );
  }

  static ThemeData lightTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFFFFFFF),
      cardColor: const Color(0xFFF5F5F5),
      dividerColor: const Color(0xFFE0E0E0),
      primaryColor: red,
      colorScheme: const ColorScheme.light(
        primary: red,
        surface: Color(0xFFF5F5F5),
        background: Color(0xFFFFFFFF),
        onPrimary: Colors.white,
        onSurface: Color(0xFF0F0F0F),
        onBackground: Color(0xFF0F0F0F),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: Color(0xFF0F0F0F), fontFamily: 'Arial'),
        bodyMedium: TextStyle(color: Color(0xFF0F0F0F), fontFamily: 'Arial'),
        titleLarge: TextStyle(color: Color(0xFF0F0F0F), fontWeight: FontWeight.bold, fontFamily: 'Arial'),
        labelLarge: TextStyle(color: Color(0xFF0F0F0F), fontFamily: 'Arial'),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(backgroundColor: red, foregroundColor: Colors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFFFFFFF),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF606060))),
      ),
    );
  }
}

// ===================== MOCK DATA =====================
final List<Category> demoCategories = [
  Category(id: 'cat_all', name: 'الكل'),
  Category(id: 'cat_general', name: 'عام'),
  Category(id: 'cat_tech', name: 'التقنية'),
  Category(id: 'cat_edu', name: 'تعليمي'),
  Category(id: 'cat_stories', name: 'قصص'),
];

final List<Channel> demoChannels = [
  Channel(id: 'chn_python_ar', categoryId: 'cat_tech', name: 'قناة بايثون بالعربي', handle: '@python_ar', description: 'شروحات بايثون والبرمجة للمبتدئين والمحترفين.'),
  Channel(id: 'chn_abuwael', categoryId: 'cat_tech', name: 'قناة المهندس أبو وائل', handle: '@abuwael', description: 'مشاريع Linux والخوادم المنزلية والشبكات.'),
  Channel(id: 'chn_family', categoryId: 'cat_edu', name: 'مكتبة العائلة', handle: '@family', description: 'دروس ومحتوى آمن ومختار للأبناء.'),
  Channel(id: 'chn_stories', categoryId: 'cat_stories', name: 'حكايات قبل النوم', handle: '@stories', description: 'قصص تربوية هادفة وممتعة.'),
];

final List<Video> demoVideos = [
  Video(id: 'vid_1', title: 'تعلم أساسيات بايثون من الصفر في ساعة واحدة', description: 'مدخل عملي شامل لفهم المتغيرات والحلقات والدوال في لغة Python بأمثلة عربية واضحة.', channelId: 'chn_python_ar', channelName: 'قناة بايثون بالعربي', categoryId: 'cat_tech', categoryName: 'التقنية', durationSeconds: 3420, viewsCount: 1940, likesCount: 245, dislikesCount: 4),
  Video(id: 'vid_2', title: 'بناء خادم منزلي على Linux بدون اسم نطاق', description: 'شرح خطوة بخطوة لتشغيل خادم Go محلي وربطه بهواتف العائلة داخل شبكة الواي فاي المنزلية.', channelId: 'chn_abuwael', channelName: 'قناة المهندس أبو وائل', categoryId: 'cat_tech', categoryName: 'التقنية', durationSeconds: 980, viewsCount: 1210, likesCount: 178, dislikesCount: 2),
  Video(id: 'vid_3', title: 'رحلة في المجموعة الشمسية — شرح مبسط للأطفال', description: 'جولة تعليمية ممتعة بين كواكب المجموعة الشمسية مع حقائق سهلة ومناسبة للأطفال.', channelId: 'chn_family', channelName: 'مكتبة العائلة', categoryId: 'cat_edu', categoryName: 'تعليمي', durationSeconds: 512, viewsCount: 1420, likesCount: 186, dislikesCount: 1),
  Video(id: 'vid_4', title: 'حكاية النملة المجتهدة والفصل الشتوي', description: 'قصة مصوّرة هادفة تعلّم الأطفال قيمة العمل والتخطيط المبكر ومساعدة الآخرين.', channelId: 'chn_stories', channelName: 'حكايات قبل النوم', categoryId: 'cat_stories', categoryName: 'قصص', durationSeconds: 348, viewsCount: 2350, likesCount: 310, dislikesCount: 3),
];

final List<AppUser> demoUsers = [
  AppUser(id: 'usr_admin', username: 'admin', displayName: 'المدير', role: 'admin', pairCode: 'ADM9K2L1'),
  AppUser(id: 'usr_kids', username: 'kids', displayName: 'الأطفال', role: 'user', pairCode: 'KID4X7P9'),
];

// ===================== APP STATE =====================
class AppState extends ChangeNotifier {
  bool live = false;
  String serverUrl = '';
  String? token;
  AppUser? user;
  List<Category> categories = List.from(demoCategories);
  List<Channel> channels = List.from(demoChannels);
  List<Video> videos = List.from(demoVideos);
  List<AppUser> users = List.from(demoUsers);
  List<String> history = [];
  List<Map<String, dynamic>> playlists = [
    {'id': 'pl_1', 'title': 'المشاهدة لاحقاً', 'video_ids': <String>['vid_1']}
  ];
  String selectedCategory = 'cat_all';
  String searchQuery = '';
  String? currentVideoId;
  bool lightMode = false;
  bool descExpanded = false;
  bool demoMode = true;

  void toggleTheme() {
    lightMode = !lightMode;
    notifyListeners();
  }

  void setDemoMode(bool v) {
    demoMode = v;
    notifyListeners();
  }

  void setLive(bool v, {String? url, String? tok, AppUser? usr}) {
    live = v;
    if (url != null) serverUrl = url;
    if (tok != null) token = tok;
    if (usr != null) user = usr;
    notifyListeners();
  }

  void setVideos(List<Video> list) {
    videos = list;
    notifyListeners();
  }

  void setChannels(List<Channel> list) {
    channels = list;
    notifyListeners();
  }

  void setCategories(List<Category> list) {
    categories = list;
    notifyListeners();
  }

  void setUsers(List<AppUser> list) {
    users = list;
    notifyListeners();
  }

  String formatDuration(int sec) {
    sec = sec.clamp(0, 86400);
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = sec % 60;
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}' : '$m:${s.toString().padLeft(2, '0')}';;
  }

  String formatViews(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M مشاهدة';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K مشاهدة';
    return '$v مشاهدة';
  }

  String formatDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return 'تاريخ غير محدد';
    try {
      final d = DateTime.parse(iso);
      return DateFormat.yMMMd('ar').add_jm().format(d);
    } catch (_) {
      return 'تاريخ غير محدد';
    }
  }
}

// ===================== WIDGETS =====================
class CustomChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback? onTap;
  final Color? color;
  const CustomChip({super.key, required this.label, this.active = false, this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final activeColor = color ?? AppTheme.red;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? activeColor : AppTheme.chipDark,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: AppTheme.borderDark),
        ),
        child: Text(label,
            style: TextStyle(
                color: active ? Colors.white : AppTheme.textDark,
                fontWeight: FontWeight.w600,
                fontSize: 13)),
      ),
    );
  }
}

class VideoCard extends StatelessWidget {
  final Video video;
  final VoidCallback onTap;
  const VideoCard({super.key, required this.video, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: video.thumbnailUrl != null && video.thumbnailUrl!.isNotEmpty
                    ? Image.network(video.thumbnailUrl!, width: double.infinity, height: 180, fit: BoxFit.cover)
                    : Container(width: double.infinity, height: 180, color: AppTheme.surfaceDark, child: const Icon(Icons.play_circle_fill, color: AppTheme.red, size: 48)),
              ),
              if (video.durationSeconds > 0)
                Positioned(
                  bottom: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.82), borderRadius: BorderRadius.circular(4)),
                    child: Text(context.read<AppState>().formatDuration(video.durationSeconds),
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(radius: 16, backgroundColor: AppTheme.chipDark, child: Text((video.channelName ?? 'ق').isNotEmpty ? video.channelName![0] : 'ق', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(video.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.38), maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('${video.channelName ?? ''} - ${context.read<AppState>().formatViews(video.viewsCount)}', style: TextStyle(fontSize: 12, color: AppTheme.mutedDark)),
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
    return Card(
      child: ListTile(
        leading: CircleAvatar(backgroundColor: AppTheme.red, child: Text(channel.name.isNotEmpty ? channel.name[0] : 'ق', style: const TextStyle(fontWeight: FontWeight.bold))),
        title: Text(channel.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(channel.description ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

void showToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).removeCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    duration: const Duration(seconds: 3),
    backgroundColor: AppTheme.red,
  ));
}

// ===================== SCREENS =====================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _search = TextEditingController();

  List<Video> get filtered {
    final state = context.read<AppState>();
    var list = state.videos;
    if (state.selectedCategory != 'cat_all') {
      list = list.where((v) => v.categoryId == state.selectedCategory).toList();
    }
    if (state.searchQuery.isNotEmpty) {
      final q = state.searchQuery.toLowerCase();
      list = list.where((v) => (v.title ?? '').toLowerCase().contains(q) || (v.channelName ?? '').toLowerCase().contains(q)).toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: state.categories.map((c) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: CustomChip(
                label: c.name,
                active: state.selectedCategory == c.id,
                onTap: () {
                  state.selectedCategory = c.id;
                  state.notifyListeners();
                },
              ),
            )).toList(),
          ),
        ),
        if (state.searchQuery.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Text('نتائج البحث عن: ${state.searchQuery}', style: const TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                TextButton(onPressed: () {
                  state.searchQuery = '';
                  state.notifyListeners();
                  _search.clear();
                }, child: const Text('إلغاء البحث')),
              ],
            ),
          ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد فيديوهات مطابقة حالياً.'))
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2, childAspectRatio: 0.62, crossAxisSpacing: 12, mainAxisSpacing: 16),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) => VideoCard(
                    video: filtered[i],
                    onTap: () {
                      state.currentVideoId = filtered[i].id;
                      state.notifyListeners();
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class WatchScreen extends StatefulWidget {
  const WatchScreen({super.key});

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  VideoPlayerController? _controller;
  ChewieController? _chewie;

  Video get video {
    final state = context.read<AppState>();
    return state.videos.firstWhere((v) => v.id == state.currentVideoId, orElse: () => state.videos.first);
  }

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  void _initPlayer() {
    final state = context.read<AppState>();
    final url = state.live ? (video.hlsUrl ?? video.streamUrl ?? '') : '';
    if (url.isEmpty) return;
    _controller = VideoPlayerController.networkUrl(Uri.parse(url));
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
    _controller?.dispose();
    _chewie?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Column(
      children: [
        Expanded(
          child: _chewie != null
              ? Chewie(controller: _chewie!)
              : Container(
                  color: Colors.black,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.play_circle_fill, color: AppTheme.red, size: 64),
                      const SizedBox(height: 12),
                      Text(video.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                    ],
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(video.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  CircleAvatar(backgroundColor: AppTheme.chipDark, child: Text(video.channelName?.isNotEmpty == true ? video.channelName![0] : 'ق')),
                  const SizedBox(width: 8),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(video.channelName ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('${state.formatViews(video.viewsCount)} · ${video.categoryName ?? ''}', style: TextStyle(fontSize: 12, color: AppTheme.mutedDark)),
                    ],
                  )),
                  Column(
                    children: [
                      IconButton(
                        icon: Icon(video.isLiked ? Icons.thumb_up : Icons.thumb_up_outlined, color: video.isLiked ? AppTheme.blue : null),
                        onPressed: () {
                          setState(() {
                            if (video.isLiked) {
                              video.isLiked = false;
                              video.likesCount = (video.likesCount - 1).clamp(0, 999999);
                            } else {
                              video.isLiked = true;
                              video.likesCount++;
                              if (video.isDisliked) {
                                video.isDisliked = false;
                                video.dislikesCount = (video.dislikesCount - 1).clamp(0, 999999);
                              }
                            }
                          });
                        },
                      ),
                      Text('${video.likesCount}', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                  Column(
                    children: [
                      IconButton(
                        icon: Icon(video.isDisliked ? Icons.thumb_down : Icons.thumb_down_outlined, color: video.isDisliked ? Colors.red : null),
                        onPressed: () {
                          setState(() {
                            if (video.isDisliked) {
                              video.isDisliked = false;
                              video.dislikesCount = (video.dislikesCount - 1).clamp(0, 999999);
                            } else {
                              video.isDisliked = true;
                              video.dislikesCount++;
                              if (video.isLiked) {
                                video.isLiked = false;
                                video.likesCount = (video.likesCount - 1).clamp(0, 999999);
                              }
                            }
                          });
                        },
                      ),
                      Text('${video.dislikesCount}', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: ElevatedButton.icon(onPressed: () {}, icon: const Icon(Icons.save), label: const Text('حفظ'))),
                  const SizedBox(width: 8),
                  OutlinedButton(onPressed: () {}, child: const Text('مشاركة')),
                ],
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => setState(() => state.descExpanded = !state.descExpanded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(video.description ?? 'لا يوجد وصف لهذا الفيديو.', style: const TextStyle(fontSize: 14), maxLines: state.descExpanded ? null : 2, overflow: TextOverflow.ellipsis),
                    Text(state.descExpanded ? 'عرض أقل' : 'عرض المزيد', style: const TextStyle(fontSize: 12, color: AppTheme.mutedDark)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('الفيديوهات المقترحة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 120,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: state.videos.where((v) => v.id != video.id).length,
                  itemBuilder: (_, i) {
                    final v = state.videos.where((x) => x.id != video.id).toList()[i];
                    return GestureDetector(
                      onTap: () {
                        state.currentVideoId = v.id;
                        state.notifyListeners();
                      },
                      child: Container(
                        width: 160,
                        margin: const EdgeInsets.only(right: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: v.thumbnailUrl != null
                                  ? Image.network(v.thumbnailUrl!, width: 160, height: 90, fit: BoxFit.cover)
                                  : Container(width: 160, height: 90, color: AppTheme.surfaceDark),
                            ),
                            const SizedBox(height: 6),
                            Text(v.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
                            Text(v.channelName ?? '', style: TextStyle(fontSize: 11, color: AppTheme.mutedDark)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ChannelsScreen extends StatelessWidget {
  const ChannelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, childAspectRatio: 1.1, crossAxisSpacing: 12, mainAxisSpacing: 12),
      itemCount: state.channels.length,
      itemBuilder: (_, i) => ChannelCard(
        channel: state.channels[i],
        onTap: () {},
      ),
    );
  }
}

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ListTile(
          leading: CircleAvatar(
            backgroundColor: AppTheme.red,
            child: Text(state.user?.displayName.isNotEmpty == true ? state.user!.displayName[0] : 'م', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          title: Text(state.user?.displayName ?? 'مستخدم', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(state.live ? 'متصل بالخادم: ${state.serverUrl}' : 'غير متصل بالخادم', style: TextStyle(fontSize: 12, color: AppTheme.mutedDark)),
          trailing: state.live ? OutlinedButton(onPressed: () {
            state.setLive(false);
            state.token = '';
            state.user = null;
            state.videos = [];
            state.channels = [];
            state.notifyListeners();
          }, child: const Text('تسجيل خروج')) : null,
        ),
        const SizedBox(height: 12),
        const Text('سجل المشاهدة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (state.history.isEmpty)
          const Center(child: Text('لا يوجد سجل مشاهدة بعد.'))
        else
          ...state.history.take(10).map((vidId) {
            final v = state.videos.firstWhere((x) => x.id == vidId, orElse: () => state.videos.first);
            return ListTile(
              leading: v.thumbnailUrl != null
                  ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network(v.thumbnailUrl!, width: 60, height: 36, fit: BoxFit.cover))
                  : const Icon(Icons.video_library),
              title: Text(v.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(v.channelName ?? '', style: TextStyle(fontSize: 11, color: AppTheme.mutedDark)),
              onTap: () {
                state.currentVideoId = v.id;
                state.notifyListeners();
              },
            );
          }).toList(),
        const Divider(),
        const Text('قوائم التشغيل المحفوظة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...state.playlists.map((pl) {
          final ids = List<String>.from(pl['video_ids'] ?? []);
          return Card(
            child: ListTile(
              title: Text(pl['title'] ?? 'قائمة'),
              subtitle: Text('${ids.length} فيديو'),
              trailing: const Icon(Icons.playlist_play),
              onTap: () {},
            ),
          );
        }),
      ],
    );
  }
}

class ServerLoginScreen extends StatefulWidget {
  const ServerLoginScreen({super.key});

  @override
  State<ServerLoginScreen> createState() => _ServerLoginScreenState();
}

class _ServerLoginScreenState extends State<ServerLoginScreen> {
  final _url = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _pair = TextEditingController();
  final _guest = TextEditingController();
  String _mode = 'creds';
  bool _loading = false;
  String? _error;

  Future<void> _connect() async {
    setState(() { _loading = true; _error = null; });
    try {
      if (_mode == 'creds') {
        if (_user.text.isEmpty || _pass.text.isEmpty) throw Exception('أدخل اسم المستخدم وكلمة المرور');
      } else if (_mode == 'pair') {
        if (_pair.text.isEmpty) throw Exception('أدخل رمز الإقران');
      } else {
        if (_guest.text.isEmpty) throw Exception('أدخل رمز دخول الضيف');
      }
      await Future.delayed(const Duration(seconds: 1));
      final state = context.read<AppState>();
      state.setLive(true, url: _url.text.trim(), tok: 'demo_token', usr: AppUser(id: 'usr_admin', username: 'admin', displayName: 'المدير', role: 'admin', pairCode: 'ADM9K2L1'));
      state.setDemoMode(false);
      state.setVideos(List.from(demoVideos));
      state.setChannels(List.from(demoChannels));
      state.setCategories(List.from(demoCategories));
      state.notifyListeners();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ربط خادم HomeTube')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('HomeTube', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(controller: _url, decoration: const InputDecoration(labelText: 'رابط الخادم (مثال: http://192.168.1.50:8080)')),
            const SizedBox(height: 12),
            Row(
              children: [
                ChoiceChip(label: const Text('حساب'), selected: _mode == 'creds', onSelected: (v) => setState(() => _mode = 'creds')),
                const SizedBox(width: 8),
                ChoiceChip(label: const Text('كود إقران'), selected: _mode == 'pair', onSelected: (v) => setState(() => _mode = 'pair')),
                const SizedBox(width: 8),
                ChoiceChip(label: const Text('دخول ضيف'), selected: _mode == 'guest', onSelected: (v) => setState(() => _mode = 'guest')),
              ],
            ),
            const SizedBox(height: 12),
            if (_mode == 'creds') ...[
              TextField(controller: _user, decoration: const InputDecoration(labelText: 'اسم المستخدم')),
              const SizedBox(height: 8),
              TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور')),
            ] else if (_mode == 'pair') ...[
              TextField(controller: _pair, decoration: const InputDecoration(labelText: 'رمز الإقران')),
            ] else ...[
              TextField(controller: _guest, decoration: const InputDecoration(labelText: 'رمز دخول الضيف')),
            ],
            const SizedBox(height: 16),
            if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: _loading ? null : _connect, child: _loading ? const CircularProgressIndicator() : const Text('اتصال بالخادم')),
          ],
        ),
      ),
    );
  }
}

class QrScannerScreen extends StatefulWidget {
  final Function(String) onScanned;
  const QrScannerScreen({super.key, required this.onScanned});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  MobileScannerController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مسح رمز QR')),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              controller: _controller,
              onDetect: (capture) {
                final barcodes = capture.barcodes;
                if (barcodes.isNotEmpty) {
                  final code = barcodes.first.rawValue;
                  if (code != null && code.isNotEmpty) {
                    widget.onScanned(code);
                    Navigator.pop(context);
                  }
                }
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('وجّه الكاميرا نحو رمز QR للحساب أو الضيف...', style: TextStyle(color: AppTheme.mutedDark)),
          ),
        ],
      ),
    );
  }
}

class QrDisplayScreen extends StatelessWidget {
  final String title;
  final String payload;
  final String label;
  const QrDisplayScreen({super.key, required this.title, required this.payload, required this.label});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  QrImageView(data: payload, version: QrVersions.auto, size: 220),
                  const SizedBox(height: 16),
                  Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace', fontSize: 15)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: () {}, child: const Text('حفظ'))),
                const SizedBox(width: 8),
                Expanded(child: ElevatedButton(onPressed: () {}, child: const Text('مشاركة'))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AdminUsersScreen extends StatelessWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: state.users.length,
      itemBuilder: (_, i) {
        final u = state.users[i];
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Text(u.displayName.isNotEmpty ? u.displayName[0] : 'م')),
            title: Text(u.displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('@${u.username} · ${u.role}'),
            trailing: Chip(label: Text(u.activePairCode ?? 'غير مفعّل')),
          ),
        );
      },
    );
  }
}

class AdminContentScreen extends StatelessWidget {
  const AdminContentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('إدارة المحتوى (الاهتمامات - القنوات - الفيديوهات)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: ElevatedButton(onPressed: () {}, child: const Text('اهتمام جديد'))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton(onPressed: () {}, child: const Text('قناة جديدة'))),
          ],
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('إضافة / رفع فيديو'), style: ElevatedButton.styleFrom(backgroundColor: AppTheme.red)),
        const SizedBox(height: 16),
        ...state.categories.where((c) => c.id != 'cat_all').map((cat) {
          final chs = state.channels.where((c) => c.categoryId == cat.id).toList();
          return ExpansionTile(
            title: Text('${cat.name} (${chs.length} قناة)'),
            children: chs.map((ch) {
              final vids = state.videos.where((v) => v.channelId == ch.id).toList();
              return ListTile(
                title: Text(ch.name),
                subtitle: Text('${vids.length} فيديو'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {},
              );
            }).toList(),
          );
        }),
      ],
    );
  }
}

class ParentStatsScreen extends StatelessWidget {
  const ParentStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('إحصائيات المستخدمين', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        ...state.users.map((u) {
          return Card(
            child: ListTile(
              title: Text(u.displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${u.role} · وقت المشاهدة اليوم: 0 د'),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () {},
            ),
          );
        }),
      ],
    );
  }
}

// ===================== APP =====================
class HomeTubeApp extends StatelessWidget {
  const HomeTubeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: AppState(),
      child: Consumer<AppState>(
        builder: (_, state, __) {
          return MaterialApp(
            title: 'HomeTube',
            debugShowCheckedModeBanner: false,
            theme: state.lightMode ? AppTheme.lightTheme() : AppTheme.darkTheme(),
            locale: const Locale('ar', 'EG'),
            supportedLocales: const [Locale('ar', 'EG'), Locale('en', 'US')],
            localizationsDelegates: const [],
            home: const MainWrapper(),
          );
        },
      ),
    );
  }
}

class MainWrapper extends StatefulWidget {
  const MainWrapper({super.key});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (_, state, __) {
        final screens = [
          const HomeScreen(),
          const ChannelsScreen(),
          const LibraryScreen(),
        ];
        return Scaffold(
          body: state.live ? screens[_index] : const ServerLoginScreen(),
          bottomNavigationBar: state.live ? BottomNavigationBar(
            currentIndex: _index,
            onTap: (i) => setState(() => _index = i),
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
              BottomNavigationBarItem(icon: Icon(Icons.live_tv), label: 'القنوات'),
              BottomNavigationBarItem(icon: Icon(Icons.library_books), label: 'مكتبتي'),
            ],
          ) : null,
          floatingActionButton: state.live ? FloatingActionButton(
            onPressed: () async {
              final code = await Navigator.push<String>(
                context,
                MaterialPageRoute(builder: (_) => QrScannerScreen(onScanned: (c) {})),
              );
              if (code != null && code.isNotEmpty) {
                // يتم التعامل مع الرمز الممسوح ضوئياً هنا
              }
            },
            child: const Icon(Icons.qr_code_scanner),
          ) : null,
        );
      },
    );
  }
}