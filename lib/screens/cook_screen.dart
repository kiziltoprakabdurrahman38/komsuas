import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../cover_image.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/address_picker.dart';
import '../widgets/diet_tags.dart';
import '../widgets/notification_banner.dart';
import '../widgets/order_messages.dart';
import '../widgets/reason_sheet.dart';

class CookScreen extends StatefulWidget {
  const CookScreen({super.key, required this.store, this.onShareTap});

  final AppStore store;
  final VoidCallback? onShareTap;

  @override
  State<CookScreen> createState() => _CookScreenState();
}

class _CookScreenState extends State<CookScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    widget.store.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.store.removeListener(_onFocus);
    _tabs.dispose();
    super.dispose();
  }

  void _onFocus() {
    final focus = widget.store.focusOrderId;
    if (focus == null) return;
    final cookIds = widget.store.cookOrders().map((o) => o.id).toSet();
    if (cookIds.contains(focus) && _tabs.index != 1) {
      _tabs.animateTo(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Mutfak Yönetimi', style: brandTitle(context)),
                          const SizedBox(height: 4),
                          Text(
                            '${store.cookListings.length} ilan · ${store.cookOrders().where((o) => !o.delivered && !o.cancelled).length} açık sipariş',
                            style: const TextStyle(color: inkSoft),
                          ),
                        ],
                      ),
                    ),
                    NotificationBellButton(store: store),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: _EarningsRow(earnings: store.kitchenEarnings),
              ),
              TabBar(
                controller: _tabs,
                labelColor: brandDeep,
                indicatorColor: brand,
                tabs: const [
                  Tab(text: 'İlanlarım'),
                  Tab(text: 'Gelen siparişler'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _ListingsPane(store: store, bottomInset: bottomInset, onShareTap: widget.onShareTap),
                    _OrdersPane(store: store, bottomInset: bottomInset),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ListingsPane extends StatelessWidget {
  const _ListingsPane({required this.store, required this.bottomInset, this.onShareTap});

  final AppStore store;
  final double bottomInset;
  final VoidCallback? onShareTap;

  static const _windows = <String>[
    '12:00 - 14:00',
    '14:00 - 16:00',
    '16:00 - 18:00',
    '18:00 - 20:30',
    '18:30 - 21:00',
    '19:00 - 21:00',
    '22:00 - 01:00',
  ];

  Future<void> _editFull(BuildContext context, Meal meal) async {
    final title = TextEditingController(text: meal.title);
    final description = TextEditingController(text: meal.description);
    final price = TextEditingController(text: meal.price.toStringAsFixed(0));
    final portions = TextEditingController(text: '${meal.portions}');
    final allergens = TextEditingController(text: meal.allergens);
    var window = meal.pickupWindow;
    if (!_windows.contains(window)) window = _windows.first;
    var coverId = meal.coverId;
    var coverPath = meal.coverPath;
    final tags = {...meal.tags};
    var picking = false;
    var address = UserAddress(
      city: meal.city,
      district: meal.district,
      neighborhood: meal.neighborhood,
      lat: meal.lat,
      lng: meal.lng,
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            final inset = MediaQuery.viewInsetsOf(context).bottom;
            return AnimatedPadding(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: inset),
              child: AlertDialog(
                title: const Text('İlanı düzenle'),
                content: SizedBox(
                  width: 420,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(controller: title, decoration: const InputDecoration(labelText: 'Yemek adı')),
                        const SizedBox(height: 8),
                        TextField(
                          controller: description,
                          maxLines: 3,
                          decoration: const InputDecoration(labelText: 'Açıklama'),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: price,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Fiyat (₺)'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: portions,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Porsiyon'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: window,
                          decoration: const InputDecoration(labelText: 'Gel-al saat aralığı'),
                          items: [
                            for (final item in _windows) DropdownMenuItem(value: item, child: Text(item)),
                          ],
                          onChanged: (value) => setDialog(() => window = value ?? window),
                        ),
                        const SizedBox(height: 8),
                        TextField(controller: allergens, decoration: const InputDecoration(labelText: 'Alerjen notu')),
                        const SizedBox(height: 8),
                        DietTagPicker(
                          selected: tags,
                          onChanged: (value) => setDialog(() {
                            tags
                              ..clear()
                              ..addAll(value);
                          }),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(address.fullLabel, style: const TextStyle(color: inkSoft, fontSize: 12)),
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final selected = await showAddressPicker(
                              context,
                              mode: AddressPickerMode.share,
                              initial: address,
                            );
                            if (selected != null) setDialog(() => address = selected);
                          },
                          icon: const Icon(Icons.place_outlined),
                          label: const Text('Konum / mahalle güncelle'),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Kapak', style: Theme.of(context).textTheme.labelLarge),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final cover in coverPresets)
                              ChoiceChip(
                                label: Text(cover.label),
                                selected: coverId == cover.id && coverPath.isEmpty,
                                onSelected: (_) => setDialog(() {
                                  coverId = cover.id;
                                  coverPath = '';
                                }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: picking
                                  ? null
                                  : () async {
                                      setDialog(() => picking = true);
                                      final path = await pickAndPersistCover(ImageSource.gallery);
                                      setDialog(() => picking = false);
                                      if (path != null) {
                                        setDialog(() => coverPath = path);
                                      }
                                    },
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Galeriden'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: picking
                                  ? null
                                  : () async {
                                      setDialog(() => picking = true);
                                      final path = await pickAndPersistCover(ImageSource.camera);
                                      setDialog(() => picking = false);
                                      if (path != null) {
                                        setDialog(() => coverPath = path);
                                      }
                                    },
                              icon: const Icon(Icons.photo_camera_outlined),
                              label: const Text('Kamera'),
                            ),
                          ],
                        ),
                        if (coverPath.isNotEmpty)
                          TextButton(
                            onPressed: () => setDialog(() => coverPath = ''),
                            child: const Text('Özel fotoğrafı kaldır'),
                          ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kaydet')),
                ],
              ),
            );
          },
        );
      },
    );

    if (ok == true) {
      final error = store.updateListing(
        meal,
        title: title.text,
        description: description.text,
        price: double.tryParse(price.text.replaceAll(',', '.')) ?? 0,
        portions: int.tryParse(portions.text) ?? meal.portions,
        pickupWindow: window,
        allergens: allergens.text,
        coverId: coverId,
        coverPath: coverPath,
        tags: tags.toList(),
        address: address,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error ?? 'İlan güncellendi.')),
        );
      }
    }
    title.dispose();
    description.dispose();
    price.dispose();
    portions.dispose();
    allergens.dispose();
  }

  Future<void> _delete(BuildContext context, Meal meal) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İlanı sil'),
        content: Text('${meal.title} kalıcı olarak silinecek. Emin misin?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final error = store.deleteListing(meal);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'İlan silindi.')),
      );
    }
  }

  Future<void> _reactivate(BuildContext context, Meal meal) async {
    final portions = TextEditingController(text: meal.portions > 0 ? '${meal.portions}' : '4');
    var window = meal.pickupWindow;
    if (!_windows.contains(window)) window = _windows.first;
    final tags = {...meal.tags};
    final allergens = TextEditingController(text: meal.allergens);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            return AlertDialog(
              title: const Text('Tekrar yayına al'),
              content: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: portions,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Porsiyon'),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: window,
                        decoration: const InputDecoration(labelText: 'Gel-al saat aralığı'),
                        items: [
                          for (final item in _windows) DropdownMenuItem(value: item, child: Text(item)),
                        ],
                        onChanged: (value) => setDialog(() => window = value ?? window),
                      ),
                      const SizedBox(height: 8),
                      TextField(controller: allergens, decoration: const InputDecoration(labelText: 'Alerjen notu')),
                      const SizedBox(height: 8),
                      DietTagPicker(
                        selected: tags,
                        onChanged: (value) => setDialog(() {
                          tags
                            ..clear()
                            ..addAll(value);
                        }),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yayına al')),
              ],
            );
          },
        );
      },
    );
    if (ok == true) {
      final error = store.reactivateListing(
        meal,
        portions: int.tryParse(portions.text) ?? 0,
        pickupWindow: window,
        tags: tags.toList(),
        allergens: allergens.text,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error ?? 'İlan tekrar yayında.')),
        );
      }
    }
    portions.dispose();
    allergens.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listings = store.cookListings;
    if (listings.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Henüz kendi ilanın yok.\nYemek Paylaş ile mutfağını aç.',
                textAlign: TextAlign.center,
                style: TextStyle(color: inkSoft, height: 1.4),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: onShareTap,
                style: FilledButton.styleFrom(backgroundColor: brand),
                child: const Text('Yemek paylaş'),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset),
      itemCount: listings.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final meal = listings[index];
        final expired = meal.pickupExpired;
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: MealCoverVisual(meal: meal, height: 72, borderRadius: 12),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(meal.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(
                        '${meal.publicPlaceLabel} · ${meal.pickupWindow}${meal.paused || meal.portions <= 0 ? ' · Yayında değil' : ''}${expired ? ' · Süre doldu' : ''}',
                        style: const TextStyle(color: inkSoft, fontSize: 12),
                      ),
                      DietTagWrap(tags: meal.tags, allergens: meal.allergens, compact: true),
                      const SizedBox(height: 6),
                      Text(
                        '${meal.portions} porsiyon · ${meal.price.toStringAsFixed(0)} ₺',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: brandDeep),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () => _editFull(context, meal),
                            child: const Text('Düzenle'),
                          ),
                          if (meal.isLive && !expired)
                            TextButton(
                              onPressed: () {
                                store.setListingPaused(meal, true);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('İlan duraklatıldı.')),
                                );
                              },
                              child: const Text('Duraklat'),
                            ),
                          if (!meal.isLive || expired)
                            FilledButton(
                              onPressed: () => _reactivate(context, meal),
                              style: FilledButton.styleFrom(backgroundColor: brand),
                              child: Text(expired ? 'Saati güncelle / yayına al' : 'Tekrar yayına al'),
                            ),
                          TextButton(
                            onPressed: () => _delete(context, meal),
                            child: const Text('Sil', style: TextStyle(color: Color(0xFF991B1B))),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OrdersPane extends StatefulWidget {
  const _OrdersPane({required this.store, required this.bottomInset});

  final AppStore store;
  final double bottomInset;

  @override
  State<_OrdersPane> createState() => _OrdersPaneState();
}

class _OrdersPaneState extends State<_OrdersPane> {
  String _filter = 'preparing';
  final _keys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_scrollToFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
  }

  @override
  void dispose() {
    widget.store.removeListener(_scrollToFocus);
    super.dispose();
  }

  void _scrollToFocus() {
    final id = widget.store.focusOrderId;
    if (id == null) return;
    final key = _keys[id];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        alignment: 0.15,
      );
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (mounted) widget.store.clearFocusOrder();
      });
    }
  }

  Color _chipBg(LocalOrder order) {
    if (order.cancelled) return const Color(0xFFFEE2E2);
    if (order.delivered) return const Color(0xFFD1FAE5);
    if (order.awaitingPickup) return const Color(0xFFDBEAFE);
    return const Color(0xFFFEF3C7);
  }

  Color _chipFg(LocalOrder order) {
    if (order.cancelled) return const Color(0xFF991B1B);
    if (order.delivered) return brandDeep;
    if (order.awaitingPickup) return const Color(0xFF1D4ED8);
    return const Color(0xFF92400E);
  }

  Future<void> _verify(LocalOrder order) async {
    final field = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Teslim kodunu doğrula'),
          content: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kapıda tahsil: ${order.cashDue.toStringAsFixed(0)} ₺ (%70)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: field,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: '6 haneli kod'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Teslim et')),
          ],
        );
      },
    );
    if (ok != true || !mounted) {
      field.dispose();
      return;
    }
    final matched = await widget.store.confirmDelivery(order, field.text);
    field.dispose();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          matched
              ? 'Teslim edildi. Kapıda ${order.cashDue.toStringAsFixed(0)} ₺ tahsil kaydedildi.'
              : 'Kod eşleşmedi.',
        ),
      ),
    );
  }

  Future<void> _reject(LocalOrder order) async {
    final reason = await showReasonPicker(
      context,
      title: 'Siparişi reddet',
      subtitle: '${order.deposit.toStringAsFixed(0)} ₺ kapora müşteri cüzdanına iade edilir.',
      reasons: cookRejectReasons,
      confirmLabel: 'Reddet',
    );
    if (reason == null || !mounted) return;
    final error = await widget.store.cancelOrder(order, reason: reason, byCook: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Sipariş reddedildi, kapora iade edildi.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    if (store.cookListings.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + widget.bottomInset),
          child: const Text(
            'Henüz size ait bir yemek ilanı bulunmuyor. Paylaş sekmesinden yemek ekleyerek sipariş almaya başlayabilirsiniz.',
            textAlign: TextAlign.center,
            style: TextStyle(color: inkSoft, height: 1.45),
          ),
        ),
      );
    }
    final filters = <(String, String)>[
      ('preparing', 'Hazırlanıyor'),
      ('ready', 'Teslime hazır'),
      ('delivered', 'Teslim'),
      ('cancelled', 'İptal'),
      ('all', 'Tümü'),
    ];
    final rows = store.cookOrders(status: _filter);
    final focusId = store.focusOrderId;

    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            scrollDirection: Axis.horizontal,
            itemCount: filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final (id, label) = filters[index];
              final selected = _filter == id;
              return ChoiceChip(
                label: Text(label),
                selected: selected,
                onSelected: (_) => setState(() => _filter = id),
                selectedColor: brand.withValues(alpha: 0.18),
              );
            },
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + widget.bottomInset),
                    child: const Text(
                      'Bu durumda sipariş yok.',
                      style: TextStyle(color: inkSoft),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + widget.bottomInset),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final order = rows[index];
                    final key = _keys.putIfAbsent(order.id, GlobalKey.new);
                    final highlighted = focusId == order.id;
                    return Material(
                      key: key,
                      color: highlighted ? const Color(0xFFD1FAE5) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(order.mealTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _chipBg(order),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    order.statusLabel,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _chipFg(order)),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${order.portions} porsiyon · Kapora ${order.deposit.toStringAsFixed(0)} ₺ · Kapıda ${order.cashDue.toStringAsFixed(0)} ₺',
                              style: const TextStyle(color: inkSoft),
                            ),
                            if (order.userAddressLabel.isNotEmpty)
                              Text(order.userAddressLabel, style: const TextStyle(color: inkSoft, fontSize: 12)),
                            if (order.note.isNotEmpty)
                              Text(
                                'Sipariş notu: ${order.note}',
                                style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700),
                              ),
                            if (order.cancelled && order.cancelReason.isNotEmpty)
                              Text(
                                'Sebep: ${order.cancelReason}',
                                style: const TextStyle(color: Color(0xFF991B1B), fontWeight: FontWeight.w700),
                              ),
                            if (!order.cancelled) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Kod ${order.code}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Kopyala',
                                    onPressed: () async {
                                      await Clipboard.setData(ClipboardData(text: order.code));
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Kod kopyalandı.')),
                                        );
                                      }
                                    },
                                    icon: const Icon(Icons.copy_rounded, size: 18),
                                  ),
                                ],
                              ),
                            ],
                            if (!order.cancelled) ...[
                              const SizedBox(height: 10),
                              OrderQuickChat(store: store, order: order, fromCook: true),
                            ],
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (order.canAdvance)
                                  FilledButton(
                                    onPressed: () async {
                                      final error = await store.markReady(order);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text(error ?? 'Teslime hazır işaretlendi.')),
                                        );
                                      }
                                    },
                                    style: FilledButton.styleFrom(backgroundColor: brand),
                                    child: const Text('Teslime hazır'),
                                  ),
                                if (order.awaitingPickup || order.canAdvance)
                                  OutlinedButton(
                                    onPressed: () => _verify(order),
                                    child: const Text('Kod ile teslim'),
                                  ),
                                if (order.canRejectByCook)
                                  TextButton(
                                    onPressed: () => _reject(order),
                                    child: const Text('Reddet'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _EarningsRow extends StatelessWidget {
  const _EarningsRow({required this.earnings});

  final KitchenEarnings earnings;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _EarnCard(
                label: 'Toplam kazanç',
                value: '${earnings.earned.toStringAsFixed(0)} ₺',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _EarnCard(
                label: 'Kapora (%30)',
                value: '${earnings.depositCollected.toStringAsFixed(0)} ₺',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _EarnCard(
                label: 'Kapıda (%70)',
                value: '${earnings.cashCollected.toStringAsFixed(0)} ₺',
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _EarnCard(
                label: 'Bekleyen kapora',
                value: '${earnings.pendingDeposit.toStringAsFixed(0)} ₺',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _EarnCard(
                label: 'Kapıda bekleyen',
                value: '${earnings.cashAtDoor.toStringAsFixed(0)} ₺',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EarnCard extends StatelessWidget {
  const _EarnCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: inkSoft, fontSize: 11)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, color: brandDeep)),
        ],
      ),
    );
  }
}
