import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cover_image.dart';
import '../layout.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'address_picker.dart';
import 'chef_profile.dart';
import 'diet_tags.dart';
import 'directions.dart';
import 'live_track.dart';
import 'meal_map.dart';
import 'wallet_sheet.dart';

Future<void> showMealDetail(
  BuildContext context,
  AppStore store,
  Meal meal, {
  VoidCallback? onManageKitchen,
}) async {
  final size = MediaQuery.sizeOf(context);
  final mode = classifyScreen(size, MediaQuery.orientationOf(context));
  if (mode == ScreenMode.phonePortrait) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.92,
            minChildSize: 0.55,
            maxChildSize: 0.96,
            builder: (context, scroll) {
              return MealDetailView(
                store: store,
                meal: meal,
                scrollController: scroll,
                split: false,
                onManageKitchen: onManageKitchen,
              );
            },
          ),
        );
      },
    );
    return;
  }

  final wide = mode == ScreenMode.tabletLandscape || mode == ScreenMode.phoneLandscape;
  await showDialog<void>(
    context: context,
    builder: (context) {
      final box = MediaQuery.sizeOf(context);
      final inset = MediaQuery.viewInsetsOf(context).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: wide ? 1040 : 680,
              maxHeight: (box.height - inset) * 0.9,
            ),
            child: MealDetailView(
              store: store,
              meal: meal,
              split: wide,
              onManageKitchen: onManageKitchen,
            ),
          ),
        ),
      );
    },
  );
}

class MealDetailView extends StatefulWidget {
  const MealDetailView({
    super.key,
    required this.store,
    required this.meal,
    required this.split,
    this.scrollController,
    this.onManageKitchen,
  });

  final AppStore store;
  final Meal meal;
  final bool split;
  final ScrollController? scrollController;
  final VoidCallback? onManageKitchen;

  @override
  State<MealDetailView> createState() => _MealDetailViewState();
}

class _MealDetailViewState extends State<MealDetailView> {
  int _count = 1;
  final _note = TextEditingController();

