import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'geo.dart';
import 'location_service.dart';
import 'models.dart';
import 'notification_service.dart';
import 'seed.dart';

class KitchenEarnings {
  const KitchenEarnings({
    required this.earned,
    required this.pendingDeposit,
    required this.cashAtDoor,
  });

  final double earned;
  final double pendingDeposit;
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
  });

  static const _key = 'komsuas_local_v6';
  static const depositRate = 0.30;
  static const radiusKm = 20.0;
  static const nearbyFallbackKm = 40.0;

  final List<Meal> meals;
  final List<LocalOrder> orders;
  final List<AppNotification> notifications;
  final Set<String> favoriteIds;
  double wallet;
  String displayName;
  UserAddress browseAddress;
  UserAddress? orderAddress;
  bool useGpsBrowse;

  String? latestBannerId;

  double get centerLat => browseAddress.lat;
  double get centerLng => browseAddress.lng;

  int get unreadNotificationCount => notifications.where((item) => !item.read).length;

  List<Meal> get cookListings => meals.where((meal) => meal.userAdded).toList();

  List<Meal> get favoriteMeals => meals.where((meal) => favoriteIds.contains(meal.id)).toList();

  KitchenEarnings get kitchenEarnings {
    final cook = cookOrders();
    var earned = 0.0;
    var pendingDeposit = 0.0;
    var cashAtDoor = 0.0;
    for (final order in cook) {
      if (order.delivered) {
        earned += order.total;
      } else if (!order.cancelled) {
        pendingDeposit += order.deposit;
        cashAtDoor += order.cashDue;
      }
    }
    return KitchenEarnings(earned: earned, pendingDeposit: pendingDeposit, cashAtDoor: cashAtDoor);
  }

  List<LocalOrder> cookOrders({String status = 'all'}) {
    final ids = cookListings.map((meal) => meal.id).toSet();
    final rows = orders.where((order) {
      if (ids.isEmpty) return true;
      return ids.contains(order.mealId) || order.chef == displayName;
    }).toList();
    if (status == 'all') return rows;
    return rows.where((order) => order.status == status).toList();
  }

  static Future<AppStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key) ??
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
        displayName: 'Abdurrahman Kızıltoprak',
        browseAddress: defaultBrowse,
        orderAddress: null,
        useGpsBrowse: true,
        favoriteIds: {},
        notifications: [],
      );
    } else {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      store = AppStore(
        meals: (json['meals'] as List<dynamic>)
            .map((item) => Meal.fromJson(item as Map<String, dynamic>))
            .toList(),
        orders: (json['orders'] as List<dynamic>)
            .map((item) => LocalOrder.fromJson(item as Map<String, dynamic>))
            .toList(),
        wallet: (json['wallet'] as num).toDouble(),
        displayName: json['displayName'] as String? ?? 'Abdurrahman Kızıltoprak',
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
        notifications: (json['notifications'] as List<dynamic>? ?? const [])
            .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
            .toList(),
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
        'browseAddress': browseAddress.toJson(),
        'orderAddress': orderAddress?.toJson(),
        'useGpsBrowse': useGpsBrowse,
        'favoriteIds': favoriteIds.toList(),
        'notifications': notifications.map((item) => item.toJson()).toList(),
      }),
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
    await NotificationService.show(title: title, body: body);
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

  Future<bool> refreshGpsIfNeeded() async {
    if (!useGpsBrowse) return false;
    final position = await LocationService.currentPosition();
    if (position == null) return false;
    browseAddress = UserAddress(
      city: browseAddress.city,
      district: browseAddress.district,
      neighborhood: browseAddress.neighborhood,
      street: browseAddress.street,
      lat: position.latitude,
      lng: position.longitude,
      fromGps: true,
      note: 'Cihaz konumu',
    );
    notifyListeners();
    await persist();
    return true;
  }

  Future<bool> useDeviceLocation() async {
    final position = await LocationService.currentPosition();
    if (position == null) return false;
    useGpsBrowse = true;
    browseAddress = UserAddress(
      city: '',
      district: '',
      neighborhood: '',
      lat: position.latitude,
      lng: position.longitude,
      fromGps: true,
      note: 'Cihaz konumu',
    );
    notifyListeners();
    await persist();
    return true;
  }

  void setBrowseAddress(UserAddress address) {
    useGpsBrowse = address.fromGps;
    browseAddress = address;
    notifyListeners();
    persist();
  }

  void setOrderAddress(UserAddress address) {
    orderAddress = address;
    notifyListeners();
    persist();
  }

  void topUp(double amount) {
    wallet += amount;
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

  int get activeListingCount => meals.where((meal) => meal.userAdded && meal.isLive).length;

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
    if (completed >= 3) badges.add('Hızlı Teslimat');
    if (chefMeals.any((meal) => meal.userAdded)) badges.add('Komşu Mutfağı');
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

  List<Meal> mealsWithin(double km, {String kind = 'all', String query = '', bool favoritesOnly = false}) {
    final q = query.trim().toLowerCase();
    final rows = meals.where((meal) {
      if (!meal.isLive) return false;
      if (favoritesOnly && !favoriteIds.contains(meal.id)) return false;
      if (kind != 'all' && meal.kind != kind) return false;
      if (kmBetween(centerLat, centerLng, meal.lat, meal.lng) > km) return false;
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
    meals.insert(
      0,
      Meal(
        id: 'u${DateTime.now().millisecondsSinceEpoch}',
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
    notifyListeners();
    persist();
    return null;
  }

  String? updateListingPortions(Meal meal, int portions) {
    if (!meal.userAdded) return 'Yalnızca kendi ilanlarını düzenleyebilirsin.';
    if (portions < 0) return 'Porsiyon negatif olamaz.';
    meal.portions = portions;
    if (portions > 0) meal.paused = false;
    notifyListeners();
    persist();
    return null;
  }

  String? setListingPaused(Meal meal, bool paused) {
    if (!meal.userAdded) return 'Yalnızca kendi ilanlarını düzenleyebilirsin.';
    meal.paused = paused;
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
    if (!meal.userAdded) return 'Yalnızca kendi ilanlarını düzenleyebilirsin.';
    if (portions <= 0) return 'Porsiyon sıfırdan büyük olmalı.';
    meal.portions = portions;
    meal.paused = false;
    if (pickupWindow != null && pickupWindow.trim().isNotEmpty) {
      meal.pickupWindow = pickupWindow.trim();
    }
    if (tags != null) meal.tags = [...tags];
    if (allergens != null) meal.allergens = allergens.trim();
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
    if (count < 1) return ('En az 1 porsiyon seçmelisin.', null);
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
    final code = (Random.secure().nextInt(900000) + 100000).toString();
    final order = LocalOrder(
      id: 'o${DateTime.now().millisecondsSinceEpoch}',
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

  Future<(String? error, LocalOrder? order)> reorder(LocalOrder previous, {int? count}) async {
    final meal = mealById(previous.mealId);
    if (meal == null) return ('Bu yemek artık listede yok.', null);
    final address = orderAddress;
    if (address == null || address.city.isEmpty) {
      return ('Tekrar sipariş için kayıtlı adres gerekli.', null);
    }
    return reserve(
      meal,
      userAddress: address,
      count: count ?? previous.portions,
      note: previous.note,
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

  Future<String?> cancelOrder(LocalOrder order) async {
    if (!order.canCancel) return 'Bu sipariş iptal edilemez.';
    for (final meal in meals) {
      if (meal.id == order.mealId) {
        meal.portions += order.portions;
        break;
      }
    }
    wallet += order.deposit;
    order.status = 'cancelled';
    await _pushNotice(
      title: 'Sipariş iptal · kapora iadesi',
      body: '${order.deposit.toStringAsFixed(0)} ₺ cüzdana iade edildi · ${order.mealTitle}',
      kind: 'order_cancel',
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
    await _pushNotice(
      title: 'Teslim tamam',
      body: '${order.mealTitle} kod ile teslim edildi.',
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
