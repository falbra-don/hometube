import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../theme.dart';
import '../widgets.dart';

class QrDisplayScreen extends StatelessWidget {
  final String title;
  final String payload;
  final String label;

  const QrDisplayScreen({
    super.key,
    required this.title,
    required this.payload,
    required this.label,
  });

  Future<String?> _writePng() async {
    final painter = QrPainter(
      data: payload,
      version: QrVersions.auto,
      gapless: true,
      color: const Color(0xFF000000),
      emptyColor: const Color(0xFFFFFFFF),
    );
    final data = await painter.toImageData(600, format: ui.ImageByteFormat.png);
    if (data == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/hometube-qr-${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  }

  Future<void> _save(BuildContext context) async {
    try {
      final path = await _writePng();
      if (!context.mounted) return;
      if (path == null) {
        showToast(context, 'تعذر إنشاء صورة QR', error: true);
      } else {
        showToast(context, 'تم حفظ صورة QR: $path');
      }
    } catch (e) {
      if (context.mounted) showToast(context, 'تعذر حفظ الصورة: $e', error: true);
    }
  }

  Future<void> _share(BuildContext context) async {
    try {
      final path = await _writePng();
      if (path != null) {
        await Share.shareXFiles([XFile(path)], text: label, subject: title);
      } else {
        await Clipboard.setData(ClipboardData(text: label));
        if (context.mounted) showToast(context, 'تم نسخ الرمز');
      }
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: label));
      if (context.mounted) showToast(context, 'تم نسخ الرمز للمشاركة');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: QrImageView(
                        data: payload,
                        version: QrVersions.auto,
                        size: 220,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SelectableText(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                          fontSize: 15),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'امسح الرمز من تطبيق HomeTube لتسجيل الدخول مباشرة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: mutedColor(context)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _save(context),
                      child: const Text('حفظ'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _share(context),
                      child: const Text('مشاركة'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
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
                if (_handled) return;
                final barcodes = capture.barcodes;
                if (barcodes.isEmpty) return;
                final code = barcodes.first.rawValue;
                if (code == null || code.trim().isEmpty) return;
                _handled = true;
                Navigator.of(context).pop(code.trim());
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'وجّه الكاميرا نحو رمز QR للحساب أو الضيف...',
                textAlign: TextAlign.center,
                style: TextStyle(color: mutedColor(context)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