  Meal get meal => widget.meal;
  AppStore get store => widget.store;
  bool get unlocked => store.hasUnlockedLocation(meal.id);
  bool get ownListing => store.isOwnListing(meal);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _reserve() async {
    final address = await showAddressPicker(
      context,
      mode: AddressPickerMode.order,
      initial: store.orderAddress ?? (store.browseAddress.fromGps ? null : store.browseAddress),
    );
    if (address == null || !mounted) return;
    final (error, order) = await store.reserve(
      meal,
      userAddress: address,
      count: _count,
      note: _note.text,
    );
    if (!mounted) return;
    if (error != null || order == null) {
      if (error == 'OWN_LISTING') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kendi ilanını rezerve edemezsin. Mutfak sekmesinden yönet.')),
        );
        return;
      }
      if (error != null && error.startsWith('INSUFFICIENT_WALLET:')) {
        final needed = error.split(':').last;
        await showDialog<void>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: const Text('Yetersiz bakiye'),
              content: Text('Kapora için en az $needed ₺ gerekli.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Vazgeç')),
                FilledButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    showWalletTopUp(context, store, neededAmount: needed);
                  },
                  style: FilledButton.styleFrom(backgroundColor: brand),
                  child: const Text('Cüzdan yükle'),
                ),
              ],
            );
          },
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error ?? 'Rezervasyon başarısız.')));
      return;
    }
    setState(() {});
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Rezervasyon tamam'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${order.mealTitle} · ${order.portions} porsiyon'),
              const SizedBox(height: 8),
              Text('Kapora ${order.deposit.toStringAsFixed(0)} ₺ alındı.'),
              Text('Kapıda ${order.cashDue.toStringAsFixed(0)} ₺ ödeyeceksin.'),
              const SizedBox(height: 8),
              const Text('Kapı konumu ve yol tarifi artık açıldı.', style: TextStyle(color: inkSoft)),
              const SizedBox(height: 12),
              const Text('Teslimat kodun', style: TextStyle(color: inkSoft)),
              const SizedBox(height: 4),
              SelectableText(
                order.code,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 4),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: order.code));
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('Kod panoya kopyalandı.')),
                  );
                }
              },
              child: const Text('Kodu kopyala'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: FilledButton.styleFrom(backgroundColor: brand),
              child: const Text('Tamam'),
            ),
          ],
        );
      },
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.split
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _visuals()),
              const SizedBox(width: 20),
              Expanded(child: _facts(context)),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _visuals(),
              const SizedBox(height: 16),
              _facts(context),
            ],
          );

    return SafeArea(
      child: ListView(
        controller: widget.scrollController,
        padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  meal.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: () {
                  store.toggleFavorite(meal.id);
                  setState(() {});
                },
                icon: Icon(
                  store.isFavorite(meal.id) ? Icons.favorite : Icons.favorite_border,
                  color: store.isFavorite(meal.id) ? Colors.redAccent : null,
                ),
              ),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ],
          ),
          if (meal.pickupExpired) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Teslim süresi doldu — rezervasyon kapalı. Aşçı Mutfak’tan saati güncelleyebilir.',
                style: TextStyle(color: Color(0xFF991B1B), fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ],
          const SizedBox(height: 8),
          media,
        ],
      ),
    );
  }

  Widget _visuals() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MealCoverVisual(
          meal: meal,
          height: 140,
          borderRadius: 18,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(meal.kindLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(meal.description, style: const TextStyle(height: 1.4, color: ink)),
        const SizedBox(height: 8),
        DietTagWrap(tags: meal.tags, allergens: meal.allergens),
        const SizedBox(height: 12),
        if (unlocked) ...[
          LivePickupTrack(meal: meal, height: 220),
          const SizedBox(height: 12),
          MealMap(lat: meal.lat, lng: meal.lng),
        ] else ...[
          Container(
            height: 160,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFE8EEF0),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0x22000000)),
            ),
            padding: const EdgeInsets.all(16),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, color: brandDeep),
                SizedBox(height: 8),
                Text(
                  'Kapı adresi ve harita, %30 kapora sonrası açılır.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 4),
                Text(
                  'Şimdilik yalnızca mahalle ve mesafe görünür.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: inkSoft, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _facts(BuildContext context) {
    final deposit = meal.price * _count * AppStore.depositRate;
    final cash = meal.price * _count - deposit;
    final maxCount = meal.portions.clamp(0, AppStore.maxPortionsPerOrder);
    final rating = meal.ratingAverage;
    final canOrder = meal.isOrderable && !ownListing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => showChefProfile(context, store, meal.chef),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  meal.chef,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: brandDeep),
                ),
              ),
              const Text('Aşçı profili', style: TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 12)),
              const Icon(Icons.chevron_right, color: brand, size: 18),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(meal.publicPlaceLabel, style: const TextStyle(color: inkSoft)),
        Text('Gel-al: ${meal.pickupWindow}', style: const TextStyle(color: inkSoft, fontWeight: FontWeight.w700)),
        if (rating != null)
          Text(
            '★ ${rating.toStringAsFixed(1)} (${meal.ratingCount})',
            style: const TextStyle(color: brandDeep, fontWeight: FontWeight.w700),
          ),
        const SizedBox(height: 12),
        Text(
          '${meal.price.toStringAsFixed(0)} ₺ / porsiyon',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: brandDeep),
        ),
        const SizedBox(height: 12),
        if (ownListing) ...[
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onManageKitchen?.call();
              },
              style: FilledButton.styleFrom(backgroundColor: brand, minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.soup_kitchen_outlined),
              label: const Text('Sizin İlanınız • Mutfakta Yönet'),
            ),
          ),
        ] else if (canOrder) ...[
          const Text('Porsiyon', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: _count > 1 ? () => setState(() => _count -= 1) : null,
                icon: const Icon(Icons.remove),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('$_count', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
              IconButton.filledTonal(
                onPressed: _count < maxCount ? () => setState(() => _count += 1) : null,
                icon: const Icon(Icons.add),
              ),
              const SizedBox(width: 8),
              Text('${meal.portions} kaldı', style: const TextStyle(color: inkSoft)),
            ],
          ),
          if (meal.portions > AppStore.maxPortionsPerOrder) ...[
            const SizedBox(height: 6),
            Text(
              'Tek siparişte en fazla ${AppStore.maxPortionsPerOrder} porsiyon',
              style: const TextStyle(color: inkSoft, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _note,
            decoration: const InputDecoration(
              labelText: 'Sipariş notu (isteğe bağlı)',
              hintText: 'Örn: soğansız, az acılı, çatal gerekmez',
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          Text('Kapora %30: ${deposit.toStringAsFixed(0)} ₺', style: const TextStyle(color: inkSoft)),
          Text('Kapıda ödeme: ${cash.toStringAsFixed(0)} ₺', style: const TextStyle(color: inkSoft)),
          Text(
            'Toplam: ${(meal.price * _count).toStringAsFixed(0)} ₺',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: unlocked
                  ? () => openDirections(context, meal)
                  : () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Yol tarifi, kapora sonrası açılır.')),
                      );
                    },
              icon: Icon(unlocked ? Icons.navigation_outlined : Icons.lock_outline),
              label: Text(unlocked ? "Google Haritalar'da Yol Tarifi Al" : 'Yol tarifi (kapora sonrası)'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _reserve,
              style: FilledButton.styleFrom(backgroundColor: brand, minimumSize: const Size.fromHeight(48)),
              child: Text(_count > 1 ? '$_count Porsiyon Rezerve Et' : 'Şimdi Rezerve Et'),
            ),
          ),
        ] else ...[
          Text(
            meal.pickupExpired
                ? 'Teslim süresi doldu — rezervasyon kapalı'
                : meal.portions <= 0
                    ? 'Porsiyon tükendi'
                    : 'İlan yayında değil',
            style: const TextStyle(color: inkSoft, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: unlocked ? () => openDirections(context, meal) : null,
              icon: Icon(unlocked ? Icons.navigation_outlined : Icons.lock_outline),
              label: Text(unlocked ? "Google Haritalar'da Yol Tarifi Al" : 'Yol tarifi (kapora sonrası)'),
            ),
          ),
        ],
      ],
    );
  }
}
