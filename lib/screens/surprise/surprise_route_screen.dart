import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/geo.dart';
import '../../models/poi.dart';
import '../../services/app_language_service.dart';
import '../../services/ad_consent_service.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../widgets/admob_banner.dart';
import '../../services/poi_history_service.dart';
import 'route_map_screen.dart';
import '../../services/drivable_access_service.dart';

class SurpriseRouteScreen extends StatefulWidget {
  final List<Poi> route;
  final LatLon start;
  final String apiKey;

  const SurpriseRouteScreen({
    super.key,
    required this.route,
    required this.start,
    required this.apiKey,
  });

  @override
  State<SurpriseRouteScreen> createState() => _SurpriseRouteScreenState();
}

class _SurpriseRouteScreenState extends State<SurpriseRouteScreen> {
  final PoiHistoryService _historyService = PoiHistoryService();
  final Set<String> _visitedPoiIds = {};
  bool _canRequestAds = false;
  final DrivableAccessService _drivableAccessService =
  DrivableAccessService();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestConsentAfterRouteIsShown();
    });
  }

  Future<void> _requestConsentAfterRouteIsShown() async {
    final canRequestAds = await AdConsentService.gatherConsent();
    if (!mounted || !canRequestAds) return;

    await MobileAds.instance.initialize();
    if (!mounted) return;

    setState(() {
      _canRequestAds = true;
    });
  }

  List<Poi> get _visibleRoute {
    return widget.route.where((poi) {
      final isStartPoint =
          poi.location.lat == widget.start.lat &&
              poi.location.lon == widget.start.lon;
      return !isStartPoint;
    }).toList();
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

  Future<void> _openInGoogleMaps(BuildContext context) async {
    final visibleRoute = _visibleRoute;

    if (visibleRoute.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.tr(
              lv: 'Nav izvēlētu POI maršrutam',
              en: 'No POIs selected for the route',
            ),
          ),
        ),
      );
      return;
    }
    final navigationPoints = <LatLon>[];

    for (final poi in visibleRoute) {
      if (!poi.needsDrivableAccess) {
        navigationPoints.add(poi.location);
        continue;
      }

      final lookup = await _drivableAccessService
          .findNearestDrivablePointDetailed(poi.location);

      if (!mounted || !context.mounted) return;

      if (lookup.status == DrivableAccessLookupStatus.found &&
          lookup.access != null) {
        navigationPoints.add(lookup.access!.point);
      } else {
        navigationPoints.add(poi.location);
      }
    }
    final queryParameters = <String, String>{
      'api': '1',
      'origin': '${widget.start.lat},${widget.start.lon}',
      'destination': '${widget.start.lat},${widget.start.lon}',
      'travelmode': 'driving',
      'waypoints': navigationPoints
          .map((p) => '${p.lat},${p.lon}')
          .join('|'),
    };

    final uri = Uri.https(
      'www.google.com',
      '/maps/dir/',
      queryParameters,
    );
    debugPrint('SURPRISE GOOGLE MAPS URL: $uri');
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.tr(
              lv: 'Neizdevās atvērt Google Maps',
              en: 'Could not open Google Maps',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleRoute = _visibleRoute;

    return Scaffold(
      backgroundColor: const Color(0xFF0B2028),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B2028),
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          AppLanguageService.tr(
            lv: 'Ģenerētais maršruts',
            en: 'Generated route',
          ),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
        itemCount: visibleRoute.length,
        itemBuilder: (context, index) {
          final poi = visibleRoute[index];
          final isVisited = _visitedPoiIds.contains(poi.id);

          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: isVisited
                  ? const Color(0xFF12382F)
                  : const Color(0xFF142F3B),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isVisited
                    ? const Color(0xFF57D38C).withValues(alpha: 0.35)
                    : const Color(0xFF10D9D1).withValues(alpha: 0.15),
              ),
              boxShadow: [
                BoxShadow(
                  color: isVisited
                      ? Colors.green.withValues(alpha: 0.10)
                      : Colors.black.withValues(alpha: 0.045),
                  blurRadius: 16,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: isVisited
                          ? [
                        const Color(0xFF57D38C),
                        const Color(0xFF2FBF71),
                      ]
                          : [
                        const Color(0xFF7B6DFF),
                        const Color(0xFF9A8CFF),
                      ],
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        poi.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        isVisited
                            ? '${_formatCategory(poi)} • ${AppLanguageService.tr(lv: 'Apmeklēts', en: 'Visited')}'
                            : _formatCategory(poi),
                        style: TextStyle(
                          fontSize: 14,
                          color: isVisited
                              ? const Color(0xFF57D38C)
                              : const Color(0xFF9BB5C1),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: isVisited ? null : () => _markVisited(poi),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: isVisited
                            ? const Color(0xFF57D38C).withValues(alpha: 0.18)
                            : const Color(0xFF10D9D1).withValues(alpha: 0.15),
                      ),
                      child: Text(
                        isVisited
                            ? '✓'
                            : AppLanguageService.tr(
                          lv: 'Atzīmēt',
                          en: 'Mark',
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          color: isVisited
                              ? const Color(0xFF57D38C)
                              : const Color(0xFF10D9D1),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_canRequestAds) ...[
              const Center(
                child: AdMobBanner(),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10D9D1),
                  foregroundColor: const Color(0xFF0B2028),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: visibleRoute.isEmpty
                    ? null
                    : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RouteMapScreen(
                        route: visibleRoute,
                        start: widget.start,
                        apiKey: widget.apiKey,
                      ),
                    ),
                  );
                },
                child: Text(
                  AppLanguageService.tr(
                    lv: 'Skatīt kartē',
                    en: 'View on map',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF10D9D1),
                  backgroundColor: const Color(0xFF142F3B),
                  side: const BorderSide(
                    color: Color(0xFF10D9D1),
                    width: 1.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: visibleRoute.isEmpty
                    ? null
                    : () => _openInGoogleMaps(context),
                child: Text(
                  AppLanguageService.tr(
                    lv: 'Atvērt Google Maps',
                    en: 'Open Google Maps',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatCategory(Poi poi) {
  String label;

  if (poi.categories.contains(PoiCategory.castle)) {
    label = AppLanguageService.tr(
      lv: '🏰 Pils / Muiža',
      en: '🏰 Castle / Manor',
    );
  } else if (poi.categories.contains(PoiCategory.museum)) {
    label = AppLanguageService.tr(
      lv: '🏛 Muzejs',
      en: '🏛 Museum',
    );
  } else if (poi.categories.contains(PoiCategory.nature)) {
    label = AppLanguageService.tr(
      lv: '🌲 Daba',
      en: '🌲 Nature',
    );
  } else if (poi.categories.contains(PoiCategory.church)) {
    label = AppLanguageService.tr(
      lv: '⛪ Baznīca',
      en: '⛪ Church',
    );
  } else if (poi.categories.contains(PoiCategory.monument)) {
    label = AppLanguageService.tr(
      lv: '🗿 Piemineklis',
      en: '🗿 Monument',
    );
  } else if (poi.categories.contains(PoiCategory.viewpoint)) {
    label = AppLanguageService.tr(
      lv: '🌄 Skatu vieta',
      en: '🌄 Viewpoint',
    );
  } else {
    label = AppLanguageService.tr(
      lv: '📍 Apskates objekts',
      en: '📍 Point of interest',
    );
  }

  return label;
}
