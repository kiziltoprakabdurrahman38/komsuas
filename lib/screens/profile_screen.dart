import 'package:flutter/material.dart';

import '../geo.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/address_picker.dart';
import '../widgets/meal_detail.dart';
import '../widgets/notification_banner.dart';
import '../widgets/notifications_sheet.dart';
import '../widgets/wallet_sheet.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.store});

  final AppStore store;

  Future<void> _editName(BuildContext context) async {
    final field = TextEditingController(text: store.displayName);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Ad Soyad'),
          content: TextField(
            controller: field,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Örn: Sema Yıldırım'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kaydet')),
          ],
        );
      },
    );
    if (ok == true) {
      store.setDisplayName(field.text);
    }
    field.dispose();
  }

  Future<void> _editAddress(BuildContext context) async {
    final selected = await showAddressPicker(
      context,
      mode: AddressPickerMode.order,
      initial: store.orderAddress ?? (store.browseAddress.fromGps ? null : store.browseAddress),
    );
    if (selected != null) {
      store.setOrderAddress(selected);
      if (!store.useGpsBrowse) {
        store.setBrowseAddress(selected.copyWith(fromGps: false));
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Adres güncellendi.')),
        );
      }
    }
  }

  Future<void> _resetDemo(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Demo verilerini sıfırla'),
        content: const Text(
          'Tüm siparişler, cüzdan hareketleri, favoriler ve kendi ilanların silinir; örnek yemekler ve 500 ₺ bakiye yeniden yüklenir.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sıfırla')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await store.resetDemoData();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demo verileri sıfırlandı.')),
      );
    }
  }

  String _when(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}.${two(dt.month)}.${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  Color _ledgerColor(WalletEntry entry) {
    if (entry.amount > 0) return brandDeep;
    if (entry.amount < 0) return const Color(0xFF991B1B);
    return inkSoft;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final address = store.orderAddress;
        final ledger = store.walletLedger;
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Expanded(child: Text('Profilim', style: brandTitle(context))),
                  NotificationBellButton(store: store),
                ],
              ),
              const SizedBox(height: 16),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: brand.withValues(alpha: 0.12),
                            child: Text(
                              store.displayName.trim().isNotEmpty
                                  ? store.displayName.trim().substring(0, 1).toUpperCase()
                                  : '?',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: brandDeep),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(store.displayName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                                const Text('Yemek paylaşırken bu ad görünür', style: TextStyle(color: inkSoft, fontSize: 12)),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _editName(context),
                            icon: const Icon(Icons.edit_outlined),
                            tooltip: 'Adı düzenle',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.home_outlined, color: brandDeep),
                        title: const Text('Kayıtlı mahalle / adres', style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          address?.fullLabel ?? 'Henüz kayıtlı sipariş adresi yok',
                          style: const TextStyle(color: inkSoft),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _editAddress(context),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _StatChip(label: 'Açık sipariş', value: '${store.openOrderCount}'),
                          const SizedBox(width: 8),
                          _StatChip(label: 'İlanım', value: '${store.activeListingCount}'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('YemekCüzdan', style: TextStyle(color: inkSoft)),
                      Text(
                        '${store.wallet.toStringAsFixed(0)} ₺',
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: brandDeep),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Rezervasyonda %30 kapora buradan düşülür.',
                        style: TextStyle(color: inkSoft, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => showWalletTopUp(context, store),
                        style: FilledButton.styleFrom(backgroundColor: brand),
                        icon: const Icon(Icons.account_balance_wallet_outlined),
                        label: const Text('Bakiye yükle'),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final amount in const [100.0, 250.0, 500.0])
                            OutlinedButton(
                              onPressed: () {
                                store.topUp(amount);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('${amount.toStringAsFixed(0)} ₺ yüklendi.')),
                                );
                              },
                              child: Text('+${amount.toStringAsFixed(0)} ₺'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text('Cüzdan ekstresi', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      if (ledger.isEmpty)
                        const Text('Henüz hareket yok.', style: TextStyle(color: inkSoft))
                      else
                        ...ledger.take(20).map((entry) {
                          final sign = entry.amount > 0
                              ? '+${entry.amount.toStringAsFixed(0)}'
                              : entry.amount < 0
                                  ? entry.amount.toStringAsFixed(0)
                                  : '0';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(entry.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                                      Text(_when(entry.createdAt), style: const TextStyle(color: inkSoft, fontSize: 11)),
                                    ],
                                  ),
                                ),
                                Text(
                                  '$sign ₺',
                                  style: TextStyle(fontWeight: FontWeight.w800, color: _ledgerColor(entry)),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                tileColor: Colors.white,
                leading: const Icon(Icons.notifications_outlined, color: brandDeep),
                title: const Text('Bildirim merkezi', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  store.unreadNotificationCount > 0
                      ? '${store.unreadNotificationCount} okunmamış'
                      : 'Sipariş ve iade bildirimleri',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showNotificationsSheet(
                  context,
                  store,
                  onOpenNotification: store.notificationNavigator,
                ),
              ),
              const SizedBox(height: 16),
              Text('Favorilerim (${store.favoriteMeals.length})', style: brandTitle(context).copyWith(fontSize: 22)),
              const SizedBox(height: 8),
              if (store.favoriteMeals.isEmpty)
                const Text('Kalp ikonuyla favori ekle; burada hızlıca bulursun.', style: TextStyle(color: inkSoft))
              else
                ...store.favoriteMeals.take(8).map((meal) {
                  final km = kmBetween(store.centerLat, store.centerLng, meal.lat, meal.lng);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      tileColor: Colors.white,
                      title: Text(meal.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${meal.chef} · ${km.toStringAsFixed(1)} km · Gel-al ${meal.pickupWindow}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showMealDetail(context, store, meal),
                    ),
                  );
                }),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () => _resetDemo(context),
                icon: const Icon(Icons.restart_alt),
                label: const Text('Demo Verilerini Sıfırla'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Bakiye, ilanlar ve siparişler yalnızca bu cihazda saklanır. Uygulama kapanıp açılsa da durur.',
                style: TextStyle(color: inkSoft, height: 1.4),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: sage,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(color: inkSoft, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
