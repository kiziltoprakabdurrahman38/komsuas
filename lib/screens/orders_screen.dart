import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/address_picker.dart';
import '../widgets/chef_profile.dart';
import '../widgets/live_track.dart';
import '../widgets/notification_banner.dart';
import '../widgets/order_messages.dart';
import '../widgets/reason_sheet.dart';
import '../widgets/wallet_sheet.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _keys = <String, GlobalKey>{};

  AppStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.addListener(_scrollToFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
  }

  @override
  void dispose() {
    store.removeListener(_scrollToFocus);
    super.dispose();
  }

  void _scrollToFocus() {
    final id = store.focusOrderId;
    if (id == null) return;
    final key = _keys[id];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        alignment: 0.12,
      );
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (mounted) store.clearFocusOrder();
      });
    }
  }

  Future<void> _verify(BuildContext context, LocalOrder order) async {
    final field = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Teslimat kodu'),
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
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Doğrula')),
          ],
        );
      },
    );
    if (ok != true || !context.mounted) {
      field.dispose();
      return;
    }
    final matched = await store.confirmDelivery(order, field.text);
    field.dispose();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(matched ? 'Teslimat doğrulandı.' : 'Kod eşleşmedi.')),
    );
    if (matched && context.mounted) {
      await _rate(context, order);
    }
  }

  Future<void> _rate(BuildContext context, LocalOrder order) async {
    if (!order.canRate) return;
    var stars = 5;
    final review = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            return AlertDialog(
              title: const Text('Aşçıyı puanla'),
              content: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 1; i <= 5; i++)
                            IconButton(
                              onPressed: () => setDialog(() => stars = i),
                              icon: Icon(i <= stars ? Icons.star : Icons.star_border, color: const Color(0xFFF59E0B)),
                            ),
                        ],
                      ),
                      TextField(
                        controller: review,
                        decoration: const InputDecoration(labelText: 'Kısa yorum (isteğe bağlı)'),
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Sonra')),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Gönder')),
              ],
            );
          },
        );
      },
    );
    if (ok == true) {
      store.rateOrder(order, stars: stars, review: review.text);
    }
    review.dispose();
  }

  Future<void> _copyCode(BuildContext context, String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Teslimat kodu kopyalandı.')),
    );
  }

  Future<void> _reorder(BuildContext context, LocalOrder order) async {
    var address = store.orderAddress;
    if (address == null || address.city.isEmpty || address.district.isEmpty) {
      address = await showAddressPicker(
        context,
        mode: AddressPickerMode.order,
        initial: store.browseAddress.fromGps ? null : store.browseAddress,
      );
      if (address == null || !context.mounted) return;
      store.setOrderAddress(address);
    }

    final meal = store.mealById(order.mealId);
    final maxCount = (meal?.portions ?? order.portions).clamp(1, AppStore.maxPortionsPerOrder);
    var count = order.portions.clamp(1, maxCount);
    final note = TextEditingController(text: order.note);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            final deposit = (meal?.price ?? (order.total / order.portions)) * count * AppStore.depositRate;
            return AlertDialog(
              title: const Text('Tekrar sipariş'),
              content: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(order.mealTitle, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(address!.fullLabel, style: const TextStyle(color: inkSoft, fontSize: 12)),
                      const SizedBox(height: 12),
                      const Text('Porsiyon', style: TextStyle(fontWeight: FontWeight.w700)),
                      Row(
                        children: [
                          IconButton(
                            onPressed: count > 1 ? () => setDialog(() => count -= 1) : null,
                            icon: const Icon(Icons.remove),
                          ),
                          Text('$count', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                          IconButton(
                            onPressed: count < maxCount ? () => setDialog(() => count += 1) : null,
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                      if ((meal?.portions ?? 0) > AppStore.maxPortionsPerOrder)
                        const Text(
                          'Tek siparişte en fazla 12 porsiyon',
                          style: TextStyle(color: inkSoft, fontSize: 12),
                        ),
                      TextField(
                        controller: note,
                        decoration: const InputDecoration(labelText: 'Sipariş notu'),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 8),
                      Text('Kapora ≈ ${deposit.toStringAsFixed(0)} ₺', style: const TextStyle(color: inkSoft)),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sipariş ver')),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      note.dispose();
      return;
    }

    final (error, created) = await store.reorder(
      order,
      userAddress: address,
      count: count,
      note: note.text,
    );
    note.dispose();
    if (!context.mounted) return;
    if (error != null && error.startsWith('INSUFFICIENT_WALLET:')) {
      final needed = error.split(':').last;
      await showWalletTopUp(context, store, neededAmount: needed);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? (created != null ? 'Tekrar sipariş alındı. Kod: ${created.code}' : 'Tekrar sipariş başarısız.'),
        ),
      ),
    );
  }

  Future<void> _cancel(BuildContext context, LocalOrder order) async {
    if (!order.canCancelByCustomer) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Teslime hazır sipariş müşteri tarafından iptal edilemez. Aşçıyla iletişime geç.'),
        ),
      );
      return;
    }
    final reason = await showReasonPicker(
      context,
      title: 'Siparişi iptal et',
      subtitle: '${order.deposit.toStringAsFixed(0)} ₺ kapora cüzdanına iade edilir ve porsiyon stoğa döner.',
      reasons: customerCancelReasons,
      confirmLabel: 'İptal et',
    );
    if (reason == null || !context.mounted) return;
    final error = await store.cancelOrder(order, reason: reason, byCook: false);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Sipariş iptal edildi, kapora iade edildi.')),
    );
  }

  String _when(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}.${two(dt.month)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  Color _statusColor(LocalOrder order) {
    if (order.cancelled) return const Color(0xFFFEE2E2);
    if (order.delivered) return const Color(0xFFD1FAE5);
    if (order.awaitingPickup) return const Color(0xFFDBEAFE);
    return const Color(0xFFFEF3C7);
  }

  Color _statusText(LocalOrder order) {
    if (order.cancelled) return const Color(0xFF991B1B);
    if (order.delivered) return brandDeep;
    if (order.awaitingPickup) return const Color(0xFF1D4ED8);
    return const Color(0xFF92400E);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final orders = store.orders;
        final focusId = store.focusOrderId;
        return SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Siparişlerim', style: brandTitle(context)),
                          const SizedBox(height: 4),
                          Text(
                            orders.isEmpty
                                ? 'Henüz rezervasyon yok'
                                : '${store.openOrderCount} açık · ${orders.length} toplam',
                            style: const TextStyle(color: inkSoft),
                          ),
                        ],
                      ),
                    ),
                    NotificationBellButton(store: store),
                  ],
                ),
              ),
              Expanded(
                child: orders.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Yakınındaki bir yemeği rezerve et.\nDurum ilerletme Mutfak panelinden yapılır.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: inkSoft, height: 1.4),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset),
                        itemCount: orders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final order = orders[index];
                          final meal = store.mealById(order.mealId);
                          final showTrack = meal != null && !order.cancelled && !order.delivered;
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
                                          color: _statusColor(order),
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          order.statusLabel,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: _statusText(order),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  InkWell(
                                    onTap: () => showChefProfile(context, store, order.chef),
                                    child: Text(
                                      '${order.chef} · ${order.portions} porsiyon',
                                      style: const TextStyle(color: brandDeep, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  if (order.userAddressLabel.isNotEmpty)
                                    Text(order.userAddressLabel, style: const TextStyle(color: inkSoft, fontSize: 12)),
                                  if (order.note.isNotEmpty)
                                    Text(
                                      'Not: ${order.note}',
                                      style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w600),
                                    ),
                                  if (order.cancelled && order.cancelReason.isNotEmpty)
                                    Text(
                                      'İptal/red sebebi: ${order.cancelReason}',
                                      style: const TextStyle(color: Color(0xFF991B1B), fontWeight: FontWeight.w700),
                                    ),
                                  Text(_when(order.createdAt), style: const TextStyle(color: inkSoft, fontSize: 12)),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Kapora ${order.deposit.toStringAsFixed(0)} ₺ · Kapıda ${order.cashDue.toStringAsFixed(0)} ₺',
                                  ),
                                  if (!order.cancelled) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Kod: ${order.code}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.4,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Kopyala',
                                          onPressed: () => _copyCode(context, order.code),
                                          icon: const Icon(Icons.copy_rounded, size: 20),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (showTrack) ...[
                                    const SizedBox(height: 10),
                                    LivePickupTrack(meal: meal, height: 200),
                                  ],
                                  if (!order.cancelled) ...[
                                    const SizedBox(height: 10),
                                    OrderQuickChat(store: store, order: order, fromCook: false),
                                  ],
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (!order.cancelled && !order.delivered)
                                        OutlinedButton(
                                          onPressed: () => _verify(context, order),
                                          child: const Text('Kapıda kodu doğrula'),
                                        ),
                                      if (order.canCancelByCustomer)
                                        TextButton(
                                          onPressed: () => _cancel(context, order),
                                          child: const Text('İptal / kapora iadesi'),
                                        ),
                                      if (order.awaitingPickup && !order.cancelled)
                                        const Text(
                                          'Teslime hazır — müşteri iptali kapalı',
                                          style: TextStyle(color: inkSoft, fontSize: 12, fontWeight: FontWeight.w600),
                                        ),
                                      if (order.delivered)
                                        FilledButton.tonal(
                                          onPressed: () => _reorder(context, order),
                                          child: const Text('Tekrar Sipariş Ver'),
                                        ),
                                      if (order.canRate)
                                        FilledButton(
                                          onPressed: () => _rate(context, order),
                                          style: FilledButton.styleFrom(backgroundColor: brand),
                                          child: const Text('Puanla'),
                                        ),
                                      if (order.rating != null)
                                        Text(
                                          'Senin puanın: ${order.rating}★',
                                          style: const TextStyle(color: brandDeep, fontWeight: FontWeight.w700),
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
          ),
        );
      },
    );
  }
}
