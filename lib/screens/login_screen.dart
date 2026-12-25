import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'qr_screens.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _url = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _pair = TextEditingController();
  final _guest = TextEditingController();

  String _mode = 'creds';
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _url.text = context.read<AppState>().serverUrl;
  }

  @override
  void dispose() {
    _url.dispose();
    _user.dispose();
    _pass.dispose();
    _pair.dispose();
    _guest.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      await state.connect(
        url: _url.text,
        mode: _mode,
        username: _user.text,
        password: _pass.text,
        code: _mode == 'pair' ? _pair.text : _guest.text,
      );
      if (!mounted) return;
      showToast(context, _mode == 'guest' ? 'تم الدخول كضيف' : 'تم الاتصال بخادم HomeTube بنجاح');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _scanQr() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (!mounted || raw == null || raw.trim().isEmpty) return;
    final code = raw.trim();
    if (code.startsWith('GST-')) {
      setState(() {
        _mode = 'guest';
        _guest.text = code;
      });
      showToast(context, 'تم مسح رمز الضيف بنجاح');
    } else if (code.startsWith('HT:')) {
      final parts = code.split(':');
      final pairCode = parts.length >= 2 ? parts[1] : '';
      setState(() {
        _mode = 'pair';
        _pair.text = pairCode;
      });
      showToast(context, 'تم مسح رمز الحساب بنجاح');
    } else {
      setState(() {
        _mode = 'pair';
        _pair.text = code;
      });
      showToast(context, 'تم التقاط الرمز: $code');
    }
    if (_url.text.trim().isNotEmpty) {
      await _submit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final muted = mutedColor(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!state.online)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB91C1C),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.wifi_off, color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'لا يوجد اتصال بالشبكة حالياً',
                              style: TextStyle(color: Colors.white, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (state.reconnecting)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.amber.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'الخادم المحفوظ غير متاح حالياً، جارٍ إعادة المحاولة تلقائياً...',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      width: 64,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppTheme.red,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(Icons.play_arrow_rounded,
                          color: Colors.white, size: 34),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'HomeTube',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'سجّل الدخول للمتابعة إلى مكتبتك المحلية',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'ربط خادم HomeTube',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'شغّل خادم HomeTube على شبكتك المنزلية ثم أدخل عنوانه هنا.',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _url,
                            keyboardType: TextInputType.url,
                            textDirection: TextDirection.ltr,
                            decoration: const InputDecoration(
                              labelText: 'رابط الخادم',
                              hintText: 'http://192.168.1.50:8080',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: CustomChip(
                                  label: 'حساب',
                                  active: _mode == 'creds',
                                  onTap: () => setState(() => _mode = 'creds'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: CustomChip(
                                  label: 'كود إقران',
                                  active: _mode == 'pair',
                                  onTap: () => setState(() => _mode = 'pair'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: CustomChip(
                                  label: 'دخول ضيف',
                                  active: _mode == 'guest',
                                  onTap: () => setState(() => _mode = 'guest'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_mode == 'creds') ...[
                            TextField(
                              controller: _user,
                              textDirection: TextDirection.ltr,
                              decoration: const InputDecoration(
                                labelText: 'اسم المستخدم',
                                hintText: 'admin',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _pass,
                              obscureText: true,
                              decoration: const InputDecoration(labelText: 'كلمة المرور'),
                              onSubmitted: (_) => _submit(),
                            ),
                          ] else if (_mode == 'pair') ...[
                            TextField(
                              controller: _pair,
                              textDirection: TextDirection.ltr,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'رمز الإقران',
                                hintText: 'A1B2C3D4',
                              ),
                              onSubmitted: (_) => _submit(),
                            ),
                          ] else ...[
                            TextField(
                              controller: _guest,
                              textDirection: TextDirection.ltr,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'رمز دخول الضيف',
                                hintText: 'GST-XXXXXXXXXXXX',
                              ),
                              onSubmitted: (_) => _submit(),
                            ),
                          ],
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _loading ? null : _scanQr,
                            icon: const Icon(Icons.qr_code_scanner, size: 18),
                            label: const Text('مسح رمز QR بالكاميرا (حساب أو ضيف)'),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _error!,
                              style: const TextStyle(color: AppTheme.danger, fontSize: 13),
                            ),
                          ],
                          const SizedBox(height: 14),
                          ElevatedButton(
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Text('اتصال بالخادم'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'تُحفظ جلستك تلقائياً على هذا الجهاز، ويُعاد الاتصال عند توفر الخادم.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
