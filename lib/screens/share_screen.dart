import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../categories.dart';
import '../cover_image.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/address_picker.dart';
import '../widgets/diet_tags.dart';

class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _portions = TextEditingController(text: '4');
  final _allergens = TextEditingController();
  String _kind = 'ana';
  String _coverId = 'ev';
  String? _coverPath;
  String _pickupWindow = '18:00 - 20:30';
  final Set<String> _tags = {};
  UserAddress? _address;
  bool _picking = false;

  static const _windows = <String>[
    '12:00 - 14:00',
    '14:00 - 16:00',
    '16:00 - 18:00',
    '18:00 - 20:30',
    '19:00 - 21:00',
    '22:00 - 01:00',
  ];

  @override
  void initState() {
    super.initState();
    final browse = widget.store.browseAddress;
    if (!browse.fromGps && browse.city.isNotEmpty) {
      _address = browse;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _portions.dispose();
    _allergens.dispose();
    super.dispose();
  }

  Future<void> _pickAddress() async {
    final selected = await showAddressPicker(
      context,
      mode: AddressPickerMode.share,
      initial: _address,
    );
    if (selected != null) setState(() => _address = selected);
  }

  Future<void> _pickCover(ImageSource source) async {
    if (_picking) return;
    setState(() => _picking = true);
    final path = await pickAndPersistCover(source);
    if (!mounted) return;
    setState(() => _picking = false);
    if (path == null) {
      await showCoverPickError(context);
      return;
    }
    setState(() => _coverPath = path);
  }

  void _clearPhoto() => setState(() => _coverPath = null);

  void _submit() {
    final address = _address;
    if (address == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce teslimat kapısı adresini seç.')),
      );
      return;
    }
    final error = widget.store.shareMeal(
      title: _title.text,
      description: _description.text,
      price: double.tryParse(_price.text.replaceAll(',', '.')) ?? 0,
      portions: int.tryParse(_portions.text) ?? 0,
      kind: _kind,
      address: address,
      pickupWindow: _pickupWindow,
      allergens: _allergens.text,
      coverId: _coverId,
      coverPath: _coverPath ?? '',
      tags: _tags.toList(),
    );
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    _title.clear();
    _description.clear();
    _price.clear();
    _allergens.clear();
    setState(() {
      _coverId = 'ev';
      _coverPath = null;
      _pickupWindow = '18:00 - 20:30';
      _tags.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('İlan cihazına kaydedildi. Mutfak panelinden yönetebilirsin.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = mealCategories.where((item) => item.id != 'all').toList();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
        children: [
          Text('Yemek Paylaş', style: brandTitle(context)),
          const SizedBox(height: 6),
          Text('Aşçı: ${widget.store.displayName}', style: const TextStyle(color: inkSoft)),
          const SizedBox(height: 16),
          const Text('Kapak görseli', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          CoverPreviewBox(coverId: _coverId, coverPath: _coverPath, height: 150),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: _picking ? null : () => _pickCover(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text("Galeriden seç"),
              ),
              FilledButton.tonalIcon(
                onPressed: _picking ? null : () => _pickCover(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Kamerayla çek'),
              ),
              if (_coverPath != null)
                TextButton.icon(
                  onPressed: _clearPhoto,
                  icon: const Icon(Icons.hide_image_outlined),
                  label: const Text('Fotoğrafı kaldır'),
                ),
            ],
          ),
          if (_picking)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(color: brand),
            ),
          const SizedBox(height: 8),
          const Text(
            'Fotoğraf alınamazsa hazır kapak seti kullanılır.',
            style: TextStyle(color: inkSoft, fontSize: 12),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: coverPresets.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cover = coverPresets[index];
                final selected = cover.id == _coverId && (_coverPath == null || _coverPath!.isEmpty);
                return InkWell(
                  onTap: () => setState(() {
                    _coverId = cover.id;
                    // Keep custom photo if present; preset is fallback metadata.
                  }),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 120,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: selected ? brand : const Color(0x22000000), width: selected ? 2 : 1),
                      gradient: LinearGradient(
                        colors: [
                          Color(cover.colors.first),
                          Color(cover.colors.last),
                        ],
                      ),
                    ),
                    alignment: Alignment.bottomLeft,
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      cover.label,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Yemek adı')),
          TextField(controller: _description, decoration: const InputDecoration(labelText: 'Açıklama'), maxLines: 3),
          TextField(
            controller: _allergens,
            decoration: const InputDecoration(
              labelText: 'İçindekiler / alerjen uyarısı',
              hintText: 'Örn: glüten, süt, ceviz',
            ),
          ),
          const SizedBox(height: 10),
          const Text('Beslenme / alerjen etiketleri', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          DietTagPicker(
            selected: _tags,
            onChanged: (value) => setState(() {
              _tags
                ..clear()
                ..addAll(value);
            }),
          ),
          TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Porsiyon fiyatı (₺)')),
          TextField(controller: _portions, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Porsiyon')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: [
              for (final item in categories) DropdownMenuItem(value: item.id, child: Text(item.label)),
            ],
            onChanged: (value) => setState(() => _kind = value ?? 'ana'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _pickupWindow,
            decoration: const InputDecoration(labelText: 'Gel-al saat aralığı'),
            items: [
              for (final window in _windows) DropdownMenuItem(value: window, child: Text(window)),
            ],
            onChanged: (value) => setState(() => _pickupWindow = value ?? _pickupWindow),
          ),
          const SizedBox(height: 14),
          const Text('Teslimat kapısı', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickAddress,
            icon: const Icon(Icons.home_work_outlined),
            label: Text(_address?.fullLabel ?? 'İl → İlçe → Mahalle seç / haritadan işaretle'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Kapı adresi yalnızca kapora ödeyen müşteriye açılır.',
            style: TextStyle(color: inkSoft, fontSize: 12),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _submit,
            style: FilledButton.styleFrom(backgroundColor: brand, minimumSize: const Size.fromHeight(48)),
            child: const Text('İlanı Kaydet'),
          ),
        ],
      ),
    );
  }
}
