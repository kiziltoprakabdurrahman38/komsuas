import 'categories.dart';

const dietTagOptions = <String>[
  'Vejetaryen',
  'Glutensiz',
  'Acılı',
  'Kuruyemiş İçerir',
];

const dietFilterOptions = <String>[
  'Vejetaryen',
  'Glutensiz',
  'Acılı',
  'Kuruyemiş İçermez',
];

const customerCancelReasons = <String>[
  'Planım değişti',
  'Yanlış porsiyon/konum',
  'Saate yetişemeyeceğim',
];

const cookRejectReasons = <String>[
  'Malzeme tükendi',
  'Mutfak kapalı / acil durum',
  'Saate yetişmeyecek',
];

const customerQuickMessages = <String>[
  "Yola çıktım, 10 dk'ya kapıdayım",
  'Kapının önündeyim',
];

const cookQuickMessages = <String>[
  'Yemeğiniz hazır, teslim alabilirsiniz',
  'Biraz gecikebilir, 10 dk içinde hazır',
];

/// "18:00 - 20:30" veya "22:00 - 01:00" → (başlangıç, bitiş) dakika.
({int start, int end})? parsePickupWindowMinutes(String window) {
  final match = RegExp(r'(\d{1,2}):(\d{2})\s*[-–]\s*(\d{1,2}):(\d{2})').firstMatch(window.trim());
  if (match == null) return null;
  final h1 = int.tryParse(match.group(1)!);
  final m1 = int.tryParse(match.group(2)!);
  final h2 = int.tryParse(match.group(3)!);
  final m2 = int.tryParse(match.group(4)!);
  if (h1 == null || m1 == null || h2 == null || m2 == null) return null;
  if (h1 > 23 || m1 > 59 || h2 > 23 || m2 > 59) return null;
  return (start: h1 * 60 + m1, end: h2 * 60 + m2);
}

/// Gece yarısını aşan aralıklarda (bitiş < başlangıç) bitiş ertesi gün sayılır.
bool pickupWindowExpired(String window, [DateTime? now]) {
  final parsed = parsePickupWindowMinutes(window);
  if (parsed == null) return false;
  final n = now ?? DateTime.now();
  final nowMin = n.hour * 60 + n.minute;
  if (parsed.end < parsed.start) {
    // Aktif: now >= start VEYA now <= end. Dolu: aradaki gündüz boşluğu.
    return nowMin > parsed.end && nowMin < parsed.start;
  }
  return nowMin > parsed.end;
}

enum PriceFilter { all, under120, mid120to220, over220 }

const priceFilterLabels = <PriceFilter, String>{
  PriceFilter.all: 'Tümü',
  PriceFilter.under120: '₺120 altı',
  PriceFilter.mid120to220: '₺120 - ₺220',
  PriceFilter.over220: '₺220+',
};

class Meal {
  Meal({
    required this.id,
    required this.title,
    required this.chef,
    required this.price,
    required this.portions,
    required this.lat,
    required this.lng,
    required this.city,
    required this.district,
    required this.description,
    required this.kind,
    this.neighborhood = '',
    this.userAdded = false,
    this.pickupWindow = '18:00 - 20:30',
    this.allergens = '',
    this.coverId = 'ev',
    this.coverPath = '',
    this.coverAsset = '',
    this.coverImageUrl = '',
    this.ratingSum = 0,
    this.ratingCount = 0,
    List<String>? tags,
    this.paused = false,
  }) : tags = tags ?? <String>[];

  final String id;
  String title;
  String chef;
  double price;
  int portions;
  double lat;
  double lng;
  String city;
  String district;
  String neighborhood;
  String description;
  final String kind;
  final bool userAdded;
  String pickupWindow;
  String allergens;
  String coverId;
  String coverPath;
  /// Bundled asset path e.g. assets/meals/meal_01.jpg
  String coverAsset;
  /// Optional network fallback for the cover.
  String coverImageUrl;
  double ratingSum;
  int ratingCount;
  List<String> tags;
  bool paused;

