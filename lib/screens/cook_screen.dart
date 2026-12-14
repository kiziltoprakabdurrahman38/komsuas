import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../cover_image.dart';
import '../widgets/diet_tags.dart';
import '../widgets/notification_banner.dart';
import '../widgets/order_messages.dart';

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
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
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

  Future<void> _editPortions(BuildContext context, Meal meal) async {
    final field = TextEditingController(text: '${meal.portions}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('${meal.title} stoğu'),
          content: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: TextField(
              controller: field,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Kalan porsiyon'),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kaydet')),
          ],
        );
      },
    );
    if (ok == true) {
      final error = store.updateListingPortions(meal, int.tryParse(field.text) ?? meal.portions);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error ?? 'Stok güncellendi.')),
        );
      }
    }
    field.dispose();
  }

  Future<void> _reactivate(BuildContext context, Meal meal) async {
    final portions = TextEditingController(text: meal.portions > 0 ? '${meal.portions}' : '4');
    var window = meal.pickupWindow;
    final tags = {...meal.tags};
    final allergens = TextEditingController(text: meal.allergens);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            return AlertDialog(
              title: const Text('Tekrar yayına al / düzenle'),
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
                        items: const [
                          DropdownMenuItem(value: '12:00 - 14:00', child: Text('12:00 - 14:00')),
                          DropdownMenuItem(value: '14:00 - 16:00', child: Text('14:00 - 16:00')),
                          DropdownMenuItem(value: '16:00 - 18:00', child: Text('16:00 - 18:00')),
                          DropdownMenuItem(value: '18:00 - 20:30', child: Text('18:00 - 20:30')),
                          DropdownMenuItem(value: '18:30 - 21:00', child: Text('18:30 - 21:00')),
                          DropdownMenuItem(value: '19:00 - 21:00', child: Text('19:00 - 21:00')),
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
                        '${meal.publicPlaceLabel} · ${meal.pickupWindow}${meal.paused || meal.portions <= 0 ? ' · Yayında değil' : ''}',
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
                            onPressed: () => _editPortions(context, meal),
                            child: const Text('Stok düzenle'),
                          ),
                          if (meal.isLive)
                            TextButton(
                              onPressed: () {
                                store.setListingPaused(meal, true);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('İlan duraklatıldı.')),
                                );
                              },
                              child: const Text('Duraklat'),
                            ),
                          if (!meal.isLive)
                            FilledButton(
                              onPressed: () => _reactivate(context, meal),
                              style: FilledButton.styleFrom(backgroundColor: brand),
                              child: const Text('Tekrar yayına al'),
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
            child: TextField(
              controller: field,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: '6 haneli kod'),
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
      SnackBar(content: Text(matched ? 'Teslim edildi.' : 'Kod eşleşmedi.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final filters = <(String, String)>[
      ('preparing', 'Hazırlanıyor'),
      ('ready', 'Teslime hazır'),
      ('delivered', 'Teslim'),
      ('cancelled', 'İptal'),
      ('all', 'Tümü'),
    ];
    final rows = store.cookOrders(status: _filter);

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
                    return Material(
                      color: Colors.white,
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
                            Text('${order.portions} porsiyon · Kapora ${order.deposit.toStringAsFixed(0)} ₺', style: const TextStyle(color: inkSoft)),
                            if (order.userAddressLabel.isNotEmpty)
                              Text(order.userAddressLabel, style: const TextStyle(color: inkSoft, fontSize: 12)),
                            if (order.note.isNotEmpty)
                              Text('Sipariş notu: ${order.note}', style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700)),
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
                                if (order.canCancel)
                                  TextButton(
                                    onPressed: () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: const Text('Siparişi iptal et'),
                                          content: Text(
                                            '${order.deposit.toStringAsFixed(0)} ₺ kapora müşteri cüzdanına iade edilir.',
                                          ),
                                          actions: [
                                            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
                                            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('İptal')),
                                          ],
                                        ),
                                      );
                                      if (ok == true) {
                                        final error = await store.cancelOrder(order);
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text(error ?? 'İptal ve iade tamam.')),
                                          );
                                        }
                                      }
                                    },
                                    child: const Text('İptal'),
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
    return Row(
      children: [
        Expanded(child: _EarnCard(label: 'Toplam kazanç', value: '${earnings.earned.toStringAsFixed(0)} ₺')),
        const SizedBox(width: 8),
        Expanded(child: _EarnCard(label: 'Bekleyen kapora', value: '${earnings.pendingDeposit.toStringAsFixed(0)} ₺')),
        const SizedBox(width: 8),
        Expanded(child: _EarnCard(label: 'Kapıda tahsil', value: '${earnings.cashAtDoor.toStringAsFixed(0)} ₺')),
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
