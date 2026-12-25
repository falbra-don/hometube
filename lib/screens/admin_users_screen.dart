import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'qr_screens.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  List<GuestLog> _logs = [];
  bool _loadingLogs = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  Future<void> _loadAll() async {
    final state = context.read<AppState>();
    try {
      await state.loadUsers();
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
    try {
      await state.loadAdminSettings();
    } catch (_) {}
    await _loadLogs();
  }

  Future<void> _loadLogs() async {
    if (!mounted) return;
    setState(() => _loadingLogs = true);
    final state = context.read<AppState>();
    final logs = await state.loadGuestLogs();
    if (mounted) {
      setState(() {
        _logs = logs;
        _loadingLogs = false;
      });
    }
  }

  Future<void> _openUserDialog(AppUser? existing) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _UserFormDialog(existing: existing),
    );
    if (!mounted || result != true) return;
    showToast(context, existing == null ? 'تمت إضافة المستخدم بنجاح' : 'تم تحديث بيانات المستخدم');
  }

  Future<void> _deleteUser(AppUser u) async {
    final ok = await showConfirmDialog(
      context,
      'هل تريد حذف المستخدم "${u.displayName.isEmpty ? u.username : u.displayName}" نهائياً؟',
    );
    if (!ok) return;
    try {
      await context.read<AppState>().deleteUser(u.id);
      if (mounted) showToast(context, 'تم حذف المستخدم');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _generatePairCode(AppUser u) async {
    try {
      final code = await context.read<AppState>().generatePairCode(u.id);
      if (mounted) showToast(context, 'تم إنشاء كود إقران جديد: $code');
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _showGuestQr() async {
    try {
      final token = await context.read<AppState>().getGuestQr();
      if (!mounted) return;
      if (token.isEmpty) {
        showToast(context, 'لم يتم استلام رمز الضيف من الخادم', error: true);
        return;
      }
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => QrDisplayScreen(title: 'رمز QR للضيف', payload: token, label: token),
      ));
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _rotateGuestQr() async {
    final ok = await showConfirmDialog(
      context,
      'تغيير رمز الضيف سيوقف دخول الضيوف السابقين فوراً. هل تريد المتابعة؟',
      yesLabel: 'تغيير الرمز',
    );
    if (!ok) return;
    try {
      final token = await context.read<AppState>().rotateGuestQr();
      if (!mounted) return;
      showToast(context, 'تم تجديد رمز الضيف بنجاح');
      if (token.isNotEmpty) {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) =>
              QrDisplayScreen(title: 'رمز QR الجديد للضيف', payload: token, label: token),
        ));
      }
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final muted = mutedColor(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المستخدمين', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'إضافة مستخدم جديد',
            icon: const Icon(Icons.person_add_alt_1),
            onPressed: () => _openUserDialog(null),
          ),
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: _loadAll,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: SwitchListTile(
                title: const Text('حفظ السجلات والإحصائيات (السجل)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text(
                  'معطّل افتراضياً: لن يُحفظ أي سجل مشاهدة ولن تعمل تقارير الآباء إلا بعد تفعيله',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
                value: state.historyEnabled,
                onChanged: (v) async {
                  try {
                    await state.setHistoryEnabled(v);
                    if (mounted) {
                      showToast(
                          context,
                          v
                              ? 'تم تفعيل حفظ السجل والإحصائيات'
                              : 'تم إيقاف حفظ السجل');
                    }
                  } catch (e) {
                    if (mounted) showToast(context, e.toString(), error: true);
                  }
                },
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('دخول الضيوف عبر QR',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 4),
                    Text(
                      'عرض رمز QR للضيف أو تغييره لإيقاف دخول الضيوف السابقين فوراً',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _showGuestQr,
                            child: const Text('عرض QR الضيف'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(foregroundColor: AppTheme.danger),
                            onPressed: _rotateGuestQr,
                            child: const Text('تغيير الرمز'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text('المستخدمون',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openUserDialog(null),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('مستخدم جديد'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (state.users.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('لا يوجد مستخدمون.', style: TextStyle(color: muted)),
              )
            else
              ...state.users.map((u) {
                final isSelf = state.user?.id == u.id;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u.displayName.isEmpty ? u.username : u.displayName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  Text('@${u.username}',
                                      style: TextStyle(fontSize: 12, color: muted)),
                                ],
                              ),
                            ),
                            CustomChip(label: u.role),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text('كود الإقران: ',
                                style: TextStyle(fontSize: 12, color: muted)),
                            Expanded(
                              child: Text(
                                u.pairCode ?? 'غير مفعّل',
                                style: const TextStyle(
                                    fontFamily: 'monospace', fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (u.pairCode != null && u.pairCode!.isNotEmpty)
                              IconButton(
                                tooltip: 'عرض QR',
                                icon: const Icon(Icons.qr_code_2),
                                onPressed: () {
                                  Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => QrDisplayScreen(
                                      title: 'رمز QR للحساب',
                                      payload: 'HT:${u.pairCode}',
                                      label: u.pairCode!,
                                    ),
                                  ));
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: () => _generatePairCode(u),
                              child: const Text('تجديد الكود'),
                            ),
                            OutlinedButton(
                              onPressed: () => _openUserDialog(u),
                              child: const Text('تعديل'),
                            ),
                            if (!isSelf && !u.isAdmin)
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.danger),
                                onPressed: () => _deleteUser(u),
                                child: const Text('حذف'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const Divider(height: 28),
            Row(
              children: [
                const Expanded(
                  child: Text('سجل الضيوف',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                TextButton.icon(
                  onPressed: _loadingLogs ? null : _loadLogs,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('تحديث السجل'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (_loadingLogs)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_logs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('لا توجد عمليات دخول للضيوف بعد.',
                    style: TextStyle(color: muted, fontSize: 13)),
              )
            else
              ..._logs.map((g) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.person_outline),
                      title: Text('ضيف · ${g.ip}'),
                      subtitle: Text(state.formatDateTime(g.loggedInAt),
                          style: TextStyle(fontSize: 11, color: muted)),
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}

class _UserFormDialog extends StatefulWidget {
  final AppUser? existing;
  const _UserFormDialog({this.existing});

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  late final TextEditingController _displayName;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _currentPassword;
  late String _role;
  bool _saving = false;
  String? _error;

  bool get _editingAdmin => widget.existing?.isAdmin ?? false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _displayName = TextEditingController(text: e?.displayName ?? '');
    _username = TextEditingController(text: e?.username ?? '');
    _password = TextEditingController();
    _currentPassword = TextEditingController();
    final r = e?.role ?? 'user';
    _role = const ['user', 'parent', 'admin', 'guest'].contains(r) ? r : 'user';
  }

  @override
  void dispose() {
    _displayName.dispose();
    _username.dispose();
    _password.dispose();
    _currentPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppState>().saveUser(
            editId: widget.existing?.id,
            displayName: _displayName.text,
            username: _username.text,
            role: _role,
            password: _password.text,
            currentPassword: _currentPassword.text,
          );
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
    return AlertDialog(
      title: Text(widget.existing == null ? 'إضافة مستخدم جديد' : 'تعديل بيانات المستخدم'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _displayName,
              enabled: !_editingAdmin,
              decoration: const InputDecoration(
                labelText: 'الاسم الظاهر',
                hintText: 'مثال: أحمد',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _username,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(
                labelText: 'اسم المستخدم',
                hintText: 'ahmed',
              ),
            ),
            if (_editingAdmin) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _currentPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'كلمة المرور الحالية',
                  helperText: 'مطلوبة فقط عند تغيير كلمة مرور المدير',
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'كلمة المرور الجديدة',
                hintText: widget.existing == null ? '4 أحرف على الأقل' : 'اتركها فارغة إن لم ترغب بتغييرها',
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _role,
              decoration: const InputDecoration(labelText: 'الصلاحية'),
              onChanged: _editingAdmin ? null : (v) => setState(() => _role = v ?? 'user'),
              items: const [
                DropdownMenuItem(value: 'user', child: Text('مستخدم (مشاهدة + إعجاب)')),
                DropdownMenuItem(value: 'parent', child: Text('أب (عرض الإحصائيات)')),
                DropdownMenuItem(value: 'admin', child: Text('مدير (تحكم كامل)')),
                DropdownMenuItem(value: 'guest', child: Text('ضيف (دخول عبر QR)')),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
            ],
            const SizedBox(height: 4),
            Text('كلمة مرور المدير الحالية مطلوبة عند تغييرها.',
                style: TextStyle(fontSize: 11, color: muted)),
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
              : const Text('حفظ المستخدم'),
        ),
      ],
    );
  }
}
