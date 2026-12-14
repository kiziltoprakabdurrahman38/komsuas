import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../geo.dart';
import '../models.dart';
import '../theme.dart';
import 'directions.dart';

class LivePickupTrack extends StatefulWidget {
  const LivePickupTrack({
    super.key,
    required this.meal,
    this.height = 220,
  });

  final Meal meal;
  final double height;

  @override
  State<LivePickupTrack> createState() => _LivePickupTrackState();
}

class _LivePickupTrackState extends State<LivePickupTrack> {
  final MapController _controller = MapController();
  StreamSubscription<Position>? _sub;
  LatLng? _me;
  String? _error;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      setState(() => _error = 'Konum servisi kapalı.');
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      setState(() => _error = 'Canlı takip için konum izni gerekli.');
      return;
    }
    setState(() {
      _listening = true;
      _error = null;
    });
    try {
      final first = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      _apply(LatLng(first.latitude, first.longitude));
    } catch (_) {
      if (mounted) setState(() => _error = 'Konum alınamadı.');
    }
    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 8,
      ),
    ).listen(
      (pos) {
        if (!mounted) return;
        _apply(LatLng(pos.latitude, pos.longitude));
      },
      onError: (_) {
        if (mounted) setState(() => _error = 'Canlı konum güncellenemedi.');
      },
    );
  }

  void _apply(LatLng point) {
    setState(() => _me = point);
    final door = LatLng(widget.meal.lat, widget.meal.lng);
    final mid = LatLng((point.latitude + door.latitude) / 2, (point.longitude + door.longitude) / 2);
    try {
      _controller.move(mid, _zoomForDistance(point, door));
    } catch (_) {}
  }

  double _zoomForDistance(LatLng a, LatLng b) {
    final km = kmBetween(a.latitude, a.longitude, b.latitude, b.longitude);
    if (km < 0.4) return 16;
    if (km < 1.2) return 15;
    if (km < 3) return 14;
    if (km < 8) return 13;
    return 12;
  }

  String _etaLabel(double km) {
    // Gel-al yürüyüş varsayımı ~4.5 km/saat
    final minutes = ((km / 4.5) * 60).clamp(1, 180).round();
    if (minutes < 60) return '~$minutes dk yürüme';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '~$h sa yürüme' : '~$h sa $m dk yürüme';
  }

  @override
  Widget build(BuildContext context) {
    final door = LatLng(widget.meal.lat, widget.meal.lng);
    final me = _me;
    final km = me == null ? null : kmBetween(me.latitude, me.longitude, door.latitude, door.longitude);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Canlı gel-al takibi', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          km == null
              ? (_error ?? (_listening ? 'Konum alınıyor…' : 'Kapora sonrası canlı mesafe açılır.'))
              : 'Mesafe ${km.toStringAsFixed(2)} km · ${_etaLabel(km)}',
          style: const TextStyle(color: inkSoft, fontSize: 13),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          width: double.infinity,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: FlutterMap(
              mapController: _controller,
              options: MapOptions(initialCenter: door, initialZoom: 14, minZoom: 3, maxZoom: 19),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.komsuas.komsuas',
                ),
                if (me != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [me, door],
                        color: brand,
                        strokeWidth: 3.5,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: door,
                      width: 40,
                      height: 40,
                      child: const Icon(Icons.home_rounded, color: Color(0xFF059669), size: 34),
                    ),
                    if (me != null)
                      Marker(
                        point: me,
                        width: 28,
                        height: 28,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(Icons.person, color: Colors.white, size: 14),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => openDirections(context, widget.meal),
            icon: const Icon(Icons.navigation_outlined),
            label: const Text("Google Haritalar'da canlı rota"),
          ),
        ),
      ],
    );
  }
}
