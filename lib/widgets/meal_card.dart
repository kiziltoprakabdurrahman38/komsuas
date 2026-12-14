import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

class MealCard extends StatelessWidget {
  const MealCard({
    super.key,
    required this.meal,
    required this.distanceKm,
    required this.onOpen,
    this.favorite = false,
    this.onToggleFavorite,
  });

  final Meal meal;
  final double distanceKm;
  final VoidCallback onOpen;
  final bool favorite;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final cover = coverById(meal.coverId);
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
                  Container(
                    height: 84,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        colors: [Color(cover.colors.first), Color(cover.colors.last)],
                      ),
                    ),
                    alignment: Alignment.bottomLeft,
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      meal.kindLabel,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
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
              Text(meal.chef, style: const TextStyle(color: inkSoft, fontSize: 13)),
              const SizedBox(height: 2),
              Text(
                '${meal.publicPlaceLabel} · ${distanceKm.toStringAsFixed(1)} km',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: inkSoft, fontSize: 12),
              ),
              if (meal.pickupWindow.isNotEmpty)
                Text('Gel-al ${meal.pickupWindow}', style: const TextStyle(color: inkSoft, fontSize: 11)),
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
