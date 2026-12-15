import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../geo.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/meal_card.dart';
import '../widgets/meal_detail.dart';
import '../widgets/notification_banner.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, required this.store, this.onManageKitchen});

  final AppStore store;
  final VoidCallback? onManageKitchen;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _map = MapController();
  bool _satellite = false;
  String? _selectedId;
  PriceFilter _priceFilter = PriceFilter.all;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    _map.dispose();
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  List<Meal> _meals() {
    return widget.store.mealsWithin(
      AppStore.nearbyFallbackKm,
      priceFilter: _priceFilter,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final meals = _meals();
    Meal? selected;
    if (_selectedId != null) {
      for (final meal in meals) {
        if (meal.id == _selectedId) {
          selected = meal;
          break;
        }
      }
    }
    final center = LatLng(store.centerLat, store.centerLng);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Keşfet', style: brandTitle(context)),
                      Text(
                        '${meals.length} açık ilan · ${store.browseChipLabel}',
                        style: const TextStyle(color: inkSoft, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                NotificationBellButton(store: store),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              children: [
                for (final entry in priceFilterLabels.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: _priceFilter == entry.key,
                      onSelected: (_) => setState(() => _priceFilter = entry.key),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _map,
                      options: MapOptions(
                        initialCenter: center,
                        initialZoom: 12.2,
                        minZoom: 4,
                        maxZoom: 18,
                        onTap: (_, _) => setState(() => _selectedId = null),
                      ),
                      children: [
                        TileLayer(
                          key: ValueKey(_satellite),
                          urlTemplate: _satellite
                              ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
                              : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.komsuas.komsuas',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: center,
                              width: 28,
                              height: 28,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                              ),
                            ),
                            for (final meal in meals)
                              Marker(
                                point: LatLng(meal.lat, meal.lng),
                                width: 42,
                                height: 42,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() => _selectedId = meal.id);
                                    _map.move(LatLng(meal.lat, meal.lng), 14);
                                  },
                                  child: Icon(
                                    Icons.restaurant,
                                    color: meal.id == selected?.id
                                        ? brandDeep
                                        : meal.pickupExpired
                                            ? const Color(0xFF991B1B)
                                            : brand,
                                    size: meal.id == selected?.id ? 36 : 30,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        elevation: 2,
                        child: IconButton(
                          tooltip: _satellite ? 'Harita' : 'Uydu',
                          onPressed: () => setState(() => _satellite = !_satellite),
                          icon: Icon(_satellite ? Icons.map_outlined : Icons.satellite_alt),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            flex: 2,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottomInset),
              child: Builder(
                builder: (context) {
                  final meal = selected;
                  if (meal == null) {
                    return const Center(
                      child: Text(
                        'Haritadaki bir pine dokunarak yemek önizlemesi aç.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: inkSoft),
                      ),
                    );
                  }
                  return MealCard(
                    meal: meal,
                    distanceKm: kmBetween(store.centerLat, store.centerLng, meal.lat, meal.lng),
                    favorite: store.isFavorite(meal.id),
                    onToggleFavorite: () => store.toggleFavorite(meal.id),
                    onOpen: () => showMealDetail(
                      context,
                      store,
                      meal,
                      onManageKitchen: widget.onManageKitchen,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
