import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komsuas/categories.dart';
import 'package:komsuas/geo.dart';
import 'package:komsuas/layout.dart';
import 'package:komsuas/seed.dart';
import 'package:komsuas/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('seed has titled-free meals and richer categories', () {
    final meals = seedMeals();
    expect(meals.length, 300);
    expect(mealCategories.length, greaterThan(5));
    expect(AppStore.radiusKm, 20);
    final byKind = <String, int>{};
    for (final meal in meals) {
      expect(meal.chef.contains('Usta'), isFalse);
      expect(meal.chef.contains('Hanım'), isFalse);
      expect(meal.chef.contains('Teyze'), isFalse);
      expect(meal.chef.contains('Anne'), isFalse);
      expect(meal.chef.contains('Şef'), isFalse);
      expect(meal.neighborhood.isNotEmpty, isTrue);
      expect(meal.hasAssetCover, isTrue);
      expect(meal.coverAsset.startsWith('assets/meals/'), isTrue);
      expect(meal.pickupExpired, isFalse);
      expect(meal.isOrderable, isTrue);
      byKind[meal.kind] = (byKind[meal.kind] ?? 0) + 1;
    }
    for (final kind in ['ana', 'corba', 'salata', 'borek', 'manti', 'simit', 'tatli', 'kahvalti', 'icecek', 'diger']) {
      expect(byKind[kind], 30);
    }
    expect(meals.where((m) => m.city == 'Kayseri').length, greaterThanOrEqualTo(150));
  });

  test('screen modes follow width and orientation', () {
    expect(classifyScreen(const Size(390, 844), Orientation.portrait), ScreenMode.phonePortrait);
    expect(classifyScreen(const Size(800, 390), Orientation.landscape), ScreenMode.phoneLandscape);
    expect(classifyScreen(const Size(700, 1000), Orientation.portrait), ScreenMode.tabletPortrait);
    expect(classifyScreen(const Size(1280, 800), Orientation.landscape), ScreenMode.tabletLandscape);
  });

  test('kayseri meals sit near melikgazi default', () {
    final manti = seedMeals().firstWhere((meal) => meal.chef == 'Selin Yıldız');
    expect(kmBetween(defaultBrowse.lat, defaultBrowse.lng, manti.lat, manti.lng), lessThan(5));
  });
}