  bool get hasCustomCover => coverPath.trim().isNotEmpty;
  bool get hasAssetCover => coverAsset.trim().startsWith('assets/');
  bool get hasNetworkCover => coverImageUrl.trim().isNotEmpty;
  /// Bundled meal photo path (alias for coverAsset).
  String get imageAsset => coverAsset;
  bool get isLive => !paused && portions > 0;
  bool get pickupExpired => pickupWindowExpired(pickupWindow);
  bool get isOrderable => isLive && !pickupExpired;

  String get kindLabel => categoryLabel(kind);

  String get publicPlaceLabel {
    final parts = [if (neighborhood.isNotEmpty) neighborhood, district, city];
    return parts.join(', ');
  }

  String get placeLabel => publicPlaceLabel;

  double? get ratingAverage => ratingCount == 0 ? null : ratingSum / ratingCount;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'chef': chef,
        'price': price,
        'portions': portions,
        'lat': lat,
        'lng': lng,
        'city': city,
        'district': district,
        'neighborhood': neighborhood,
        'description': description,
        'kind': kind,
        'userAdded': userAdded,
        'pickupWindow': pickupWindow,
        'allergens': allergens,
        'coverId': coverId,
        'coverPath': coverPath,
        'coverAsset': coverAsset,
        'coverImageUrl': coverImageUrl,
        'ratingSum': ratingSum,
        'ratingCount': ratingCount,
        'tags': tags,
        'paused': paused,
      };

  factory Meal.fromJson(Map<String, dynamic> json) {
    return Meal(
      id: json['id'] as String,
      title: json['title'] as String,
      chef: json['chef'] as String,
      price: (json['price'] as num).toDouble(),
      portions: (json['portions'] as num).toInt(),
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      city: json['city'] as String,
      district: json['district'] as String,
      neighborhood: json['neighborhood'] as String? ?? '',
      description: json['description'] as String,
      kind: _migrateKind(json['kind'] as String? ?? 'ana'),
      userAdded: json['userAdded'] as bool? ?? false,
      pickupWindow: json['pickupWindow'] as String? ?? '18:00 - 20:30',
      allergens: json['allergens'] as String? ?? '',
      coverId: json['coverId'] as String? ?? 'ev',
      coverPath: json['coverPath'] as String? ?? '',
      coverAsset: json['coverAsset'] as String? ?? '',
      coverImageUrl: json['coverImageUrl'] as String? ?? '',
      ratingSum: (json['ratingSum'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      tags: [
        for (final tag in (json['tags'] as List<dynamic>? ?? const [])) tag as String,
      ],
      paused: json['paused'] as bool? ?? false,
    );
  }

  static String _migrateKind(String kind) {
    if (kind == 'hamur') return 'manti';
    return kind;
  }
}

class UserAddress {
  const UserAddress({
    required this.city,
    required this.district,
    required this.neighborhood,
    required this.lat,
    required this.lng,
    this.street = '',
    this.note = '',
    this.fromGps = false,
  });

  final String city;
  final String district;
  final String neighborhood;
  final String street;
  final String note;
  final double lat;
  final double lng;
  final bool fromGps;

  String get shortLabel {
    if (fromGps && city.isEmpty) return 'Yakınım (GPS)';
    if (neighborhood.isNotEmpty) return '$neighborhood, $district';
    if (district.isNotEmpty) return '$district, $city';
    return city.isEmpty ? 'Adres seçilmedi' : city;
  }

  String get fullLabel {
    final parts = <String>[
      if (street.trim().isNotEmpty) street.trim(),
      if (neighborhood.isNotEmpty) neighborhood,
      if (district.isNotEmpty) district,
      if (city.isNotEmpty) city,
    ];
    if (parts.isEmpty) return fromGps ? 'Yakınım (GPS)' : 'Adres seçilmedi';
    return parts.join(', ');
  }

  UserAddress copyWith({
    String? city,
    String? district,
    String? neighborhood,
    String? street,
    String? note,
    double? lat,
    double? lng,
    bool? fromGps,
  }) {
    return UserAddress(
      city: city ?? this.city,
      district: district ?? this.district,
      neighborhood: neighborhood ?? this.neighborhood,
      street: street ?? this.street,
      note: note ?? this.note,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      fromGps: fromGps ?? this.fromGps,
    );
  }

  Map<String, dynamic> toJson() => {
        'city': city,
        'district': district,
        'neighborhood': neighborhood,
        'street': street,
        'note': note,
        'lat': lat,
        'lng': lng,
        'fromGps': fromGps,
      };

  factory UserAddress.fromJson(Map<String, dynamic> json) {
    return UserAddress(
      city: json['city'] as String? ?? '',
      district: json['district'] as String? ?? '',
      neighborhood: json['neighborhood'] as String? ?? '',
      street: json['street'] as String? ?? '',
      note: json['note'] as String? ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 38.7205,
      lng: (json['lng'] as num?)?.toDouble() ?? 35.4826,
      fromGps: json['fromGps'] as bool? ?? false,
    );
  }
}

class OrderMessage {
  OrderMessage({
    required this.id,
    required this.text,
    required this.fromCook,
    required this.createdAt,
  });

  final String id;
  final String text;
  final bool fromCook;
  final String createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'fromCook': fromCook,
        'createdAt': createdAt,
      };

  factory OrderMessage.fromJson(Map<String, dynamic> json) {
    return OrderMessage(
      id: json['id'] as String,
      text: json['text'] as String,
      fromCook: json['fromCook'] as bool? ?? false,
      createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

/// preparing → ready → delivered | cancelled
class LocalOrder {
  LocalOrder({
    required this.id,
    required this.mealId,
    required this.mealTitle,
    required this.chef,
    required this.portions,
    required this.total,
    required this.deposit,
    required this.cashDue,
    required this.code,
    required this.status,
    required this.createdAt,
    this.userAddressLabel = '',
    this.rating,
    this.review = '',
    this.note = '',
    this.cancelReason = '',
    List<OrderMessage>? messages,
  }) : messages = messages ?? <OrderMessage>[];

  final String id;
  final String mealId;
  final String mealTitle;
  final String chef;
  final int portions;
  final double total;
  final double deposit;
  final double cashDue;
  final String code;
  String status;
  final String createdAt;
  final String userAddressLabel;
  int? rating;
  String review;
  final String note;
  String cancelReason;
  final List<OrderMessage> messages;

  bool get delivered => status == 'delivered';
  bool get cancelled => status == 'cancelled';
  /// Müşteri: yalnızca hazırlanıyor (pending/preparing).
  bool get canCancelByCustomer => status == 'preparing' || status == 'reserved';
  /// Aşçı: teslim öncesi red.
  bool get canRejectByCook => status == 'preparing' || status == 'reserved' || status == 'ready';
  bool get canCancel => canCancelByCustomer || canRejectByCook;
  bool get canAdvance => status == 'preparing' || status == 'reserved';
  bool get awaitingPickup => status == 'ready';
  bool get canRate => delivered && rating == null;
  bool get canMessage => !cancelled && !delivered;

  String get statusLabel {
    switch (status) {
      case 'ready':
        return 'Teslime hazır';
      case 'delivered':
        return 'Teslim edildi';
      case 'cancelled':
        return 'İptal edildi';
      case 'reserved':
      case 'preparing':
      default:
        return 'Hazırlanıyor';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'mealId': mealId,
        'mealTitle': mealTitle,
        'chef': chef,
        'portions': portions,
        'total': total,
        'deposit': deposit,
        'cashDue': cashDue,
        'code': code,
        'status': status,
        'createdAt': createdAt,
        'userAddressLabel': userAddressLabel,
        'rating': rating,
        'review': review,
        'note': note,
        'cancelReason': cancelReason,
        'messages': messages.map((item) => item.toJson()).toList(),
      };

  factory LocalOrder.fromJson(Map<String, dynamic> json) {
    var status = json['status'] as String? ?? 'preparing';
    if (status == 'reserved') status = 'preparing';
    return LocalOrder(
      id: json['id'] as String,
      mealId: json['mealId'] as String,
      mealTitle: json['mealTitle'] as String,
      chef: json['chef'] as String,
      portions: (json['portions'] as num).toInt(),
      total: (json['total'] as num).toDouble(),
      deposit: (json['deposit'] as num).toDouble(),
      cashDue: (json['cashDue'] as num).toDouble(),
      code: json['code'] as String,
      status: status,
      createdAt: json['createdAt'] as String,
      userAddressLabel: json['userAddressLabel'] as String? ?? '',
      rating: (json['rating'] as num?)?.toInt(),
      review: json['review'] as String? ?? '',
      note: json['note'] as String? ?? '',
      cancelReason: json['cancelReason'] as String? ?? '',
      messages: [
        for (final item in (json['messages'] as List<dynamic>? ?? const []))
          OrderMessage.fromJson(item as Map<String, dynamic>),
      ],
    );
  }
}

class WalletEntry {
  WalletEntry({
    required this.id,
    required this.amount,
    required this.kind,
    required this.label,
    required this.createdAt,
    this.orderId,
    this.cashAtDoor = false,
  });

  final String id;
  final double amount;
  /// topup | deposit | refund | cash
  final String kind;
  final String label;
  final String createdAt;
  final String? orderId;
  /// Kapıda %70 tahsilat — cüzdan bakiyesine yansımaz.
  final bool cashAtDoor;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'kind': kind,
        'label': label,
        'createdAt': createdAt,
        'orderId': orderId,
        'cashAtDoor': cashAtDoor,
      };

  factory WalletEntry.fromJson(Map<String, dynamic> json) {
    final kind = json['kind'] as String? ?? 'topup';
    return WalletEntry(
      id: json['id'] as String,
      amount: (json['amount'] as num).toDouble(),
      kind: kind,
      label: json['label'] as String? ?? '',
      createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
      orderId: json['orderId'] as String?,
      cashAtDoor: json['cashAtDoor'] as bool? ?? kind == 'cash',
    );
  }
}

class MealCover {
  const MealCover(this.id, this.label, this.colors);
  final String id;
  final String label;
  final List<int> colors;
}

const coverPresets = <MealCover>[
  MealCover('ev', 'Ev yemeği', [0xFFA7F3D0, 0xFF0F766E]),
  MealCover('corba', 'Çorba', [0xFFBAE6FD, 0xFF0284C7]),
  MealCover('tatli', 'Tatlı', [0xFFFDE68A, 0xFFF59E0B]),
  MealCover('hamur', 'Hamur / Börek', [0xFFFED7AA, 0xFFEA580C]),
  MealCover('salata', 'Salata', [0xFFBBF7D0, 0xFF16A34A]),
  MealCover('kahvalti', 'Kahvaltı', [0xFFFBCFE8, 0xFFDB2777]),
  MealCover('icecek', 'İçecek', [0xFFA5F3FC, 0xFF0891B2]),
  MealCover('etli', 'Etli yemek', [0xFFFECACA, 0xFFB91C1C]),
];

MealCover coverById(String id) {
  for (final cover in coverPresets) {
    if (cover.id == id) return cover;
  }
  return coverPresets.first;
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.kind = 'info',
    this.read = false,
    this.orderId,
  });

  final String id;
  final String title;
  final String body;
  final String createdAt;
  final String kind;
  bool read;
  final String? orderId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'createdAt': createdAt,
        'kind': kind,
        'read': read,
        'orderId': orderId,
      };

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      createdAt: json['createdAt'] as String,
      kind: json['kind'] as String? ?? 'info',
      read: json['read'] as bool? ?? false,
      orderId: json['orderId'] as String?,
    );
  }
}

class ChefProfile {
  ChefProfile({
    required this.name,
    required this.meals,
    required this.reviews,
    required this.completedOrders,
    required this.ratingAverage,
    required this.ratingCount,
    required this.badges,
  });

  final String name;
  final List<Meal> meals;
  final List<LocalOrder> reviews;
  final int completedOrders;
  final double? ratingAverage;
  final int ratingCount;
  final List<String> badges;
}
