import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';

import '../../shared/widgets/mirage_components.dart';
import '../domain/closet_repository.dart';
import '../domain/garment.dart';
import '../infrastructure/store_qr_api.dart';
import 'closet_widgets.dart';

class StoreManagementScreen extends StatefulWidget {
  const StoreManagementScreen({super.key, required this.api});

  final StoreQrApi api;

  @override
  State<StoreManagementScreen> createState() => _StoreManagementScreenState();
}

class _StoreManagementScreenState extends State<StoreManagementScreen> {
  static const _categories = [
    'TOP',
    'BOTTOM',
    'ONE_PIECE',
    'OUTERWEAR',
    'FOOTWEAR',
    'ACCESSORY',
  ];
  final _form = GlobalKey<FormState>();
  final _storeName = TextEditingController();
  final _sku = TextEditingController();
  final _name = TextEditingController();
  final _description = TextEditingController();
  List<Map<String, dynamic>>? _stores;
  String? _storeId;
  String _category = _categories.first;
  PickedPhoto? _photo;
  Map<String, dynamic>? _publishedItem;
  Map<String, dynamic>? _qr;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _storeName.dispose();
    _sku.dispose();
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ClosetException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error.code) {
          'INVALID_PHOTO' => 'Choose a JPEG or PNG photo up to 5 MB.',
          'PHOTO_STORAGE_NOT_CONFIGURED' =>
            'Catalog photo storage is not configured.',
          'PHOTO_UPLOAD_FAILED' =>
            'Could not upload the catalog photo. Try again.',
          'UNAUTHORIZED' => 'Sign in again to manage your store.',
          'STORE_LIST_ROUTE_UNAVAILABLE' =>
            'My Store requires the updated gateway and Store Catalog service.',
          'NETWORK' => 'Could not reach Store Catalog. Check your API connection.',
          'STORE_NOT_FOUND' =>
            'This store is no longer available to your account.',
          'SKU_ALREADY_EXISTS' =>
            'That SKU is already in this store. Enter a different SKU.',
          _ =>
            error.message.isNotEmpty
                ? error.message
                : 'Could not complete the request. Try again.',
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not complete the request. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() => _run(() async {
    final stores = await widget.api.ownedStores();
    if (!mounted) return;
    setState(() {
      _stores = stores;
      _storeId = stores.firstOrNull?['id'] as String?;
    });
  });

  Future<void> _createStore() => _run(() async {
    final name = _storeName.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a store name.');
      return;
    }
    final store = await widget.api.createStore(name);
    if (!mounted) return;
    setState(() {
      _stores = [...?_stores, store];
      _storeId = store['id'] as String;
      _storeName.clear();
    });
  });

  Future<void> _choosePhoto() => _run(() async {
    final picked = await pickPhoto(ImageSource.gallery);
    if (picked == null || !mounted) return;
    if (picked.bytes.length > 5 * 1024 * 1024 ||
        picked.contentType == 'image/webp') {
      throw const ClosetException('INVALID_PHOTO');
    }
    setState(() => _photo = picked);
  });

  Future<void> _publish() async {
    final store = _storeId;
    if (store == null || !_form.currentState!.validate()) return;
    final sku = _sku.text.trim();
    final photo = _photo;
    final item = {
      'name': _name.text.trim(),
      'description': _description.text.trim(),
      'category': _category,
    };
    await _run(() async {
      if (photo != null) {
        item['image_url'] = await widget.api.uploadCatalogPhoto(
          store,
          photo.bytes,
          photo.contentType,
        );
      }
      if (!mounted) return;
      final result = await widget.api.publishItem(store, sku, item);
      if (!mounted) return;
      setState(() {
        _publishedItem = result;
        _sku.clear();
        _name.clear();
        _description.clear();
        _photo = null;
      });
    });
  }

  Future<void> _generateQr(String id) => _run(() async {
    final qr = await widget.api.issueExhibitionQr(id);
    if (mounted) setState(() => _qr = qr);
  });

  Widget _field(
    TextEditingController controller,
    String label,
    int max, {
    bool sku = false,
  }) => TextFormField(
    controller: controller,
    enabled: !_busy,
    maxLength: max,
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      final input = (value ?? '').trim();
      if (input.isEmpty) return 'Enter $label.';
      if (sku && !RegExp(r'^[A-Za-z0-9_.-]{1,64}$').hasMatch(input)) {
        return 'Use letters, numbers, periods, underscores or hyphens.';
      }
      return null;
    },
  );

  @override
  Widget build(BuildContext context) {
    final stores = _stores;
    final item = _publishedItem;
    final qr = _qr;
    return Scaffold(
      appBar: AppBar(title: const Text('My Store')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?) MirageNotice(error, error: true),
          if (stores == null && !_busy)
            OutlinedButton(onPressed: _load, child: const Text('Try again')),
          if (stores != null && stores.isEmpty) ...[
            TextField(
              controller: _storeName,
              enabled: !_busy,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Store name'),
            ),
            FilledButton(
              onPressed: _busy ? null : _createStore,
              child: const Text('Create store'),
            ),
          ],
          if (stores != null && stores.isNotEmpty && item == null) ...[
            DropdownButtonFormField<String>(
              initialValue: _storeId,
              decoration: const InputDecoration(labelText: 'Store'),
              items: [
                for (final store in stores)
                  DropdownMenuItem(
                    value: store['id'] as String,
                    child: Text(store['name'] as String),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _storeId = value),
            ),
            const SizedBox(height: 16),
            Form(
              key: _form,
              child: Column(
                children: [
                  _field(_sku, 'SKU', 64, sku: true),
                  _field(_name, 'Product name', 120),
                  _field(_description, 'Description', 1000),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final category in _categories)
                        DropdownMenuItem(
                          value: category,
                          child: Text(humanize(category)),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _category = value!),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_photo case final photo?)
              Image.memory(photo.bytes, height: 180, fit: BoxFit.contain),
            OutlinedButton.icon(
              onPressed: _busy ? null : _choosePhoto,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(_photo == null ? 'Upload photo' : 'Change photo'),
            ),
            FilledButton(
              onPressed: _busy ? null : _publish,
              child: const Text('Publish product'),
            ),
          ],
          if (item != null) ...[
            Text(
              '${item['name']} published',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (qr == null)
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _generateQr(item['id'] as String),
                child: const Text('Generate exhibition QR'),
              )
            else ...[
              Center(
                child: SvgPicture.string(
                  qr['qr_svg'] as String,
                  width: 220,
                  height: 220,
                ),
              ),
              OutlinedButton(
                onPressed: () => Clipboard.setData(
                  ClipboardData(text: qr['payload'] as String),
                ),
                child: const Text('Copy QR code'),
              ),
            ],
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _publishedItem = null;
                      _qr = null;
                      _error = null;
                    }),
              child: const Text('Add another product'),
            ),
          ],
        ],
      ),
    );
  }
}
