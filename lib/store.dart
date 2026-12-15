import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'geo.dart';
import 'location_service.dart';
import 'models.dart';
import 'notification_service.dart';
import 'seed.dart';
import 'turkey_places.dart';

class KitchenEarnings {
  const KitchenEarnings({
    required this.earned,
    required this.depositCollected,
    required this.cashCollected,
    required this.pendingDeposit,
    required this.cashAtDoor,
  });

  /// Teslim edilen siparişlerin toplamı.
  final double earned;
  /// Teslimlerde uygulama içi kapora (%30).
  final double depositCollected;
  /// Teslimlerde kapıda tahsil edilen (%70).
  final double cashCollected;
  /// Açık siparişlerde bekleyen kapora.
  final double pendingDeposit;
  /// Açık siparişlerde kapıda bekleyen tutar.
  final double cashAtDoor;
}

class AppStore extends ChangeNotifier {
  AppStore({
    required this.meals,
    required this.orders,
    required this.wallet,
    required this.displayName,
    required this.browseAddress,
    required this.orderAddress,
    required this.useGpsBrowse,
    required this.favoriteIds,
    required this.notifications,
    required this.walletLedger,
    required this.ownedMealIds,
    this.avatarPath = '',
  });

  static const _key = 'komsuas_local_v9';
  static const depositRate = 0.30;
  static const radiusKm = 20.0;
  static const nearbyFallbackKm = 40.0;
  static const maxPortionsPerOrder = 12;
  static const demoCustomerName = 'Abdurrahman Kızıltoprak';
  static const demoChefName = 'Selin Yıldız';

  final List<Meal> meals;
  final List<LocalOrder> orders;
  final List<AppNotification> notifications;
  final List<WalletEntry> walletLedger;
  final Set<String> favoriteIds;
  final Set<String> ownedMealIds;
  double wallet;
  String displayName;
  String avatarPath;
  UserAddress browseAddress;
  UserAddress? orderAddress;
  bool useGpsBrowse;

  String? latestBannerId;
  String? focusOrderId;
  void Function(AppNotification note)? notificationNavigator;
  void Function(String payload)? notificationDeepLink;

  double get centerLat => browseAddress.lat;
  double get centerLng => browseAddress.lng;

  int get unreadNotificationCount => notifications.where((item) => !item.read).length;

  bool get isDemoChefRole => displayName.trim() == demoChefName;

  List<Meal> get cookListings => meals.where(isOwnListing).toList();

  List<Meal> get favoriteMeals => meals.where((meal) => favoriteIds.contains(meal.id)).toList();

  String get browseChipLabel {
    final radius = radiusKm.toStringAsFixed(0);
    if (useGpsBrowse) {
      if (browseAddress.city.isNotEmpty && browseAddress.district.isNotEmpty) {
        return '${browseAddress.city}, ${browseAddress.district} · $radius km';
      }
      return 'Yakınım · $radius km';
    }
    return '${browseAddress.shortLabel} · $radius km';
  }

  bool isOwnListing(Meal meal) {
    if (ownedMealIds.contains(meal.id)) return true;
    return meal.chef.trim().toLowerCase() == displayName.trim().toLowerCase();
  }

  KitchenEarnings get kitchenEarnings {
    final cook = cookOrders();
    var earned = 0.0;
    var depositCollected = 0.0;
    var cashCollected = 0.0;
    var pendingDeposit = 0.0;
    var cashAtDoor = 0.0;
    for (final order in cook) {
      if (order.delivered) {
        earned += order.total;
        depositCollected += order.deposit;
        cashCollected += order.cashDue;
      } else if (!order.cancelled) {
        pendingDeposit += order.deposit;
        cashAtDoor += order.cashDue;
      }
    }
    return KitchenEarnings(
      earned: earned,
      depositCollected: depositCollected,
      cashCollected: cashCollected,
      pendingDeposit: pendingDeposit,
      cashAtDoor: cashAtDoor,
    );
  }

  List<LocalOrder> cookOrders({String status = 'all'}) {
    final ids = cookListings.map((meal) => meal.id).toSet();
    // Kendi ilanı yoksa müşteri siparişlerini mutfağa dökme.
    if (ids.isEmpty) return const [];
    final rows = orders.where((order) {
      return ids.contains(order.mealId) ||
          order.chef.trim().toLowerCase() == displayName.trim().toLowerCase();
    }).toList();
    if (status == 'all') return rows;
    return rows.where((order) => order.status == status).toList();
  }

