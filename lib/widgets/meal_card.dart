import 'package:flutter/material.dart';

import '../cover_image.dart';
import '../models.dart';
import '../theme.dart';
import 'diet_tags.dart';

class MealCard extends StatelessWidget {
  const MealCard({
    super.key,
    required this.meal,
    required this.distanceKm,
    required this.onOpen,
    this.favorite = false,
    this.onToggleFavorite,
    this.onChefTap,
  });

  final Meal meal;
  final double distanceKm;
  final VoidCallback onOpen;
  final bool favorite;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onChefTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Opacity(
                    opacity: meal.isOrderable ? 1 : 0.72,
                    child: MealCoverVisual(meal: meal, height: 84, borderRadius: 16),
                  ),
                  if (meal.pickupExpired)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF991B1B),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Teslim süresi doldu',
                          style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  if (!meal.pickupExpired && meal.portions <= 0)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF475569),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Tükendi',
                          style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  if (onToggleFavorite != null)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: const CircleBorder(),
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: onToggleFavorite,
                          icon: Icon(
                            favorite ? Icons.favorite : Icons.favorite_border,
                            color: favorite ? Colors.redAccent : brandDeep,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                meal.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, height: 1.2),
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: onChefTap,
                child: Text(
                  meal.chef,
                  style: TextStyle(
                    color: onChefTap != null ? brandDeep : inkSoft,
                    fontSize: 13,
                    fontWeight: onChefTap != null ? FontWeight.w700 : FontWeight.w400,
                    decoration: onChefTap != null ? TextDecoration.underline : null,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${meal.publicPlaceLabel} · ${distanceKm.toStringAsFixed(1)} km',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: inkSoft, fontSize: 12),
              ),
              if (meal.pickupWindow.isNotEmpty)
                Text('Gel-al ${meal.pickupWindow}', style: const TextStyle(color: inkSoft, fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              DietTagWrap(tags: meal.tags, allergens: meal.allergens, compact: true),
              const Spacer(),
              Row(
                children: [
                  Text(
                    '${meal.price.toStringAsFixed(0)} ₺',
                    style: const TextStyle(color: brandDeep, fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  const Spacer(),
                  Text(
                    meal.portions > 0 ? '${meal.portions} porsiyon' : 'Tükendi',
                    style: const TextStyle(color: inkSoft, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onOpen,
                  style: FilledButton.styleFrom(
                    backgroundColor: brand,
                    minimumSize: const Size.fromHeight(40),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('İncele'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
