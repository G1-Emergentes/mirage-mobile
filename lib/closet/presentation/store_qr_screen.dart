import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../shared/widgets/mirage_components.dart';
import '../closet_module.dart';
import '../domain/closet_repository.dart';

class StoreQrScreen extends StatefulWidget {
  const StoreQrScreen({required this.module, super.key});

  final ClosetModule module;

  @override
  State<StoreQrScreen> createState() => _StoreQrScreenState();
}

class _StoreQrScreenState extends State<StoreQrScreen> {
  static final _codePattern = RegExp(
    r'^(?:mirage://qr/)?([ae]_[a-f0-9-]{36}_[a-f0-9]{64})$',
  );
  final _codeInput = TextEditingController();
  Map<String, dynamic>? _item;
  bool _busy = false;
  bool _showCamera = false;
  String? _error;

  bool get _hasCamera =>
      kIsWeb ||
      const {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }.contains(defaultTargetPlatform);

  @override
  void dispose() {
    _codeInput.dispose();
    super.dispose();
  }

  Future<void> _submit(String input) async {
    if (_busy) return;
    final code = _codePattern.firstMatch(input.trim())?.group(1);
    if (code == null) {
      setState(() => _error = 'This is not a Mirage store QR code.');
      return;
    }
    _codeInput.text = code;
    await _run(() async {
      if (code.startsWith('e_')) {
        final item = await widget.module.storeQr.exhibition(code);
        if (mounted) setState(() => _item = item);
        return;
      }
      await widget.module.storeQr.redeem(code);
      await _added('Item added to your closet.');
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _showCamera = false;
      _error = null;
      _busy = true;
    });
    try {
      await action();
    } on ClosetException catch (error) {
      if (mounted) {
        setState(() {
          _error = switch (error.code) {
            'QR_NOT_FOUND' => 'This code is invalid or unavailable.',
            'QR_ALREADY_REDEEMED' => 'Someone already redeemed this code.',
            'UNAUTHORIZED' => 'Sign in again to add this item.',
            _ => 'Could not connect. Try the same code again.',
          };
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Try again in a moment.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _added(String message) async {
    if (!mounted) return;
    await widget.module.closet.load();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final image = item?['image_url'] as String?;
    return Scaffold(
      appBar: AppBar(title: const Text('Store QR')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (item == null) ...[
            if (_hasCamera && !_showCamera)
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => setState(() => _showCamera = true),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Open camera'),
              ),
            if (_showCamera)
              AspectRatio(
                aspectRatio: 1,
                child: MobileScanner(
                  onDetect: (capture) {
                    if (!_showCamera || _busy) return;
                    for (final barcode in capture.barcodes) {
                      final value = barcode.rawValue;
                      if (barcode.format == BarcodeFormat.qrCode &&
                          value != null) {
                        _submit(value);
                        break;
                      }
                    }
                  },
                ),
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _codeInput,
              enabled: !_busy,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Paste a Mirage QR code',
              ),
              onSubmitted: _submit,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : () => _submit(_codeInput.text),
              child: const Text('Use code'),
            ),
          ] else ...[
            if (image != null && image.isNotEmpty)
              Image.network(
                image,
                height: 200,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            Text(
              item['name'] as String,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(item['description'] as String),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      await widget.module.storeQr.saveReference(
                        item['id'] as String,
                      );
                      await _added('Reference saved to your closet.');
                    }),
              child: const Text('Save to closet as reference'),
            ),
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?) ...[
            const SizedBox(height: 16),
            MirageNotice(error, error: true),
          ],
        ],
      ),
    );
  }
}
