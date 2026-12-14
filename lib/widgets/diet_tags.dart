import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

class DietTagWrap extends StatelessWidget {
  const DietTagWrap({super.key, required this.tags, this.allergens = '', this.compact = false});

  final List<String> tags;
  final String allergens;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final items = <String>[
      ...tags,
      if (allergens.trim().isNotEmpty && !tags.any((tag) => allergens.toLowerCase().contains(tag.toLowerCase())))
        allergens.trim(),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tag in items.take(compact ? 3 : 8))
          Container(
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: compact ? 3 : 5),
            decoration: BoxDecoration(
              color: brand.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: brand.withValues(alpha: 0.25)),
            ),
            child: Text(
              tag,
              style: TextStyle(
                color: brandDeep,
                fontWeight: FontWeight.w700,
                fontSize: compact ? 10 : 12,
              ),
            ),
          ),
      ],
    );
  }
}

class DietTagPicker extends StatelessWidget {
  const DietTagPicker({super.key, required this.selected, required this.onChanged});

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final tag in dietTagOptions)
          FilterChip(
            label: Text(tag),
            selected: selected.contains(tag),
            onSelected: (value) {
              final next = {...selected};
              if (value) {
                next.add(tag);
              } else {
                next.remove(tag);
              }
              onChanged(next);
            },
            selectedColor: brand.withValues(alpha: 0.18),
            checkmarkColor: brandDeep,
          ),
      ],
    );
  }
}
