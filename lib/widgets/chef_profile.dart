import 'package:flutter/material.dart';

import '../geo.dart';
import '../store.dart';
import '../theme.dart';
import 'diet_tags.dart';
import 'meal_detail.dart';

Future<void> showChefProfile(BuildContext context, AppStore store, String chefName) async {
  final profile = store.chefProfile(chefName);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      final bottom = MediaQuery.viewInsetsOf(context).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.82,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (context, scroll) {
            return SafeArea(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0x22000000),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: brand.withValues(alpha: 0.12),
                        child: Text(
                          chefName.isNotEmpty ? chefName.substring(0, 1).toUpperCase() : '?',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: brandDeep),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(chefName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                            Text(
                              profile.ratingAverage == null
                                  ? '${profile.completedOrders} tamamlanan sipariş'
                                  : '★ ${profile.ratingAverage!.toStringAsFixed(1)} · ${profile.ratingCount} puan · ${profile.completedOrders} teslim',
                              style: const TextStyle(color: inkSoft),
                            ),
                          ],
                        ),
                      ),
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                    ],
                  ),
                  if (profile.badges.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final badge in profile.badges)
                          Chip(
                            avatar: Icon(
                              badge.contains('Puan') ? Icons.star : Icons.bolt,
                              size: 16,
                              color: brandDeep,
                            ),
                            label: Text(badge, style: const TextStyle(fontWeight: FontWeight.w700)),
                            backgroundColor: sage,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text('Müşteri yorumları', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  if (profile.reviews.isEmpty)
                    const Text('Henüz yorum yok.', style: TextStyle(color: inkSoft))
                  else
                    ...profile.reviews.take(8).map((order) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: sage,
                          borderRadius: BorderRadius.circular(14),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${order.mealTitle} · ${order.rating}★', style: const TextStyle(fontWeight: FontWeight.w700)),
                                if (order.review.isNotEmpty)
                                  Text(order.review, style: const TextStyle(color: inkSoft, height: 1.35)),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 12),
                  const Text('Yayındaki yemekler', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  if (profile.meals.isEmpty)
                    const Text('Şu an yayında ilan yok.', style: TextStyle(color: inkSoft))
                  else
                    ...profile.meals.map((meal) {
                      final km = kmBetween(store.centerLat, store.centerLng, meal.lat, meal.lng);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          tileColor: sage,
                          title: Text(meal.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${meal.pickupWindow} · ${km.toStringAsFixed(1)} km · ${meal.price.toStringAsFixed(0)} ₺'),
                              DietTagWrap(tags: meal.tags, allergens: meal.allergens, compact: true),
                            ],
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.pop(context);
                            showMealDetail(context, store, meal);
                          },
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}
