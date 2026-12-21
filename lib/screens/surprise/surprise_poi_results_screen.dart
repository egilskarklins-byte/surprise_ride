import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;
import '../../models/geo.dart';
import '../../models/poi.dart';
import '../../services/app_language_service.dart';
import '../../services/poi_history_service.dart';
import '../../services/route_history_service.dart';
import '../../services/simple_route_builder.dart';
import 'route_map_screen.dart';
import '../../services/ad_interstitial_service.dart';

class SurprisePoiResultsScreen extends StatefulWidget {
  final List<Poi> pois;
  final LatLon start;
  final bool openMapOnStart;

  const SurprisePoiResultsScreen({
    super.key,
    required this.pois,
    required this.start,
    this.openMapOnStart = false,
  });

  @override
  State<SurprisePoiResultsScreen> createState() =>
      _SurprisePoiResultsScreenState();
}

class _SurprisePoiResultsScreenState extends State<SurprisePoiResultsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _mapPulseController;
  late final Animation<double> _mapPulseAnimation;
  final Map<String, double> _selectedDurations = {};
  final PoiHistoryService _historyService = PoiHistoryService();
  final RouteHistoryService _routeHistoryService = RouteHistoryService();

  Map<String, PoiHistoryEntry> _history = {};
  bool _hideVisited = false;
  static const Color _panelColor = Color(0xE61B1028);
  static const Color _accentColor = Color(0xFFE040FB);
  static const Color _purpleColor = Color(0xFF914DFF);
  bool _useOldMap = false;
  final MapController _mapController = MapController();

  late final Future<vt.Style> _mapStyleFuture;

  final DraggableScrollableController _sheetController =
  DraggableScrollableController();

  @override
  void initState() {
    super.initState();
    _mapStyleFuture = vt.StyleReader(
      uri: 'https://tiles.openfreemap.org/styles/liberty',
    ).read();

    _mapPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _mapPulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.14,
    ).animate(
      CurvedAnimation(
        parent: _mapPulseController,
        curve: Curves.easeInOut,
      ),
    );

    _mapPulseController.repeat(reverse: true);

    _initHistory();


  }
  @override
  void dispose() {
    _mapPulseController.dispose();
    _sheetController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _initHistory() async {
    await _historyService.markGenerated(widget.pois);
    final history = await _historyService.loadHistory();

    if (!mounted) return;

    setState(() {
      _history = history;
    });
  }
  LatLngBounds get _mapBounds {
    return LatLngBounds.fromPoints([
      ll.LatLng(widget.start.lat, widget.start.lon),
      ...widget.pois.map(
            (poi) => ll.LatLng(
          poi.location.lat,
          poi.location.lon,
        ),
      ),
    ]);
  }
  List<Marker> _buildPoiMarkers() {
    return [
      Marker(
        point: ll.LatLng(
          widget.start.lat,
          widget.start.lon,
        ),
        width: 52,
        height: 52,
        child: const Icon(
          Icons.my_location,
          color: Colors.redAccent,
          size: 36,
        ),
      ),
      ...filteredPois.asMap().entries.map((entry) {
        final poi = entry.value;
        final number = entry.key + 1;
        final isSelected =
        _selectedDurations.containsKey(poi.id);

        return Marker(
          point: ll.LatLng(
            poi.location.lat,
            poi.location.lon,
          ),
          width: 42,
          height: 42,
          child: GestureDetector(
            onTap: () => _selectDuration(poi),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected
                    ? _accentColor
                    : _purpleColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white,
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Text(
                '$number',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        );
      }),
    ];
  }
  Widget _buildMap() {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: ll.LatLng(
          widget.start.lat,
          widget.start.lon,
        ),
        initialZoom: 11,
        initialCameraFit: widget.pois.isEmpty
            ? null
            : CameraFit.bounds(
          bounds: _mapBounds,
          padding: const EdgeInsets.fromLTRB(
            40, 80, 40, 160,
          ),
        ),
      ),
      children: [
        TileLayer(
          urlTemplate:
          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'lv.surpriseride.app',
        ),
        MarkerLayer(
          markers: _buildPoiMarkers(),
        ),
      ],
    );
  }
  Widget _buildPoiPanel() {
    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: 0.28,
      minChildSize: 0.28,
      maxChildSize: 0.72,
      snap: true,
      snapSizes: const [0.28, 0.72],
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: _panelColor,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(38),
            ),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(
              16, 10, 16, 16,
            ),
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white38,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                AppLanguageService.tr(
                  lv: 'Izvēlies vietas',
                  en: 'Choose places',
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppLanguageService.tr(
                  lv: 'Atrasti: ${filteredPois.length} | Izvēlēti: ${_selectedDurations.length}',
                  en: 'Found: ${filteredPois.length} | Selected: ${_selectedDurations.length}',
                ),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppLanguageService.tr(
                  lv: 'Apskates laiks: ${(totalHours * 60).round()} min',
                  en: 'Visit time: ${(totalHours * 60).round()} min',
                ),
                style: const TextStyle(
                  color: _accentColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  AppLanguageService.tr(
                    lv: 'Slēpt apmeklētos',
                    en: 'Hide visited',
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
                value: _hideVisited,
                activeThumbColor: _accentColor,
                onChanged: (value) {
                  setState(() {
                    _hideVisited = value;
                  });
                },
              ),
              const SizedBox(height: 8),
              ...filteredPois.asMap().entries.map((entry) {
                final poi = entry.value;
                final number = entry.key + 1;
                final isSelected =
                _selectedDurations.containsKey(poi.id);

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? _accentColor
                          : _purpleColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isSelected
                          ? _accentColor
                          : _purpleColor,
                      foregroundColor: Colors.white,
                      child: Text('$number'),
                    ),
                    title: Text(
                      poi.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    trailing: Icon(
                      isSelected
                          ? Icons.check_circle
                          : Icons.add_circle_outline,
                      color: isSelected
                          ? _accentColor
                          : Colors.white70,
                    ),
                    onTap: () => _selectDuration(poi),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
  double get totalHours {
    return _selectedDurations.values.fold(0.0, (a, b) => a + b);
  }

  List<Poi> get filteredPois {
    if (!_hideVisited) return widget.pois;

    return widget.pois.where((poi) {
      return !_isVisited(poi);
    }).toList();
  }

  List<Poi> get selectedPois {
    return widget.pois
        .where((poi) => _selectedDurations.containsKey(poi.id))
        .map((poi) {
      final durationH = _selectedDurations[poi.id] ?? poi.durationH;
      final visitMinutes = (durationH * 60).round();

      return Poi(
        id: poi.id,
        name: poi.name,
        location: poi.location,
        durationH: durationH,
        visitMinutes: visitMinutes,
        shortDescription: poi.shortDescription,
        infoUrl: poi.infoUrl,
        categories: poi.categories,
        needsDrivableAccess: poi.needsDrivableAccess,
        isIndoor: poi.isIndoor,
      );
    }).toList();
  }

  List<Poi> get orderedSelectedRoute {
    return SimpleRouteBuilder.buildRoute(
      start: widget.start,
      pois: selectedPois,
      returnToStart: true,
    );
  }

  Future<void> _selectDuration(Poi poi) async {
    final result = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF21182E),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(32),
        ),
      ),
      builder: (context) {
        return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    poi.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLanguageService.tr(
                      lv: 'Izvēlies apmeklējuma ilgumu',
                      en: 'Choose visit duration',
                    ),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 16),
              _optionButton(
                AppLanguageService.tr(
                  lv: 'Uzmest aci (~15 min)',
                  en: 'Quick look (~15 min)',
                ),
                0.25,
              ),
              _optionButton(
                AppLanguageService.tr(
                  lv: 'Ātri izskriet (~45 min)',
                  en: 'Short visit (~45 min)',
                ),
                0.75,
              ),
              _optionButton(
                AppLanguageService.tr(
                  lv: 'Iepazīt nopietni (~90 min)',
                  en: 'Explore properly (~90 min)',
                ),
                1.5,
              ),
              if (_isLargePoi(poi)) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.orange,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          AppLanguageService.tr(
                            lv: 'Šī objekta pilnvērtīga apskate var aizņemt vairāk nekā 90 min.',
                            en: 'A full visit to this place may take more than 90 minutes.',
                          ),
                          style: const TextStyle(
                            color: Color(0xFFFFCC80),
                            fontSize: 13,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
            ),
        );
      },
    );

    if (result != null) {
      final historyEntry = await _historyService.markSelected(poi);
      final history = await _historyService.loadHistory();

      if (!mounted) return;

      setState(() {
        _selectedDurations[poi.id] = result;
        _history = history;
      });

      await _showPoiHistoryWarningIfNeeded(historyEntry);
    }
  }

  Future<void> _showPoiHistoryWarningIfNeeded(
      PoiHistoryEntry historyEntry,
      ) async {
    final alreadySelectedBefore = historyEntry.selectedCount > 1;
    final alreadyVisitedBefore = historyEntry.visited;

    if (!alreadySelectedBefore && !alreadyVisitedBefore) return;

    final messages = <String>[];

    if (alreadySelectedBefore) {
      messages.add(
        AppLanguageService.tr(
          lv: 'Šis objekts jau ir izvēlēts ${historyEntry.selectedCount} reizes.',
          en: 'This place has already been selected ${historyEntry.selectedCount} times.',
        ),
      );
    }

    if (alreadyVisitedBefore) {
      messages.add(
        AppLanguageService.tr(
          lv: 'Jūs šeit jau esat bijis.',
          en: 'You have already visited this place.',
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF21182D),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
          contentTextStyle: const TextStyle(
            color: Colors.white70,
            fontSize: 16,
            height: 1.4,
          ),
          title: Text(
            AppLanguageService.tr(
              lv: 'Iepriekš izmantots objekts',
              en: 'Previously used place',
            ),
          ),
          content: Text(messages.join('\n\n')),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFC084FC),
              ),
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text(
                AppLanguageService.tr(
                  lv: 'Saprotu',
                  en: 'Got it',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _optionButton(String text, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF8B45F5),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          onPressed: () {
            Navigator.pop(context, value);
          },
          child: Text(text),
        ),
      ),
    );
  }

  Future<void> _generateRoute() async {
    if (selectedPois.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.tr(
              lv: 'Vispirms izvēlies vismaz vienu vietu',
              en: 'Please select at least one olace first',
            ),
          ),
        ),
      );
      return;
    }

    final url = _buildGoogleMapsDirectionsUrl(
      start: widget.start,
      route: orderedSelectedRoute,
    );

    final uri = Uri.parse(url);


   
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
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

  String _buildGoogleMapsDirectionsUrl({
    required LatLon start,
    required List<Poi> route,
  }) {
    final waypoints = <String>[];

    for (final poi in route) {


      final isReturnToStart =
          poi.location.lat == start.lat && poi.location.lon == start.lon;

      if (isReturnToStart) continue;

      waypoints.add('${poi.location.lat},${poi.location.lon}');
    }

    final queryParameters = <String, String>{
      'api': '1',
      'origin': '${start.lat},${start.lon}',
      'destination': '${start.lat},${start.lon}',
      'travelmode': 'driving',
    };

    if (waypoints.isNotEmpty) {
      queryParameters['waypoints'] = waypoints.join('|');
    }

    final url = Uri.https(
      'www.google.com',
      '/maps/dir/',
      queryParameters,
    ).toString();



    return url;
  }

  Future<void> _openRoutePreview() async {
    if (selectedPois.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.tr(
              lv: 'Vispirms izvēlies vismaz vienu vietu',
              en: 'Please select at least one place first',
            ),
          ),
        ),
      );
      return;
    }

    await _routeHistoryService.saveRoute(
      start: widget.start,
      pois: orderedSelectedRoute,
    );

    if (!mounted) return;

    await AdInterstitialService.showIfReady();

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RouteMapScreen(
          route: orderedSelectedRoute,
          start: widget.start,
          apiKey: '',
        ),
      ),
    );
  }

  bool _isVisited(Poi poi) {
    final entry = _history[_poiKey(poi)];
    return entry?.visited ?? false;
  }

  String _poiKey(Poi poi) {
    final name = poi.name.trim().toLowerCase();
    final lat = poi.location.lat.toStringAsFixed(5);
    final lon = poi.location.lon.toStringAsFixed(5);

    return '$name|$lat|$lon';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
        canPop: _selectedDurations.isEmpty,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop || _selectedDurations.isEmpty) return;

          final shouldLeave = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(
                AppLanguageService.tr(
                  lv: 'Atmest izvēlētās vietas?',
                  en: 'Discard selected places?',
                ),
              ),
              content: Text(
                AppLanguageService.tr(
                  lv: 'Atgriežoties sākumā, izvēlētās vietas tiks dzēstas.',
                  en: 'Returning to the start will clear your selected places.',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(
                    AppLanguageService.tr(
                      lv: 'Palikt',
                      en: 'Stay',
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(
                    AppLanguageService.tr(
                      lv: 'Atmest',
                      en: 'Discard',
                    ),
                  ),
                ),
              ],
            ),
          );

          if (shouldLeave == true && context.mounted) {
            Navigator.pop(context);
          }
        },
        child: Scaffold(
          backgroundColor: const Color(0xFF171221),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,

        title: Text(
          AppLanguageService.tr(
            lv: 'Izvēlies vietas',
            en: 'Choose places',
          ),
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: Colors.white,
          ),
        ),


      ),
          body: Stack(
            children: [
              Positioned.fill(
                child: _buildMap(),
              ),
              _buildPoiPanel(),
            ],
          ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 10, 14, 18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _panelColor,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: selectedPois.isEmpty
                      ? null
                      : const LinearGradient(
                    colors: [
                      Color(0xFF6C63FF),
                      Color(0xFF8E7BFF),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  color: selectedPois.isEmpty ? Colors.grey.shade300 : null,
                  boxShadow: selectedPois.isEmpty
                      ? []
                      : [
                    BoxShadow(
                      color: const Color(0xFF6C63FF)
                          .withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: selectedPois.isEmpty ? null : _openRoutePreview,
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.route,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              selectedPois.isEmpty
                                  ? AppLanguageService.tr(
                                lv: 'Izvēlies vietas',
                                en: 'Choose places',
                              )
                                  : AppLanguageService.tr(
                                lv: 'Parādīt maršrutu',
                                en: 'Show route',
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (selectedPois.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${selectedPois.length}',
                                style: const TextStyle(
                                  color: Color(0xFF6C63FF),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: selectedPois.isEmpty ? null : _generateRoute,
                  icon: const Icon(Icons.map_outlined),
                  label: Text(
                    AppLanguageService.tr(
                      lv: 'Atvērt Google Maps',
                      en: 'Open Google Maps',
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white38,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.20),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
        ),
    );
  }
}

String formatCategory(Poi poi) {
  if (poi.categories.contains(PoiCategory.castle)) {
    return AppLanguageService.tr(
      lv: '🏰 Pils / Muiža',
      en: '🏰 Castle / Manor',
    );
  }

  if (poi.categories.contains(PoiCategory.museum)) {
    return AppLanguageService.tr(
      lv: '🏛 Muzejs',
      en: '🏛 Museum',
    );
  }

  if (poi.categories.contains(PoiCategory.nature)) {
    return AppLanguageService.tr(
      lv: '🌲 Daba',
      en: '🌲 Nature',
    );
  }

  if (poi.categories.contains(PoiCategory.church)) {
    return AppLanguageService.tr(
      lv: '⛪ Baznīca',
      en: '⛪ Church',
    );
  }

  if (poi.categories.contains(PoiCategory.monument)) {
    return AppLanguageService.tr(
      lv: '🗿 Piemineklis',
      en: '🗿 Monument',
    );
  }

  if (poi.categories.contains(PoiCategory.viewpoint)) {
    return AppLanguageService.tr(
      lv: '🌄 Skatu vieta',
      en: '🌄 Viewpoint',
    );
  }

  return AppLanguageService.tr(
    lv: '📍 Apskates objekts',
    en: '📍 Point of interest',
  );
}

bool _isLargePoi(Poi poi) {
  final name = poi.name.toLowerCase();

  if (poi.categories.contains(PoiCategory.museum)) return true;
  if (poi.categories.contains(PoiCategory.castle)) return true;

  if (name.contains('museum')) return true;
  if (name.contains('muzej')) return true;
  if (name.contains('castle')) return true;
  if (name.contains('pils')) return true;
  if (name.contains('muiža')) return true;
  if (name.contains('manor')) return true;
  if (name.contains('palace')) return true;
  if (name.contains('zoo')) return true;
  if (name.contains('national park')) return true;
  if (name.contains('trail')) return true;

  return false;
}

String formatDurationHours(double hours) {
  final totalMinutes = (hours * 60).round();

  if (totalMinutes < 60) {
    return '$totalMinutes min';
  }

  final h = totalMinutes ~/ 60;
  final m = totalMinutes % 60;

  if (m == 0) {
    return '$h h';
  }

  return '$h h $m min';
}

