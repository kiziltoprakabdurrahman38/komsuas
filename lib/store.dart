import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'geo.dart';
import 'location_service.dart';
import 'models.dart';
import 'seed.dart';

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
  });

  static const _key = 'komsuas_local_v4';
  static const depositRate = 0.30;
  static const radiusKm = 20.0;
  static const nearbyFallbackKm = 40.0;

  final List<Meal> meals;
  final List<LocalOrder> orders;
  final Set<String> favoriteIds;
  double wallet;
  String displayName;
  UserAddress browseAddress;
  UserAddress? orderAddress;
  bool useGpsBrowse;

  double get centerLat => browseAddress.lat;
  double get centerLng => browseAddress.lng;

  static Future<AppStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key) ?? prefs.getString('komsuas_local_v3') ?? prefs.getString('komsuas_local_v2');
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
      }),
    );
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

  int get activeListingCount => meals.where((meal) => meal.userAdded && meal.portions > 0).length;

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

  List<Meal> mealsWithin(double km, {String kind = 'all', String query = '', bool favoritesOnly = false}) {
    final q = query.trim().toLowerCase();
    final rows = meals.where((meal) {
      if (meal.portions <= 0) return false;
      if (favoritesOnly && !favoriteIds.contains(meal.id)) return false;
      if (kind != 'all' && meal.kind != kind) return false;
      if (kmBetween(centerLat, centerLng, meal.lat, meal.lng) > km) return false;
      if (q.isEmpty) return true;
      final blob = '${meal.title} ${meal.chef} ${meal.description} ${meal.city} ${meal.district}'.toLowerCase();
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
      ),
    );
    notifyListeners();
    persist();
    return null;
  }

  (String? error, LocalOrder? order) reserve(
    Meal meal, {
    required UserAddress userAddress,
    int count = 1,
  }) {
    if (count < 1) return ('En az 1 porsiyon seçmelisin.', null);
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
    );
    orders.insert(0, order);
    notifyListeners();
    persist();
    return (null, order);
  }

  String? markReady(LocalOrder order) {
    if (!order.canAdvance) return 'Bu sipariş ilerletilemez.';
    order.status = 'ready';
    notifyListeners();
    persist();
    return null;
  }

  String? cancelOrder(LocalOrder order) {
    if (!order.canCancel) return 'Bu sipariş iptal edilemez.';
    for (final meal in meals) {
      if (meal.id == order.mealId) {
        meal.portions += order.portions;
        break;
      }
    }
    wallet += order.deposit;
    order.status = 'cancelled';
    notifyListeners();
    persist();
    return null;
  }

  bool confirmDelivery(LocalOrder order, String entered) {
    if (order.delivered) return true;
    if (order.cancelled) return false;
    if (entered.trim() != order.code) return false;
    order.status = 'delivered';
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
