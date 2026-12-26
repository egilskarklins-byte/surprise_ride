import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:url_launcher/url_launcher.dart';
import '../../services/app_language_service.dart';
import '../../models/geo.dart';
import '../../models/poi.dart';
import '../../services/route_service.dart';
import '../../services/drivable_access_service.dart';
import '../../services/poi_history_service.dart';
import '../../services/geocoding_service.dart';

class RouteMapScreen extends StatefulWidget {
  final List<Poi> route;
  final LatLon start;
  final String apiKey;

  const RouteMapScreen({
    super.key,
    required this.route,
    required this.start,
    required this.apiKey,
  });

  @override
  State<RouteMapScreen> createState() => _RouteMapScreenState();
}

class _RouteMapScreenState extends State<RouteMapScreen> {
  late List<Poi> _route;
  List<LatLon> _navigationWaypoints = [];
  int _routeRequestId = 0;
  final DrivableAccessService _drivableAccessService =
  DrivableAccessService();

  List<ll.LatLng> _routePolyline = [];
  int _driveMinutes = 0;
  double _driveKm = 0;
  bool _loadingRouteStats = false;
  final _routeService = RouteService();
  final _historyService = PoiHistoryService();
  final Set<String> _visitedPoiIds = {};
  final Set<String> _problematicPoiIds = {};
  @override
  void initState() {
    super.initState();
    _route = List<Poi>.from(widget.route);
    _loadRoute();
    _loadVisitedPois();
  }
  Future<void> _loadVisitedPois() async {
    final visitedIds =
    await _historyService.loadVisitedPoiIds(_route);

    if (!mounted) return;

    setState(() {
      _visitedPoiIds.addAll(visitedIds);
    });
  }
  Future<void> _markVisited(Poi poi) async {
    await _historyService.markVisited(poi);

    if (!mounted) return;

    setState(() {
      _visitedPoiIds.add(poi.id);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLanguageService.tr(
            lv: '${poi.name} atzīmēts kā apmeklēts',
            en: '${poi.name} marked as visited',
          ),
        ),
      ),
    );
  }
  Future<void> _loadRoute() async {
    final requestId = ++_routeRequestId;
    setState(() {
      _loadingRouteStats = true;
    });

    final points = <LatLon>[widget.start];

    for (final poi in List<Poi>.from(_route)) {
      if (!poi.needsDrivableAccess) {
        points.add(poi.location);
        continue;
      }

      final lookup = await _drivableAccessService
          .findNearestDrivablePointDetailed(poi.location);

      if (!mounted || requestId != _routeRequestId) return;

      if (lookup.status == DrivableAccessLookupStatus.found &&
          lookup.access != null) {
        points.add(lookup.access!.point);
      } else {
        points.add(poi.location);
      }
    }

    points.add(widget.start);
    _navigationWaypoints = points.sublist(1, points.length - 1);

    final result = await _routeService.fetchDrivingRouteWithStats(points);

    if (!mounted || requestId != _routeRequestId) return;

    setState(() {
      _problematicPoiIds.clear();

      if (result.snappedWaypoints.length == _route.length + 2) {
        const distance = ll.Distance();

        for (int i = 0; i < _route.length; i++) {
          final poi = _route[i];
          final snapped = result.snappedWaypoints[i + 1];

          final meters = distance.as(
            ll.LengthUnit.Meter,
            ll.LatLng(poi.location.lat, poi.location.lon),
            ll.LatLng(snapped.lat, snapped.lon),
          );

          if (meters > 500) {
            _problematicPoiIds.add(poi.id);
          }
        }
      }
      _routePolyline = result.points
          .map((p) => ll.LatLng(p.lat, p.lon))
          .toList();

      _driveMinutes = (result.durationSeconds / 60).round();
      _driveKm = result.distanceMeters / 1000;
      _loadingRouteStats = false;
    });
  }

  Future<void> _openGoogleMaps() async {
    if (_route.isEmpty ||
        _loadingRouteStats ||
        _navigationWaypoints.isEmpty) {
      return;
    }

    final waypoints = _navigationWaypoints
        .map((p) => '${p.lat},${p.lon}')
        .join('|');

    final uri = Uri.https(
      'www.google.com',
      '/maps/dir/',
      {
        'api': '1',
        'origin': '${widget.start.lat},${widget.start.lon}',
        'destination': '${widget.start.lat},${widget.start.lon}',
        'travelmode': 'driving',
        'waypoints': waypoints,
      },
    );

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _removePoi(Poi poi) {
    setState(() {
      _route.removeWhere((p) => p.id == poi.id);
      _routePolyline = [];
    });

    _loadRoute();
  }

  void _moveUp(int index) {
    if (index <= 0) return;

    setState(() {
      final item = _route.removeAt(index);
      _route.insert(index - 1, item);
      _routePolyline = [];
    });

    _loadRoute();
  }

  void _moveDown(int index) {
    if (index >= _route.length - 1) return;

    setState(() {
      final item = _route.removeAt(index);
      _route.insert(index + 1, item);
      _routePolyline = [];
    });

    _loadRoute();
  }

  ll.LatLng get _startLatLng => ll.LatLng(widget.start.lat, widget.start.lon);

  List<ll.LatLng> get _polylinePoints {
    return [
      _startLatLng,
      ..._route.map((p) => ll.LatLng(p.location.lat, p.location.lon)),
      _startLatLng,
    ];
  }
  int get _visitMinutes {
    return _route.fold<int>(
      0,
          (sum, poi) => sum + poi.visitMinutes,
    );
  }

  int get _totalMinutes {
    return _driveMinutes + _visitMinutes;
  }

  String _formatMinutes(int minutes) {
    if (minutes <= 0) return '—';

    final h = minutes ~/ 60;
    final m = minutes % 60;

    if (h == 0) return '$m min';
    if (m == 0) return '$h h';

    return '$h h $m min';
  }

  Widget _buildTimeSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLanguageService.tr(
              lv: 'Aptuvenais maršruta laiks',
              en: 'Estimated route time',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              Text(
                _loadingRouteStats
                    ? AppLanguageService.tr(
                  lv: '🚗 Braukšana: rēķina...',
                  en: '🚗 Driving: calculating...',
                )
                    : AppLanguageService.tr(
                  lv: '🚗 Braukšana: ~${_formatMinutes(_driveMinutes)}',
                  en: '🚗 Driving: ~${_formatMinutes(_driveMinutes)}',
                ),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
              Text(
                AppLanguageService.tr(
                  lv: '📍 Objekti: ~${_formatMinutes(_visitMinutes)}',
                  en: '📍 Places: ~${_formatMinutes(_visitMinutes)}',
                ),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
              Text(
                _loadingRouteStats
                    ? AppLanguageService.tr(
                  lv: '🕒 Kopā: rēķina...',
                  en: '🕒 Total: calculating...',
                )
                    : AppLanguageService.tr(
                  lv: '🕒 Kopā: ~${_formatMinutes(_totalMinutes)}',
                  en: '🕒 Total: ~${_formatMinutes(_totalMinutes)}',
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_driveKm > 0)
                Text(
                  '🛣️ ${_driveKm.toStringAsFixed(0)} km',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
            ],
          ),
          _buildRouteLoadIndicator(),
        ],
      ),
    );
  }
  Widget _buildRouteLoadIndicator() {
    final totalMinutes = _totalMinutes;

    String text;
    Color color;
    IconData icon;

    if (totalMinutes < 180) {
      text = AppLanguageService.tr(
        lv: 'Relax izbrauciens',
        en: 'Relaxed trip',
      );
      color = Colors.green;
      icon = Icons.sentiment_very_satisfied;
    } else if (totalMinutes < 300) {
      text = AppLanguageService.tr(
        lv: 'Vidēji intensīvs maršruts',
        en: 'Moderately intensive route',
      );
      color = Colors.orange;
      icon = Icons.directions_car;
    } else if (totalMinutes < 480) {
      text = AppLanguageService.tr(
        lv: 'Gara diena',
        en: 'Long day',
      );
      color = Colors.deepOrange;
      icon = Icons.warning_amber_rounded;
    } else {
      text = AppLanguageService.tr(
        lv: 'Ļoti gara diena',
        en: 'Very long day',
      );
      color = Colors.red;
      icon = Icons.dangerous;
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: color.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
  IconData _iconForPoi(Poi poi) {
    if (poi.categories.contains(PoiCategory.nature)) return Icons.park;
    if (poi.categories.contains(PoiCategory.museum)) return Icons.museum;
    if (poi.categories.contains(PoiCategory.viewpoint)) return Icons.landscape;
    if (poi.categories.contains(PoiCategory.beach)) return Icons.beach_access;
    if (poi.categories.contains(PoiCategory.mustSee)) return Icons.castle;
    return Icons.place;
  }

  void _showPoiInfo(Poi poi) {
    final isReturnToStart = poi.id == 'return_to_start';

    final startPlaceFuture = isReturnToStart
        ? GeocodingService().reverseGeocode(widget.start)
        : null;
    final infoText = poi.shortDescription?.trim().isNotEmpty == true
        ? poi.shortDescription!.trim()
        : AppLanguageService.tr(
      lv: 'Apraksts nav pieejams.',
      en: 'Description not available.',
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF211B35),
      showDragHandle: true,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(32),
        ),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: const Color(0xFF6C63FF),
                  child: Icon(
                    poi.id == 'return_to_start'
                        ? Icons.home_rounded
                        : _iconForPoi(poi),
                    size: 30,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        poi.id == 'return_to_start'
                            ? AppLanguageService.tr(
                          lv: 'Atpakaļ uz sākumpunktu',
                          en: 'Return to start',
                        )
                            : poi.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_problematicPoiIds.contains(poi.id)) ...[
                        Text(
                          AppLanguageService.tr(
                            lv: '⚠ Iespējams, šis objekts nav sasniedzams ar automašīnu. Google Maps var neizveidot maršrutu. Apsveriet šī objekta izņemšanu no maršruta.',
                            en: '⚠ This place may not be accessible by car. Google Maps may fail to create a route. Consider removing this place from the route.',
                          ),
                          style: const TextStyle(
                            color: Color(0xFFFFAB40),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (isReturnToStart)
                        FutureBuilder<String?>(
                          future: startPlaceFuture,
                          builder: (context, snapshot) {
                            return Text(
                              snapshot.connectionState == ConnectionState.waiting
                                  ? AppLanguageService.tr(
                                lv: 'Nosaka sākuma vietu...',
                                en: 'Finding starting location...',
                              )
                                  : snapshot.data ?? AppLanguageService.tr(
                                lv: 'Maršruta sākuma un beigu punkts.',
                                en: 'Starting and ending point of the route.',
                              ),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 15,
                                height: 1.4,
                              ),
                            );
                          },
                        )
                      else
                      Text(
                        infoText,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 15,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (poi.id != 'return_to_start')
                        Row(
                        children: [
                          const Icon(
                            Icons.schedule,
                            size: 18,
                            color: Color(0xFF10D9D1),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppLanguageService.tr(
                              lv: 'Apmeklējums: ~${poi.visitMinutes} min',
                              en: 'Visit: ~${poi.visitMinutes} min',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      if (poi.isIndoor) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.home,
                              size: 18,
                              color: Color(0xFF10D9D1),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              AppLanguageService.tr(
                                lv: 'Iekštelpu objekts',
                                en: 'Indoor attraction',
                              ),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (poi.id != 'return_to_start')
                        OutlinedButton.icon(
                        onPressed: _visitedPoiIds.contains(poi.id)
                            ? null
                            : () async {
                          await _markVisited(poi);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF57D38C),
                          disabledForegroundColor: const Color(0xFF57D38C),
                          backgroundColor: const Color(0xFF57D38C)
                              .withValues(alpha: 0.12),
                          side: const BorderSide(
                            color: Color(0xFF57D38C),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: Icon(
                          _visitedPoiIds.contains(poi.id)
                              ? Icons.check_circle
                              : Icons.check_circle_outline,
                        ),
                        label: Text(
                          _visitedPoiIds.contains(poi.id)
                              ? AppLanguageService.tr(
                            lv: 'Apmeklēts',
                            en: 'Visited',
                          )
                              : AppLanguageService.tr(
                            lv: 'Atzīmēt kā apmeklētu',
                            en: 'Mark as visited',
                          ),
                        ),
                      ),
                      if (poi.infoUrl != null && poi.infoUrl!.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB5A7FF),
                            backgroundColor: const Color(0xFF6C63FF).withValues(alpha: 0.12),
                            side: const BorderSide(
                              color: Color(0xFF8E7BFF),
                              width: 1.2,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () async {
                            await launchUrl(
                              Uri.parse(poi.infoUrl!),
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          icon: const Icon(Icons.open_in_new),
                          label: Text(
                            AppLanguageService.tr(
                              lv: 'Vairāk informācijas',
                              en: 'More information',
                            ),
                          ),
                        ),
                      ] else if (poi.id != 'return_to_start') ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.info_outline,
                              size: 18,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppLanguageService.tr(
                                  lv: 'Papildu informācija nav pieejama',
                                  en: 'Additional information is not available',
                                ),
                                style: const TextStyle(
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Marker _startMarker() {
    return Marker(
      point: _startLatLng,
      width: 120,
      height: 70,
      child: Column(
        children: [
          const Icon(Icons.home, size: 34),
          Text(
            AppLanguageService.tr(
              lv: 'Starts',
              en: 'Start',
            ),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Marker _poiMarker(Poi poi, int index) {
    final isProblematic = _problematicPoiIds.contains(poi.id);
    return Marker(
      point: ll.LatLng(poi.location.lat, poi.location.lon),
      width: 150,
      height: 86,
      child: GestureDetector(
        onTap: () => _showPoiInfo(poi),
        child: Column(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: isProblematic
                      ? const [
                    Color(0xFFFF6D00),
                    Color(0xFFFFAB40),
                  ]
                      : const [
                    Color(0xFF6C63FF),
                    Color(0xFF8E7BFF),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: Colors.white,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isProblematic
                        ? const Color(0xFFFF6D00)
                        : const Color(0xFF6C63FF))
                        .withValues(alpha: 0.4),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                isProblematic ? '!' : '${index + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: poi.id == 'return_to_start'
                    ? null
                    : const Color(0xFF211B35).withValues(alpha: 0.94),
                gradient: poi.id == 'return_to_start'
                    ? const LinearGradient(
                  colors: [
                    Color(0xFF6C63FF),
                    Color(0xFF8E7BFF),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
                    : null,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF8E7BFF),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.place_outlined,
                    color: Color(0xFFB5A7FF),
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      poi.id == 'return_to_start'
                          ? AppLanguageService.tr(
                        lv: 'Atpakaļ uz sākumpunktu',
                        en: 'Return to start',
                      )
                          : poi.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFFB5A7FF),
                    size: 17,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final markers = [
      _startMarker(),
      for (int i = 0; i < _route.length; i++) _poiMarker(_route[i], i),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF171321),
      appBar: AppBar(
        backgroundColor: const Color(0xFF171321),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Flexible(
              child: Text(
                AppLanguageService.tr(
                  lv: 'Maršruta priekšskats',
                  en: 'Route preview',
                ),
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF6955FF),
                    Color(0xFF9675FF),
                  ],
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                '${_route.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              options: MapOptions(
                initialCenter: _startLatLng,
                initialZoom: 9,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.surprise_ride',
                ),
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePolyline.isNotEmpty
                          ? _routePolyline
                          : _polylinePoints,
                      strokeWidth: 5,
                      color: const Color(0xFF6C63FF),
                    ),
                  ],
                ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),

          DraggableScrollableSheet(
            initialChildSize: 0.42,
            minChildSize: 0.24,
            maxChildSize: 0.88,
            builder: (context, scrollController) {
              return Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF211A30).withValues(alpha: 0.96),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(38),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 24,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.only(bottom: 90),
                  child: Column(
                    children: [
                      const SizedBox(height: 10),

                      Container(
                        width: 56,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.40),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),

                      const SizedBox(height: 8),

                      _buildTimeSummary(),

                      ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _route.length,
                        onReorder: (oldIndex, newIndex) {
                          setState(() {
                            if (newIndex > oldIndex) newIndex--;
                            final item = _route.removeAt(oldIndex);
                            _route.insert(newIndex, item);
                            _routePolyline = [];
                          });

                          _loadRoute();
                        },
                        itemBuilder: (context, index) {
                          final poi = _route[index];

                          return Container(
                            key: ValueKey(poi.id),
                            margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF6C63FF),
                                        Color(0xFF8E7BFF),
                                      ],
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),

                                Expanded(
                                  child: Text(
                                    poi.id == 'return_to_start'
                                        ? AppLanguageService.tr(
                                      lv: 'Atpakaļ uz sākumpunktu',
                                      en: 'Return to start',
                                    )
                                        : poi.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),

                                IconButton(
                                  icon: const Icon(Icons.arrow_upward),
                                  color: Colors.white70,
                                  onPressed: () => _moveUp(index),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_downward),
                                  color: Colors.white70,
                                  onPressed: () => _moveDown(index),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close),
                                  color: Colors.redAccent,
                                  onPressed: () => _removePoi(poi),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        child: SizedBox(
          width: double.infinity,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: _route.isEmpty ? null : _openGoogleMaps,
              child: Ink(
                height: 54,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF6C63FF),
                      Color(0xFF8E7BFF),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6C63FF)
                          .withValues(alpha: 0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.navigation,
                      color: Colors.white,
                    ),
                    SizedBox(width: 10),
                    Text(
                      AppLanguageService.tr(
                        lv: 'Sākt navigāciju Google Maps',
                        en: 'Start navigation in Google Maps',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}