  static Future<AppStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    // v9: yeni seed (28+ gerçek yemek). Eski v8 önbelleği bilinçli olarak
    // okunmaz; aksi halde eski ilan listesi yeni vitrini gizler.
    final raw = prefs.getString(_key) ??
        prefs.getString('komsuas_local_v7') ??
        prefs.getString('komsuas_local_v6') ??
        prefs.getString('komsuas_local_v5') ??
        prefs.getString('komsuas_local_v4') ??
        prefs.getString('komsuas_local_v3') ??
        prefs.getString('komsuas_local_v2');
    late final AppStore store;
    if (raw == null) {
      store = AppStore(
        meals: seedMeals(),
        orders: [],
        wallet: 500,
        displayName: demoCustomerName,
        browseAddress: defaultBrowse,
        orderAddress: null,
        useGpsBrowse: true,
        favoriteIds: {},
        ownedMealIds: {},
        notifications: [],
        walletLedger: [
          WalletEntry(
            id: 'w_seed',
            amount: 500,
            kind: 'topup',
            label: 'Başlangıç bakiyesi',
            createdAt: DateTime.now().toIso8601String(),
          ),
        ],
      );
    } else {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final wallet = (json['wallet'] as num).toDouble();
      final ledgerRaw = json['walletLedger'] as List<dynamic>?;
      final ledger = ledgerRaw == null
          ? <WalletEntry>[
              if (wallet > 0)
                WalletEntry(
                  id: 'w_migrate',
                  amount: wallet,
                  kind: 'topup',
                  label: 'Önceki bakiye (aktarım)',
                  createdAt: DateTime.now().toIso8601String(),
                ),
            ]
          : ledgerRaw.map((item) => WalletEntry.fromJson(item as Map<String, dynamic>)).toList();
      final meals = (json['meals'] as List<dynamic>)
          .map((item) => Meal.fromJson(item as Map<String, dynamic>))
          .toList();
      final owned = <String>{
        for (final id in (json['ownedMealIds'] as List<dynamic>? ?? const [])) id as String,
      };
      if (owned.isEmpty) {
        for (final meal in meals) {
          if (meal.userAdded) owned.add(meal.id);
        }
      }
      store = AppStore(
        meals: meals,
        orders: (json['orders'] as List<dynamic>)
            .map((item) => LocalOrder.fromJson(item as Map<String, dynamic>))
            .toList(),
        wallet: wallet,
        displayName: json['displayName'] as String? ?? demoCustomerName,
        browseAddress: json['browseAddress'] != null
            ? UserAddress.fromJson(json['browseAddress'] as Map<String, dynamic>)
            : defaultBrowse,
        orderAddress: json['orderAddress'] != null
            ? UserAddress.fromJson(json['orderAddress'] as Map<String, dynamic>)
            : null,
        useGpsBrowse: json['useGpsBrowse'] as bool? ?? true,
        favoriteIds: {
          for (final id in (json['favoriteIds'] as List<dynamic>? ?? const [])) id as String,
        },
        ownedMealIds: owned,
        avatarPath: json['avatarPath'] as String? ?? '',
        notifications: (json['notifications'] as List<dynamic>? ?? const [])
            .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
            .toList(),
        walletLedger: ledger,
      );
    }
    await store.persist();
    return store;
  }

  Future<void> persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'meals': meals.map((meal) => meal.toJson()).toList(),
        'orders': orders.map((order) => order.toJson()).toList(),
        'wallet': wallet,
        'displayName': displayName,
        'avatarPath': avatarPath,
        'browseAddress': browseAddress.toJson(),
        'orderAddress': orderAddress?.toJson(),
        'useGpsBrowse': useGpsBrowse,
        'favoriteIds': favoriteIds.toList(),
        'ownedMealIds': ownedMealIds.toList(),
        'notifications': notifications.map((item) => item.toJson()).toList(),
        'walletLedger': walletLedger.map((item) => item.toJson()).toList(),
      }),
    );
  }

  void _addLedger({
    required double amount,
    required String kind,
    required String label,
    String? orderId,
    bool cashAtDoor = false,
  }) {
    walletLedger.insert(
      0,
      WalletEntry(
        id: 'w${DateTime.now().millisecondsSinceEpoch}',
        amount: amount,
        kind: kind,
        label: label,
        createdAt: DateTime.now().toIso8601String(),
        orderId: orderId,
        cashAtDoor: cashAtDoor,
      ),
    );
    if (walletLedger.length > 80) {
      walletLedger.removeRange(80, walletLedger.length);
    }
  }

  UserAddress _resolveNearestPlace(UserAddress address) {
    final nearest = nearestCityDistrict(address.lat, address.lng);
    if (nearest == null) return address;
    return address.copyWith(
      city: nearest.city,
      district: nearest.district,
      neighborhood: address.neighborhood.isNotEmpty ? address.neighborhood : address.neighborhood,
    );
  }

  Future<void> _pushNotice({
    required String title,
    required String body,
    required String kind,
    String? orderId,
  }) async {
    final note = AppNotification(
      id: 'n${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      body: body,
      createdAt: DateTime.now().toIso8601String(),
      kind: kind,
      orderId: orderId,
    );
    notifications.insert(0, note);
    if (notifications.length > 40) {
      notifications.removeRange(40, notifications.length);
    }
    latestBannerId = note.id;
    String? payload;
    if (orderId != null) {
      payload = kind == 'order_new' ? 'cook:$orderId' : 'orders:$orderId';
    }
    await NotificationService.show(title: title, body: body, payload: payload);
  }

  void handleNotificationPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    notificationDeepLink?.call(payload);
  }

  void clearBanner(String id) {
    if (latestBannerId == id) latestBannerId = null;
    notifyListeners();
  }

  void markNotificationRead(String id) {
    for (final note in notifications) {
      if (note.id == id) {
        note.read = true;
        break;
      }
    }
    notifyListeners();
    persist();
  }

  void markAllNotificationsRead() {
    for (final note in notifications) {
      note.read = true;
    }
    notifyListeners();
    persist();
  }

  void setFocusOrder(String? orderId) {
    focusOrderId = orderId;
    notifyListeners();
  }

  void clearFocusOrder() {
    if (focusOrderId == null) return;
    focusOrderId = null;
    notifyListeners();
  }

  Future<bool> refreshGpsIfNeeded() async {
    if (!useGpsBrowse) return false;
    final position = await LocationService.currentPosition();
    if (position == null) return false;
    browseAddress = _resolveNearestPlace(
      UserAddress(
        city: browseAddress.city,
        district: browseAddress.district,
        neighborhood: browseAddress.neighborhood,
        street: browseAddress.street,
        lat: position.latitude,
        lng: position.longitude,
        fromGps: true,
        note: 'Cihaz konumu',
      ),
    );
    notifyListeners();
    await persist();
    return true;
  }

  Future<bool> useDeviceLocation() async {
    final position = await LocationService.currentPosition();
    if (position == null) return false;
    useGpsBrowse = true;
    browseAddress = _resolveNearestPlace(
      UserAddress(
        city: '',
        district: '',
        neighborhood: '',
        lat: position.latitude,
        lng: position.longitude,
        fromGps: true,
        note: 'Cihaz konumu',
      ),
    );
    notifyListeners();
    await persist();
    return true;
  }

  void setBrowseAddress(UserAddress address) {
    useGpsBrowse = address.fromGps;
    browseAddress = address.fromGps ? _resolveNearestPlace(address) : address;
    notifyListeners();
    persist();
  }

  void setOrderAddress(UserAddress address) {
    orderAddress = address;
    notifyListeners();
    persist();
  }

  void topUp(double amount) {
    if (amount <= 0) return;
    wallet += amount;
    _addLedger(
      amount: amount,
      kind: 'topup',
      label: 'Bakiye yükleme +${amount.toStringAsFixed(0)} ₺',
    );
    notifyListeners();
    persist();
  }

  void setDisplayName(String name) {
    final clean = name.trim();
    if (clean.length < 3) return;
    displayName = clean;
    notifyListeners();
    persist();
  }

  void switchDemoRole() {
    displayName = isDemoChefRole ? demoCustomerName : demoChefName;
    notifyListeners();
    persist();
  }

  void setAvatarPath(String path) {
    avatarPath = path.trim();
    notifyListeners();
    persist();
  }

  void clearAvatar() {
    avatarPath = '';
    notifyListeners();
    persist();
  }

  Future<void> resetDemoData() async {
    meals
      ..clear()
      ..addAll(seedMeals());
    orders.clear();
    notifications.clear();
    favoriteIds.clear();
    ownedMealIds.clear();
    walletLedger
      ..clear()
      ..add(
        WalletEntry(
          id: 'w_reset',
          amount: 500,
          kind: 'topup',
          label: 'Demo sıfırlama · başlangıç bakiyesi',
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
    wallet = 500;
    displayName = demoCustomerName;
    avatarPath = '';
    browseAddress = defaultBrowse;
    orderAddress = null;
    useGpsBrowse = true;
    latestBannerId = null;
    focusOrderId = null;
    notifyListeners();
    await persist();
  }

  void toggleFavorite(String mealId) {
    if (favoriteIds.contains(mealId)) {
      favoriteIds.remove(mealId);
    } else {
      favoriteIds.add(mealId);
    }
    notifyListeners();
    persist();
  }

  bool isFavorite(String mealId) => favoriteIds.contains(mealId);

  int get activeListingCount => meals.where((meal) => isOwnListing(meal) && meal.isLive).length;

  int get openOrderCount =>
      orders.where((order) => !order.delivered && !order.cancelled).length;

  bool hasUnlockedLocation(String mealId) {
    return orders.any(
      (order) =>
          order.mealId == mealId &&
          !order.cancelled &&
          (order.status == 'preparing' || order.status == 'ready' || order.status == 'delivered'),
    );
  }

  Meal? mealById(String id) {
    for (final meal in meals) {
      if (meal.id == id) return meal;
    }
    return null;
  }

  List<Meal> mealsByChef(String chefName) {
    return meals.where((meal) => meal.chef == chefName && meal.isLive).toList();
  }

  ChefProfile chefProfile(String chefName) {
    final chefMeals = meals.where((meal) => meal.chef == chefName).toList();
    final reviews = orders
        .where((order) => order.chef == chefName && order.delivered && order.rating != null)
        .toList();
    final completed = orders.where((order) => order.chef == chefName && order.delivered).length;
    var sum = 0.0;
    var count = 0;
    for (final meal in chefMeals) {
      sum += meal.ratingSum;
      count += meal.ratingCount;
    }
    final avg = count == 0 ? null : sum / count;
    final badges = <String>[];
    if (avg != null && avg >= 4.5 && count >= 2) badges.add('Yüksek Puanlı Mutfak');
    if (completed >= 3) badges.add('3+ Başarılı Teslimat');
    if (chefMeals.any((meal) => meal.userAdded || ownedMealIds.contains(meal.id))) {
      badges.add('Komşu Mutfağı');
    }
    return ChefProfile(
      name: chefName,
      meals: chefMeals.where((meal) => meal.isLive).toList(),
      reviews: reviews,
      completedOrders: completed,
      ratingAverage: avg,
      ratingCount: count,
      badges: badges,
    );
  }

  List<Meal> mealsWithin(
    double km, {
    String kind = 'all',
    String query = '',
    bool favoritesOnly = false,
    bool includeSoldOut = false,
    Set<String> dietTags = const {},
    PriceFilter priceFilter = PriceFilter.all,
  }) {
    final q = query.trim().toLowerCase();
    final rows = meals.where((meal) {
      if (meal.paused) return false;
      if (!includeSoldOut && meal.portions <= 0) return false;
      if (favoritesOnly && !favoriteIds.contains(meal.id)) return false;
      if (kind != 'all' && meal.kind != kind) return false;
      switch (priceFilter) {
        case PriceFilter.under120:
          if (meal.price >= 120) return false;
        case PriceFilter.mid120to220:
          if (meal.price < 120 || meal.price > 220) return false;
        case PriceFilter.over220:
          if (meal.price <= 220) return false;
        case PriceFilter.all:
          break;
      }
      if (kmBetween(centerLat, centerLng, meal.lat, meal.lng) > km) return false;
      if (dietTags.isNotEmpty) {
        for (final tag in dietTags) {
          if (tag == 'Kuruyemiş İçermez') {
            final hasNutTag = meal.tags.contains('Kuruyemiş İçerir');
            final allergen = meal.allergens.toLowerCase();
            if (hasNutTag || allergen.contains('kuruyemiş') || allergen.contains('fındık') || allergen.contains('ceviz')) {
              return false;
            }
          } else if (!meal.tags.contains(tag)) {
            return false;
          }
        }
      }
      if (q.isEmpty) return true;
      final blob =
          '${meal.title} ${meal.chef} ${meal.description} ${meal.city} ${meal.district} ${meal.tags.join(' ')} ${meal.allergens}'
              .toLowerCase();
      return blob.contains(q);
    }).toList();
    rows.sort((a, b) {
      final da = kmBetween(centerLat, centerLng, a.lat, a.lng);
      final db = kmBetween(centerLat, centerLng, b.lat, b.lng);
      return da.compareTo(db);
    });
    return rows;
  }

  String? shareMeal({
    required String title,
    required String description,
    required double price,
    required int portions,
    required String kind,
    required UserAddress address,
    required String pickupWindow,
    required String allergens,
    required String coverId,
    String coverPath = '',
    List<String> tags = const [],
  }) {
    final clean = title.trim();
    if (clean.length < 3) return 'Yemek adı en az 3 karakter olmalı.';
    if (price <= 0 || portions <= 0) return 'Fiyat ve porsiyon sıfırdan büyük olmalı.';
    if (address.city.isEmpty || address.district.isEmpty) {
      return 'İl ve ilçe seçmelisin.';
    }
    if (pickupWindow.trim().isEmpty) return 'Gel-al saat aralığı gerekli.';
    final id = 'u${DateTime.now().millisecondsSinceEpoch}';
    meals.insert(
      0,
      Meal(
        id: id,
        title: clean,
        chef: displayName,
        price: price,
        portions: portions,
        lat: address.lat,
        lng: address.lng,
        city: address.city,
        district: address.district,
        neighborhood: address.neighborhood,
        description: description.trim().isEmpty ? 'Evde, taze pişirildi.' : description.trim(),
        kind: kind,
        userAdded: true,
        pickupWindow: pickupWindow.trim(),
        allergens: allergens.trim(),
        coverId: coverId,
        coverPath: coverPath,
        tags: [...tags],
      ),
    );
    ownedMealIds.add(id);
    notifyListeners();
    persist();
    return null;
  }

  String? updateListingPortions(Meal meal, int portions) {
    if (!isOwnListing(meal)) return 'Yalnızca kendi ilanlarını düzenleyebilirsin.';
    if (portions < 0) return 'Porsiyon negatif olamaz.';
    meal.portions = portions;
    if (portions > 0) meal.paused = false;
    notifyListeners();
    persist();
    return null;
  }

  String? setListingPaused(Meal meal, bool paused) {
    if (!isOwnListing(meal)) return 'Yalnızca kendi ilanlarını düzenleyebilirsin.';
    meal.paused = paused;
    notifyListeners();
    persist();
    return null;
  }

  String? updateListing(
    Meal meal, {
    required String title,
    required String description,
    required double price,
    required int portions,
    required String pickupWindow,
    required String allergens,
    required String coverId,
    String? coverPath,
    List<String>? tags,
    UserAddress? address,
  }) {
    if (!isOwnListing(meal)) return 'Yalnızca kendi ilanlarını düzenleyebilirsin.';
    final clean = title.trim();
    if (clean.length < 3) return 'Yemek adı en az 3 karakter olmalı.';
    if (price <= 0) return 'Fiyat sıfırdan büyük olmalı.';
    if (portions < 0) return 'Porsiyon negatif olamaz.';
    if (pickupWindow.trim().isEmpty) return 'Gel-al saat aralığı gerekli.';
    meal.title = clean;
    meal.description = description.trim().isEmpty ? meal.description : description.trim();
    meal.price = price;
    meal.portions = portions;
    meal.pickupWindow = pickupWindow.trim();
    meal.allergens = allergens.trim();
    meal.coverId = coverId;
    if (coverPath != null) meal.coverPath = coverPath;
    if (tags != null) meal.tags = [...tags];
    if (address != null) {
      meal.lat = address.lat;
      meal.lng = address.lng;
      meal.city = address.city;
      meal.district = address.district;
      meal.neighborhood = address.neighborhood;
    }
    if (portions > 0) meal.paused = false;
    ownedMealIds.add(meal.id);
    notifyListeners();
    persist();
    return null;
  }

  String? deleteListing(Meal meal) {
    if (!isOwnListing(meal)) return 'Yalnızca kendi ilanlarını silebilirsin.';
    final active = orders.any(
      (order) => order.mealId == meal.id && !order.cancelled && !order.delivered,
    );
    if (active) {
      return 'Bu ilanda aktif sipariş var. Önce siparişleri tamamla veya reddet.';
    }
    meals.removeWhere((item) => item.id == meal.id);
    favoriteIds.remove(meal.id);
    ownedMealIds.remove(meal.id);
    notifyListeners();
    persist();
    return null;
  }

  String? reactivateListing(
    Meal meal, {
    required int portions,
    String? pickupWindow,
    List<String>? tags,
    String? allergens,
  }) {
    if (!isOwnListing(meal)) return 'Yalnızca kendi ilanlarını düzenleyebilirsin.';
    if (portions <= 0) return 'Porsiyon sıfırdan büyük olmalı.';
    meal.portions = portions;
    meal.paused = false;
    if (pickupWindow != null && pickupWindow.trim().isNotEmpty) {
      meal.pickupWindow = pickupWindow.trim();
    }
    if (tags != null) meal.tags = [...tags];
    if (allergens != null) meal.allergens = allergens.trim();
    ownedMealIds.add(meal.id);
    notifyListeners();
    persist();
    return null;
  }

  Future<(String? error, LocalOrder? order)> reserve(
    Meal meal, {
    required UserAddress userAddress,
    int count = 1,
    String note = '',
  }) async {
    if (isOwnListing(meal)) {
      return ('OWN_LISTING', null);
    }
    if (count < 1) return ('En az 1 porsiyon seçmelisin.', null);
    if (count > maxPortionsPerOrder) {
      return ('Tek siparişte en fazla $maxPortionsPerOrder porsiyon.', null);
    }
    if (meal.pickupExpired) return ('Teslim süresi doldu. Rezervasyon kapalı.', null);
    if (!meal.isLive) return ('Bu ilan şu an yayında değil.', null);
    if (meal.portions < count) return ('Yeterli porsiyon kalmadı.', null);
    if (userAddress.city.isEmpty || userAddress.district.isEmpty) {
      return ('Sipariş için adresini seçmelisin.', null);
    }
    final total = meal.price * count;
    final deposit = (total * depositRate * 100).round() / 100;
    if (wallet + 0.001 < deposit) {
      return ('INSUFFICIENT_WALLET:${deposit.toStringAsFixed(0)}', null);
    }
    meal.portions -= count;
    wallet -= deposit;
    orderAddress = userAddress;
    final orderId = 'o${DateTime.now().millisecondsSinceEpoch}';
    final code = (Random.secure().nextInt(900000) + 100000).toString();
    _addLedger(
      amount: -deposit,
      kind: 'deposit',
      label: 'Kapora · ${meal.title} ×$count',
      orderId: orderId,
    );
    final order = LocalOrder(
      id: orderId,
      mealId: meal.id,
      mealTitle: meal.title,
      chef: meal.chef,
      portions: count,
      total: total,
      deposit: deposit,
      cashDue: total - deposit,
      code: code,
      status: 'preparing',
      createdAt: DateTime.now().toIso8601String(),
      userAddressLabel: userAddress.fullLabel,
      note: note.trim(),
    );
    orders.insert(0, order);
    await _pushNotice(
      title: 'Yeni sipariş',
      body: '${order.mealTitle} · ${order.portions} porsiyon hazırlanıyor.',
      kind: 'order_new',
      orderId: order.id,
    );
    notifyListeners();
    persist();
    return (null, order);
  }

  Future<(String? error, LocalOrder? order)> reorder(
    LocalOrder previous, {
    required UserAddress userAddress,
    int? count,
    String? note,
  }) async {
    final meal = mealById(previous.mealId);
    if (meal == null) return ('Bu yemek artık listede yok.', null);
    return reserve(
      meal,
      userAddress: userAddress,
      count: count ?? previous.portions,
      note: note ?? previous.note,
    );
  }

  Future<String?> addOrderMessage(LocalOrder order, String text, {required bool fromCook}) async {
    if (!order.canMessage) return 'Bu siparişe mesaj eklenemez.';
    final clean = text.trim();
    if (clean.isEmpty) return 'Mesaj boş olamaz.';
    order.messages.add(
      OrderMessage(
        id: 'm${DateTime.now().millisecondsSinceEpoch}',
        text: clean,
        fromCook: fromCook,
        createdAt: DateTime.now().toIso8601String(),
      ),
    );
    await _pushNotice(
      title: fromCook ? 'Aşçıdan mesaj' : 'Müşteriden mesaj',
      body: clean,
      kind: 'order_message',
      orderId: order.id,
    );
    notifyListeners();
    persist();
    return null;
  }

  Future<String?> markReady(LocalOrder order) async {
    if (!order.canAdvance) return 'Bu sipariş ilerletilemez.';
    order.status = 'ready';
    await _pushNotice(
      title: 'Teslime hazır',
      body: '${order.mealTitle} gel-al için hazır. Kod: ${order.code}',
      kind: 'order_ready',
      orderId: order.id,
    );
    notifyListeners();
    persist();
    return null;
  }

  Future<String?> cancelOrder(
    LocalOrder order, {
    required String reason,
    bool byCook = false,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) return 'İptal / red sebebi seçmelisin.';
    if (byCook) {
      if (!order.canRejectByCook) return 'Bu sipariş reddedilemez.';
    } else {
      if (!order.canCancelByCustomer) {
        if (order.awaitingPickup) {
          return 'Teslime hazır sipariş müşteri tarafından iptal edilemez.';
        }
        return 'Bu sipariş iptal edilemez.';
      }
    }
    for (final meal in meals) {
      if (meal.id == order.mealId) {
        meal.portions += order.portions;
        break;
      }
    }
    wallet += order.deposit;
    _addLedger(
      amount: order.deposit,
      kind: 'refund',
      label: byCook
          ? 'Red iadesi · ${order.mealTitle} · $cleanReason'
          : 'İptal iadesi · ${order.mealTitle} · $cleanReason',
      orderId: order.id,
    );
    order.cancelReason = cleanReason;
    order.status = 'cancelled';
    await _pushNotice(
      title: byCook ? 'Sipariş reddedildi' : 'Sipariş iptal · kapora iadesi',
      body:
          'Sebep: $cleanReason · ${order.deposit.toStringAsFixed(0)} ₺ cüzdana iade · ${order.mealTitle}',
      kind: byCook ? 'order_reject' : 'order_cancel',
      orderId: order.id,
    );
    notifyListeners();
    persist();
    return null;
  }

  Future<bool> confirmDelivery(LocalOrder order, String entered) async {
    if (order.delivered) return true;
    if (order.cancelled) return false;
    if (entered.trim() != order.code) return false;
    order.status = 'delivered';
    _addLedger(
      amount: order.cashDue,
      kind: 'cash',
      label: 'Kapıda Tahsil Edildi (Cüzdan Dışı): ${order.cashDue.toStringAsFixed(2)} ₺ · ${order.mealTitle}',
      orderId: order.id,
      cashAtDoor: true,
    );
    await _pushNotice(
      title: 'Teslim tamam',
      body:
          '${order.mealTitle} kod ile teslim edildi. Kapıda ${order.cashDue.toStringAsFixed(0)} ₺ tahsil edildi.',
      kind: 'order_delivered',
      orderId: order.id,
    );
    notifyListeners();
    persist();
    return true;
  }

  String? rateOrder(LocalOrder order, {required int stars, String review = ''}) {
    if (!order.delivered) return 'Önce teslimatı doğrula.';
    if (order.rating != null) return 'Bu sipariş zaten puanlandı.';
    if (stars < 1 || stars > 5) return '1-5 arası yıldız seç.';
    order.rating = stars;
    order.review = review.trim();
    for (final meal in meals) {
      if (meal.id == order.mealId) {
        meal.ratingSum += stars;
        meal.ratingCount += 1;
        break;
      }
    }
    notifyListeners();
    persist();
    return null;
  }
}
