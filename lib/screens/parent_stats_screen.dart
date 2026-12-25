import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets.dart';

class ParentStatsScreen extends StatefulWidget {
  const ParentStatsScreen({super.key});

  @override
  State<ParentStatsScreen> createState() => _ParentStatsScreenState();
}

class _ParentStatsScreenState extends State<ParentStatsScreen> {
  bool _loading = true;
  String? _error;
  bool _historyEnabled = false;
  List<Map<String, dynamic>> _items = [];

  String? _selectedUserId;
  String _range = 'week';
  bool _detailLoading = false;
  String? _detailError;
  Map<String, dynamic>? _detail;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await context.read<AppState>().loadParentStats();
      if (!mounted) return;
      final raw = d['items'];
      setState(() {
        _historyEnabled = d['history_enabled'] == true;
        _items = raw is List
            ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadDetail(String userId) async {
    if (!mounted) return;
    setState(() {
      _selectedUserId = userId;
      _detailLoading = true;
      _detailError = null;
      _detail = null;
    });
    try {
      final d = await context.read<AppState>().loadDetailedStats(userId, _range);
      if (!mounted) return;
      setState(() {
        _detail = d;
        _detailLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _detailError = e.toString();
        _detailLoading = false;
      });
    }
  }

  String _hoursMins(num sec) => context.read<AppState>().formatHoursMins(sec);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final muted = mutedColor(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('إحصائيات الأبناء', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(_error!,
                          style: const TextStyle(color: AppTheme.danger), textAlign: TextAlign.center),
                    ),
                  if (!_historyEnabled)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.amber.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'ميزة حفظ السجلات والإحصائيات معطّلة افتراضياً لحين تفعيلها من لوحة المدير.',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                  if (_items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text('لا يوجد مستخدمون لعرض إحصائياتهم.',
                          textAlign: TextAlign.center, style: TextStyle(color: muted)),
                    )
                  else
                    ..._items.map((u) {
                      final uid = (u['user_id'] ?? u['id'] ?? '').toString();
                      final selected = _selectedUserId == uid;
                      final interestsRaw = u['top_interests'];
                      final interests = interestsRaw is List
                          ? interestsRaw.map((e) => e.toString()).toList()
                          : <String>[];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: selected ? AppTheme.blue : borderColor(context),
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _loadDetail(uid),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        (u['display_name'] ?? u['username'] ?? 'مستخدم')
                                            .toString(),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold, fontSize: 15),
                                      ),
                                    ),
                                    CustomChip(label: (u['role'] ?? '').toString()),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'وقت المشاهدة اليوم: ${_hoursMins(u['today_seconds'] is num ? u['today_seconds'] as num : 0)}',
                                  style: TextStyle(fontSize: 12, color: muted),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: interests.isEmpty
                                      ? [
                                          Chip(
                                            label: const Text('لا بيانات بعد',
                                                style: TextStyle(fontSize: 11)),
                                            visualDensity: VisualDensity.compact,
                                          )
                                        ]
                                      : interests
                                          .map((t) => Chip(
                                                label: Text(t,
                                                    style: const TextStyle(fontSize: 11)),
                                                visualDensity: VisualDensity.compact,
                                              ))
                                          .toList(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  if (_selectedUserId != null) ...[
                    const Divider(height: 24),
                    if (_detailLoading)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_detailError != null)
                      Text(_detailError!,
                          style: const TextStyle(color: AppTheme.danger),
                          textAlign: TextAlign.center)
                    else if (_detail != null)
                      _buildDetail(context, state, _detail!),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildDetail(BuildContext context, AppState state, Map<String, dynamic> r) {
    final muted = mutedColor(context);
    final userRaw = r['user'];
    final user = userRaw is Map ? Map<String, dynamic>.from(userRaw) : <String, dynamic>{};
    final dailyRaw = r['daily'];
    final daily = dailyRaw is List
        ? dailyRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final interestsRaw = r['interests'];
    final interests = interestsRaw is List
        ? interestsRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final channelsRaw = r['channels'];
    final channels = channelsRaw is List
        ? channelsRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final historyRaw = r['history'];
    final history = historyRaw is List
        ? historyRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final histEnabled = r['history_enabled'] != false;

    num toNum(dynamic v) {
      if (v is num) return v;
      if (v is String) return num.tryParse(v) ?? 0;
      return 0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'تقرير: ${user['display_name'] ?? user['username'] ?? ''}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'إجمالي الفترة: ${state.formatHoursMins(toNum(r['total_seconds']))} · اليوم: ${state.formatHoursMins(toNum(r['today_seconds']))}',
          style: TextStyle(fontSize: 12, color: muted),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            CustomChip(
              label: 'الأسبوع الماضي',
              active: _range == 'week',
              onTap: () {
                _range = 'week';
                if (_selectedUserId != null) _loadDetail(_selectedUserId!);
              },
            ),
            const SizedBox(width: 8),
            CustomChip(
              label: 'الشهر الماضي',
              active: _range == 'month',
              onTap: () {
                _range = 'month';
                if (_selectedUserId != null) _loadDetail(_selectedUserId!);
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('منحنى الاستخدام',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                if (daily.isEmpty)
                  Text('لا توجد بيانات للرسم البياني.',
                      style: TextStyle(fontSize: 12, color: muted))
                else
                  SizedBox(
                    width: double.infinity,
                    height: 170,
                    child: CustomPaint(
                      painter: _DailyChartPainter(
                        labels: daily.map((d) => (d['label'] ?? '').toString()).toList(),
                        values: daily.map((d) => toNum(d['seconds']).toDouble()).toList(),
                        lineColor: AppTheme.blue,
                        axisColor: borderColor(context),
                        textColor: muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('الاهتمامات',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                _Bars(items: interests, format: state.formatHoursMins, color: AppTheme.blue),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('القنوات',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                _Bars(items: channels, format: state.formatHoursMins, color: AppTheme.red),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('السجل (الفيديوهات بالترتيب)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                if (!histEnabled)
                  Text('السجل معطّل من إعدادات المدير.',
                      style: TextStyle(fontSize: 12, color: muted))
                else if (history.isEmpty)
                  Text('لا توجد مشاهدات مسجلة بعد.',
                      style: TextStyle(fontSize: 12, color: muted))
                else
                  ...history.map((h) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${h['video_title'] ?? ''}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600, fontSize: 12),
                                  ),
                                  Text(
                                    '${h['channel_name'] ?? ''}',
                                    style: TextStyle(fontSize: 11, color: muted),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              state.formatDateTime(h['watched_at']?.toString()),
                              style: TextStyle(fontSize: 10, color: muted),
                            ),
                          ],
                        ),
                      )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _Bars extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final String Function(num) format;
  final Color color;

  const _Bars({required this.items, required this.format, required this.color});

  @override
  Widget build(BuildContext context) {
    final muted = mutedColor(context);
    if (items.isEmpty) {
      return Text('لا توجد بيانات بعد.', style: TextStyle(fontSize: 12, color: muted));
    }
    double maxSeconds = 1;
    for (final i in items) {
      final s = i['seconds'];
      final v = s is num ? s.toDouble() : double.tryParse('${s ?? 0}') ?? 0;
      if (v > maxSeconds) maxSeconds = v;
    }
    return Column(
      children: items.map((i) {
        final s = i['seconds'];
        final v = s is num ? s.toDouble() : double.tryParse('${s ?? 0}') ?? 0;
        final ratio = (v / maxSeconds).clamp(0.04, 1.0).toDouble();
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text((i['name'] ?? '').toString(),
                        style: const TextStyle(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 8),
                  Text(format(v), style: TextStyle(fontSize: 11, color: muted)),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 6,
                  backgroundColor: chipColor(context),
                  color: color,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _DailyChartPainter extends CustomPainter {
  final List<String> labels;
  final List<double> values;
  final Color lineColor;
  final Color axisColor;
  final Color textColor;

  _DailyChartPainter({
    required this.labels,
    required this.values,
    required this.lineColor,
    required this.axisColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const pad = 24.0;
    const bottomPad = 26.0;
    final maxV = math.max(60.0, values.reduce(math.max));
    final chartW = size.width - pad * 2;
    final chartH = size.height - pad - bottomPad;
    final axis = Paint()
      ..color = axisColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(pad, size.height - bottomPad),
        Offset(size.width - pad, size.height - bottomPad), axis);

    Offset pointAt(int i, double value) {
      final x = labels.length <= 1
          ? pad + chartW / 2
          : pad + (i * chartW) / (labels.length - 1);
      final y = pad + chartH - (value / maxV) * chartH;
      return Offset(x, y);
    }

    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final p = pointAt(i, values[i]);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    if (values.length > 1) canvas.drawPath(path, line);

    final dot = Paint()..color = lineColor;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(pointAt(i, values[i]), 3.2, dot);
    }

    final step = labels.length <= 7 ? 1 : (labels.length / 5).ceil();
    for (var i = 0; i < labels.length; i += step) {
      final p = pointAt(i, 0);
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(color: textColor, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: 48);
      tp.paint(canvas, Offset(p.dx - tp.width / 2, size.height - bottomPad + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _DailyChartPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.labels != labels ||
        oldDelegate.lineColor != lineColor;
  }
}
