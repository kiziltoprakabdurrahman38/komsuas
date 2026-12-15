import 'package:flutter/material.dart';

import '../categories.dart';
import '../geo.dart';
import '../layout.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'address_picker.dart';
import 'chef_profile.dart';
import 'meal_card.dart';
import 'meal_detail.dart';
import 'notification_banner.dart';

enum _SortMode { nearest, cheapest, newest, topRated }

class MarketView extends StatefulWidget {
  const MarketView({
    super.key,
    required this.store,
    required this.autofocusSearch,
    this.onManageKitchen,
  });

  final AppStore store;
  final bool autofocusSearch;
  final VoidCallback? onManageKitchen;

  @override
  State<MarketView> createState() => _MarketViewState();
}

class _MarketViewState extends State<MarketView> {
  final _query = TextEditingController();
  String _kind = 'all';
  _SortMode _sort = _SortMode.nearest;
  bool _favoritesOnly = false;
  bool _expandedNearby = false;
  bool _showSoldOut = false;
  PriceFilter _priceFilter = PriceFilter.all;
  final Set<String> _dietTags = {};

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
  }

  @override
  void didUpdateWidget(covariant MarketView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_onStore);
      widget.store.addListener(_onStore);
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    _query.dispose();
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  double get _radius => _expandedNearby ? AppStore.nearbyFallbackKm : AppStore.radiusKm;

  List<Meal> _visible() {
    final store = widget.store;
    final rows = store.mealsWithin(
      _radius,
      kind: _kind,
      query: _query.text,
      favoritesOnly: _favoritesOnly,
      includeSoldOut: _showSoldOut,
      dietTags: _dietTags,
      priceFilter: _priceFilter,
    );
    rows.sort((a, b) {
      switch (_sort) {
        case _SortMode.cheapest:
          return a.price.compareTo(b.price);
        case _SortMode.newest:
          return b.id.compareTo(a.id);
        case _SortMode.topRated:
          final ra = a.ratingAverage ?? -1;
          final rb = b.ratingAverage ?? -1;
          final cmp = rb.compareTo(ra);
          if (cmp != 0) return cmp;
          return b.ratingCount.compareTo(a.ratingCount);
        case _SortMode.nearest:
          final da = kmBetween(store.centerLat, store.centerLng, a.lat, a.lng);
          final db = kmBetween(store.centerLat, store.centerLng, b.lat, b.lng);
          return da.compareTo(db);
      }
    });
    return rows;
  }

  Future<void> _refresh() async {
    final ok = await widget.store.refreshGpsIfNeeded();
    if (!mounted) return;
    if (!ok && widget.store.useGpsBrowse) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konum yenilenemedi. Adres seçerek de bakabilirsin.')),
      );
    }
  }

  Future<void> _openAddressPicker() async {
    final selected = await showAddressPicker(
      context,
      mode: AddressPickerMode.browse,
      initial: widget.store.browseAddress,
    );
    if (selected != null) {
      setState(() => _expandedNearby = false);
      widget.store.setBrowseAddress(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    final mode = classifyScreen(size, orientation);
    final columns = gridColumns(mode, size.width);
    final store = widget.store;
    final strictEmpty = store
        .mealsWithin(
          AppStore.radiusKm,
          kind: _kind,
          query: _query.text,
          favoritesOnly: _favoritesOnly,
          includeSoldOut: _showSoldOut,
          dietTags: _dietTags,
          priceFilter: _priceFilter,
        )
        .isEmpty;
    final meals = _visible();
    final place = store.useGpsBrowse
        ? (store.browseAddress.city.isNotEmpty && store.browseAddress.district.isNotEmpty
            ? '${store.browseAddress.city}, ${store.browseAddress.district}'
            : 'Yakınım')
        : store.browseAddress.shortLabel;
    final chipLabel = '$place · ${_radius.toStringAsFixed(0)} km';
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('KomşuAş', style: brandTitle(context)),
                          const Text('Kapıdan Sıcak Ev Yemeği', style: TextStyle(color: inkSoft, fontSize: 13)),
                        ],
                      ),
                    ),
                    NotificationBellButton(store: store),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _openAddressPicker,
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.7),
                      foregroundColor: ink,
                      shape: const StadiumBorder(side: BorderSide(color: Color(0x1A022C22))),
                    ),
                    icon: Icon(
                      store.useGpsBrowse ? Icons.my_location : Icons.location_on_outlined,
                      size: 18,
                    ),
                    label: Text('$chipLabel ▾'),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _query,
                  autofocus: widget.autofocusSearch,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Yemek, malzeme veya aşçı ara',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'Favorilerim',
                      onPressed: () => setState(() => _favoritesOnly = !_favoritesOnly),
                      icon: Icon(
                        _favoritesOnly ? Icons.favorite : Icons.favorite_border,
                        color: _favoritesOnly ? Colors.redAccent : null,
                      ),
                    ),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0x1A022C22)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0x1A022C22)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in mealCategories)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(filter.label),
                            selected: _kind == filter.id,
                            onSelected: (_) => setState(() => _kind = filter.id),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final tag in dietFilterOptions)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(tag),
                            selected: _dietTags.contains(tag),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _dietTags.add(tag);
                                } else {
                                  _dietTags.remove(tag);
                                }
                              });
                            },
                          ),
                        ),
                      FilterChip(
                        label: const Text('Tükenenleri Göster'),
                        selected: _showSoldOut,
                        onSelected: (value) => setState(() => _showSoldOut = value),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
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
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    meals.isEmpty
                        ? (_favoritesOnly ? 'Favori ilan yok' : 'Bu çevrede ilan yok')
                        : '${meals.length} ilan · ${_radius.toStringAsFixed(0)} km${_expandedNearby ? ' (komşu)' : ''}',
                    style: const TextStyle(color: inkSoft),
                  ),
                ),
                DropdownButtonHideUnderline(
                  child: DropdownButton<_SortMode>(
                    value: _sort,
                    isDense: true,
                    items: const [
                      DropdownMenuItem(value: _SortMode.nearest, child: Text('En yakın')),
                      DropdownMenuItem(value: _SortMode.cheapest, child: Text('En ucuz')),
                      DropdownMenuItem(value: _SortMode.topRated, child: Text('En yüksek puan')),
                      DropdownMenuItem(value: _SortMode.newest, child: Text('En yeni')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _sort = value);
                    },
                  ),
                ),
              ],
            ),
          ),
          if (strictEmpty && !_expandedNearby && !_favoritesOnly)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _expandedNearby = true),
                icon: const Icon(Icons.near_me_outlined),
                label: const Text('Bu ilçede ilan yok — en yakın komşu ilanları göster (40 km)'),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: brand,
              onRefresh: _refresh,
              child: meals.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(24, 40, 24, 24 + bottomInset),
                      children: [
                        Icon(Icons.ramen_dining_outlined, size: 48, color: brand.withValues(alpha: 0.45)),
                        const SizedBox(height: 12),
                        Text(
                          _favoritesOnly ? 'Henüz favori eklemedin.' : 'Bu çevrede aktif ilan yok.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _favoritesOnly
                              ? 'Beğendiğin yemeklerde kalp ikonuna bas.'
                              : 'Başka ilçe seç veya 40 km komşu aramayı aç.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: inkSoft),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _openAddressPicker,
                          style: FilledButton.styleFrom(backgroundColor: brand),
                          child: const Text('Adres değiştir'),
                        ),
                        if (!_favoritesOnly && !_expandedNearby) ...[
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () => setState(() => _expandedNearby = true),
                            child: const Text('Komşu ilçeleri göster'),
                          ),
                        ],
                      ],
                    )
                  : GridView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomInset),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: 330,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: meals.length,
                      itemBuilder: (context, index) {
                        final meal = meals[index];
                        final distance = kmBetween(store.centerLat, store.centerLng, meal.lat, meal.lng);
                        return MealCard(
                          meal: meal,
                          distanceKm: distance,
                          favorite: store.isFavorite(meal.id),
                          onToggleFavorite: () => store.toggleFavorite(meal.id),
                          onChefTap: () => showChefProfile(context, store, meal.chef),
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
