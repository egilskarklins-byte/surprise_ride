import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import '../../services/geocoding_service.dart';
import '../../services/route_service.dart';
import '../../services/app_language_service.dart';
import 'along_route_map_screen.dart';
import 'package:geolocator/geolocator.dart';
import '../../models/geo.dart';
import '../../models/poi.dart';

import '../../services/surprise_weather_service.dart';
import 'along_route_help_screen.dart';
import '../../services/along_route_session.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../services/ad_consent_service.dart';
import '../../widgets/admob_banner.dart';

class AlongRouteInputScreen extends StatefulWidget {
  const AlongRouteInputScreen({super.key});

  @override
  State<AlongRouteInputScreen> createState() => _AlongRouteInputScreenState();
}

class _AlongRouteInputScreenState extends State<AlongRouteInputScreen> {
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _isListening = false;
  String? _listeningField;
  static const double _routeRadiusKm = 5.0;
  final _geocoding = GeocodingService();

  final _routeService = RouteService();
  List<LatLon> _previewRoutePoints = [];
  bool _loadingPreviewRoute = false;
  final TextEditingController _startController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  List<PlaceSuggestion> _startSuggestions = [];
  List<PlaceSuggestion> _destinationSuggestions = [];

  PlaceSuggestion? _selectedStart;
  PlaceSuggestion? _selectedDestination;

  bool _searchingStartSuggestions = false;
  bool _searchingDestinationSuggestions = false;
  final MapController _mapController = MapController();

  ll.LatLng _mapCenter = const ll.LatLng(
    56.9496,
    24.1052,
  );
  Future<void> _startVoiceInput(bool isStart) async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) {
        setState(() {
          _isListening = false;
          _listeningField = null;
        });
      }
      return;
    }

    final available = await _speech.initialize(
      onStatus: (status) {
        if (!mounted) return;

        if (status == 'done' || status == 'notListening') {
          setState(() {
            _isListening = false;
            _listeningField = null;
          });
        }
      },
      onError: (error) {
        if (!mounted) return;

        setState(() {
          _isListening = false;
          _listeningField = null;
        });
      },
    );

    if (!mounted) return;

    if (!available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.tr(
              lv: 'Balss ievade nav pieejama',
              en: 'Voice input is not available',
            ),
          ),
        ),
      );
      return;
    }

    setState(() {
      _isListening = true;
      _listeningField = isStart ? 'A' : 'B';
    });

    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;

        final text = result.recognizedWords;

        if (isStart) {
          _startController.text = text;
          _searchStartSuggestions(text);
        } else {
          _destinationController.text = text;
          _searchDestinationSuggestions(text);
        }

        if (result.finalResult) {
          setState(() {
            _isListening = false;
            _listeningField = null;
          });
        }
      },
    );
  }
  void _fitMapToPoints() {
    if (_selectedStart == null || _selectedDestination == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final bounds = LatLngBounds.fromPoints([
        ll.LatLng(
          _selectedStart!.location.lat,
          _selectedStart!.location.lon,
        ),
        ll.LatLng(
          _selectedDestination!.location.lat,
          _selectedDestination!.location.lon,
        ),
      ]);

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(45),
        ),
      );
    });
  }
  Future<void> _loadPreviewRoute() async {
    if (_selectedStart == null || _selectedDestination == null) return;

    setState(() {
      _loadingPreviewRoute = true;
    });

    try {
      final route = await _routeService.fetchDrivingRoute([
        _selectedStart!.location,
        _selectedDestination!.location,
      ]);

      if (!mounted) return;

      setState(() {
        _previewRoutePoints = route;
        _loadingPreviewRoute = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _previewRoutePoints = [];
        _loadingPreviewRoute = false;
      });
    }
  }
  bool _pickingPointOnMap = false;
  bool _pickingDestinationOnMap = false;
  bool _mapMoving = false;

  Future<void> _searchStartSuggestions(String value) async {
    final query = value.trim();

    _selectedStart = null;

    if (query.length < 2) {
      if (!mounted) return;

      setState(() {
        _startSuggestions = [];
        _searchingStartSuggestions = false;
      });

      return;
    }

    setState(() {
      _searchingStartSuggestions = true;
    });

    try {
      final results = await _geocoding.search(query);

      if (!mounted) return;

      // Ja lietotājs pa šo laiku jau turpinājis rakstīt,
      // vecā pieprasījuma rezultātus nerādām.
      if (_startController.text.trim() != query) {
        return;
      }

      setState(() {
        _startSuggestions = results.take(6).toList();
        _searchingStartSuggestions = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _startSuggestions = [];
        _searchingStartSuggestions = false;
      });
    }
  }

  Future<void> _searchDestinationSuggestions(String value) async {
    final query = value.trim();

    _selectedDestination = null;

    if (query.length < 2) {
      if (!mounted) return;

      setState(() {
        _destinationSuggestions = [];
        _searchingDestinationSuggestions = false;
      });

      return;
    }

    setState(() {
      _searchingDestinationSuggestions = true;
    });

    try {
      final results = await _geocoding.search(query);

      if (!mounted) return;

      if (_destinationController.text.trim() != query) {
        return;
      }

      setState(() {
        _destinationSuggestions = results.take(6).toList();
        _searchingDestinationSuggestions = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _destinationSuggestions = [];
        _searchingDestinationSuggestions = false;
      });
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      var permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLanguageService.tr(
                lv: 'Atrašanās vietas atļauja netika piešķirta.',
                en: 'Location permission was not granted.',
              ),
            ),
          ),
        );

        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLanguageService.tr(
                lv: 'Atrašanās vietas atļauja ir bloķēta. Atļauj to telefona iestatījumos.',
                en: 'Location permission is blocked. Enable it in your phone settings.',
              ),
            ),
          ),
        );

        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final suggestion = PlaceSuggestion(
        name: AppLanguageService.tr(
          lv: 'Mana atrašanās vieta',
          en: 'My location',
        ),
        location: LatLon(
          position.latitude,
          position.longitude,
        ),
      );

      if (!mounted) return;

      setState(() {
        _selectedStart = suggestion;
        _startController.text = suggestion.name;
        _startSuggestions = [];
        _searchingStartSuggestions = false;
      });
      _fitMapToPoints();
      _loadPreviewRoute();
      await _showWeatherPopup(
        location: suggestion.location,
        label: suggestion.name,
      );
    } catch (error) {
      debugPrint('Along Route current location error: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.tr(
              lv: 'Neizdevās noteikt atrašanās vietu.',
              en: 'Could not determine your location.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _pickStartOnMap() async {
    final initial = _selectedStart?.location ??
        const LatLon(56.9496, 24.1052);

    final target = ll.LatLng(
      initial.lat,
      initial.lon,
    );

    setState(() {
      _pickingPointOnMap = true;
      _pickingDestinationOnMap = false;
      _mapCenter = target;

      _startSuggestions = [];
      _destinationSuggestions = [];
    });

    _mapController.move(
      target,
      12,
    );
  }

  Future<void> _pickDestinationOnMap() async {
    final initial = _selectedDestination?.location ??
        _selectedStart?.location ??
        const LatLon(56.9496, 24.1052);

    final target = ll.LatLng(
      initial.lat,
      initial.lon,
    );

    setState(() {
      _pickingPointOnMap = true;
      _pickingDestinationOnMap = true;
      _mapCenter = target;

      _startSuggestions = [];
      _destinationSuggestions = [];
    });

    _mapController.move(
      target,
      12,
    );
  }
  Future<void> _confirmMapPointSelection() async {
    final wasDestination = _pickingDestinationOnMap;

    final selectedPoint = LatLon(
      _mapCenter.latitude,
      _mapCenter.longitude,
    );

    final placeName = await _geocoding.reverseGeocode(selectedPoint);

    if (!mounted) return;

    final suggestion = PlaceSuggestion(
      name: placeName ?? AppLanguageService.tr(
        lv: 'Kartes punkts',
        en: 'Map point',
      ),
      location: selectedPoint,
    );

    setState(() {
      final displayName = placeName ??
          '${suggestion.name} '
              '(${selectedPoint.lat.toStringAsFixed(4)}, '
              '${selectedPoint.lon.toStringAsFixed(4)})';

      if (wasDestination) {
        _selectedDestination = suggestion;
        _destinationController.text = displayName;
        _destinationSuggestions = [];
      } else {
        _selectedStart = suggestion;
        _startController.text = displayName;
        _startSuggestions = [];
      }

      _pickingPointOnMap = false;
      _pickingDestinationOnMap = false;
      _mapMoving = false;
    });
    _fitMapToPoints();
    _loadPreviewRoute();

    if (!wasDestination) {
      _showWeatherPopup(
        location: selectedPoint,
        label: _startController.text,
      );
    }
  }
  Future<void> _showWeatherPopup({
    required LatLon location,
    required String label,
  }) async {
    try {
      final weather =
      await const SurpriseWeatherService().getTodayWeather(
        lat: location.lat,
        lon: location.lon,
        languageCode:
        Localizations.localeOf(context).languageCode,
      );

      if (!mounted) return;

      final weatherIcon = weather.isStormy
          ? '🌪️'
          : weather.isRainy
          ? '🌧️'
          : weather.isCold
          ? '🥶'
          : '🌤️';

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 22,
              vertical: 18,
            ),
            contentPadding:
            const EdgeInsets.fromLTRB(20, 10, 20, 6),
            actionsPadding:
            const EdgeInsets.fromLTRB(12, 0, 12, 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Text(
              AppLanguageService.tr(
                lv: 'Laikapstākļi šodien',
                en: 'Today\'s weather',
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    weatherIcon,
                    style: const TextStyle(
                      fontSize: 40,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    weather.description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      Text(
                        '🌡️ ${weather.tempC.toStringAsFixed(0)} °C',
                        style: const TextStyle(
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '🌧️ ${weather.rainMm.toStringAsFixed(1)} mm',
                        style: const TextStyle(
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '💨 ${weather.windMs.toStringAsFixed(1)} m/s',
                        style: const TextStyle(
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withValues(alpha: 0.45),
                      borderRadius:
                      BorderRadius.circular(14),
                    ),
                    child: Text(
                      AppLanguageService.tr(
                        lv: 'Izvēlies galamērķi, un mēs atradīsim interesantas vietas pa ceļam.',
                        en: 'Choose your destination and we will find interesting places along the way.',
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: Text(
                  AppLanguageService.tr(
                    lv: 'Turpināt',
                    en: 'Continue',
                  ),
                ),
              ),
            ],
          );
        },
      );
    } catch (error) {
      debugPrint(
        'Along Route weather popup error: $error',
      );
    }
  }
  Future<void> _findPlacesAlongRoute() async {
    final startText = _startController.text.trim();
    final destinationText = _destinationController.text.trim();

    if (startText.isEmpty || destinationText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.tr(
              lv: 'Lūdzu, ievadi gan sākumpunktu, gan galamērķi.',
              en: 'Please enter both starting point and destination.',
            ),
          ),
        ),
      );
      return;
    }

    try {
      PlaceSuggestion? start = _selectedStart;
      PlaceSuggestion? destination = _selectedDestination;

      if (start == null) {
        final startResults = await _geocoding.search(startText);

        if (startResults.isNotEmpty) {
          start = startResults.first;
        }
      }

      if (destination == null) {
        final destinationResults = await _geocoding.search(destinationText);

        if (destinationResults.isNotEmpty) {
          destination = destinationResults.first;
        }
      }

      if (!mounted) return;

      if (start == null || destination == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLanguageService.tr(
                lv: 'Neizdevās atrast kādu no ievadītajām vietām.',
                en: 'Could not find one of the entered places.',
              ),
            ),
          ),
        );
        return;
      }
      final resolvedStart = start;
      final resolvedDestination = destination;

      final routeResult = await _routeService.fetchDrivingRouteWithStats([
        resolvedStart.location,
        resolvedDestination.location,
      ]);

      if (!mounted) return;

      if (routeResult.points.length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLanguageService.tr(
                lv: 'Neizdevās izveidot braukšanas maršrutu.',
                en: 'Could not build a driving route.',
              ),
            ),
          ),
        );
        return;
      }

      final distanceKm = routeResult.distanceMeters / 1000;
      final durationMinutes = routeResult.durationSeconds / 60;
      final session = AlongRouteSession.instance;

      List<Poi>? savedPois;

      if (session.hasCompletedRoute &&
          session.routePoints != null &&
          session.routePoints!.isNotEmpty) {
        final savedStart = session.routePoints!.first;
        final savedEnd = session.routePoints!.last;

        const tolerance = 0.001;

        final sameStart =
            (savedStart.lat - resolvedStart.location.lat).abs() < tolerance &&
                (savedStart.lon - resolvedStart.location.lon).abs() < tolerance;

        final sameDestination =
            (savedEnd.lat - resolvedDestination.location.lat).abs() < tolerance &&
                (savedEnd.lon - resolvedDestination.location.lon).abs() < tolerance;

        final sameCorridor =
            session.corridorKm == _routeRadiusKm;

        if (sameStart && sameDestination && sameCorridor) {
          savedPois = List<Poi>.from(session.pois);

          debugPrint(
            '♻️ ALONG ROUTE EXISTING SESSION FOUND: ${savedPois.length} POI',
          );
        }
      }


      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              AlongRouteMapScreen(
                routePoints: routeResult.points,
                startName: resolvedStart.name,
                destinationName: resolvedDestination.name,
                distanceKm: distanceKm,
                durationMinutes: durationMinutes,
                corridorKm: _routeRadiusKm,
                initialPois: savedPois,
              ),
        ),
      );
      debugPrint('================ ROUTE =================');
      debugPrint('Points: ${routeResult.points.length}');
      debugPrint('Distance: ${distanceKm.toStringAsFixed(1)} km');
      debugPrint('Duration: ${durationMinutes.toStringAsFixed(0)} min');
      debugPrint('========== ALONG ROUTE ==========');
      debugPrint(
        'Start: ${resolvedStart.name} '
            '(${resolvedStart.location.lat}, ${resolvedStart.location.lon})',
      );

      debugPrint(
        'Destination: ${resolvedDestination.name} '
            '(${resolvedDestination.location.lat}, ${resolvedDestination
            .location.lon})',
      );
      debugPrint('Corridor: ${_routeRadiusKm.toInt()} km');

    } catch (error) {
      debugPrint('Along Route geocoding error: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguageService.tr(
              lv: 'Neizdevās atrast maršruta punktus. Mēģini vēlreiz.',
              en: 'Could not find the route locations. Please try again.',
            ),
          ),
        ),
      );
    }
  }
  void _swapStartDestination() {
    setState(() {
      final oldStart = _selectedStart;
      final oldDestination = _selectedDestination;

      final oldStartText = _startController.text;
      final oldDestinationText = _destinationController.text;

      _selectedStart = oldDestination;
      _selectedDestination = oldStart;

      _startController.text = oldDestinationText;
      _destinationController.text = oldStartText;

      _startSuggestions = [];
      _destinationSuggestions = [];
    });
  }
  @override
  void dispose() {
    _startController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const turquoise = Color(0xFF10D9D1);
    const turquoiseDark = Color(0xFF087F83);
    const darkBg = Color(0xFF071C25);

    return Scaffold(
      backgroundColor: darkBg,
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('lib/assets/home/along_route_bg.png'),
              fit: BoxFit.cover,
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        AppLanguageService.tr(
                          lv: 'Pa ceļam',
                          en: 'Along Route',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AlongRouteHelpScreen(),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.help_outline_rounded,
                        color: turquoise,
                        size: 27,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: turquoise.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildLocationCard(
                              title: AppLanguageService.tr(
                                lv: 'A  Sākumpunkts',
                                en: 'A  Starting point',
                              ),
                              hint: AppLanguageService.tr(
                                lv: 'Ievadi sākumpunktu',
                                en: 'Enter starting point',
                              ),
                              icon: Icons.trip_origin_rounded,
                              controller: _startController,
                              onChanged: _searchStartSuggestions,
                              suggestions: _startSuggestions,
                              isSearching: _searchingStartSuggestions,
                              onSuggestionTap: (suggestion) async {
                                setState(() {
                                  _selectedStart = suggestion;
                                  _startController.text = suggestion.name;
                                  _startSuggestions = [];
                                });
                                _fitMapToPoints();
                                _loadPreviewRoute();
                                await _showWeatherPopup(
                                  location: suggestion.location,
                                  label: suggestion.name,
                                );
                              },
                              onMapTap: _pickStartOnMap,
                              onMicTap: () => _startVoiceInput(true),
                            ),

                            const SizedBox(height: 6),

                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 5.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10D9D1),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFF10D9D1).withValues(alpha: 0.85),
                                    width: 1.4,
                                  ),
                                ),
                                child: InkWell(
                                  onTap: _useCurrentLocation,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.my_location_rounded,
                                        size: 19,
                                        color: const Color(0xFF071C25),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        AppLanguageService.tr(
                                          lv: 'Mana atrašanās vieta',
                                          en: 'My location',
                                        ),
                                        style: const TextStyle(
                                          color: const Color(0xFF071C25),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      color: Colors.white.withValues(alpha: 0.12),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    child: InkWell(
                                      onTap: _swapStartDestination,
                                      borderRadius: BorderRadius.circular(18),
                                      child: Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: turquoise,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: turquoise.withValues(alpha: 0.45),
                                            blurRadius: 12,
                                            spreadRadius: 2,
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.swap_vert_rounded,
                                        color: Color(0xFF071C25),
                                        size: 23,
                                      ),
                                    ),
                                  ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: Colors.white.withValues(alpha: 0.12),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 3),

                            _buildLocationCard(
                              title: AppLanguageService.tr(
                                lv: 'B  Galamērķis',
                                en: 'B  Destination',
                              ),
                              hint: AppLanguageService.tr(
                                lv: 'Ievadi galamērķi',
                                en: 'Enter your destination',
                              ),
                              icon: Icons.location_on_rounded,
                              controller: _destinationController,
                              onChanged: _searchDestinationSuggestions,
                              suggestions: _destinationSuggestions,
                              isSearching: _searchingDestinationSuggestions,
                              onSuggestionTap: (suggestion) {
                                setState(() {
                                  _selectedDestination = suggestion;
                                  _destinationController.text = suggestion.name;
                                  _destinationSuggestions = [];
                                });
                                _fitMapToPoints();
                                _loadPreviewRoute();
                              },
                              onMapTap: _pickDestinationOnMap,
                              onMicTap: () => _startVoiceInput(false),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 4),

                      Container(
                        height: 190,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: turquoise.withValues(alpha: 0.55),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: turquoise.withValues(alpha: 0.10),
                              blurRadius: 20,
                            ),
                          ],
                        ),
                        child: FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: _mapCenter,
                            initialZoom: 7.2,
                            onPositionChanged: (camera, hasGesture) {
                              if (_pickingPointOnMap) {
                                _mapCenter = camera.center;
                              }
                            },
                            interactionOptions: InteractionOptions(
                              flags: _pickingPointOnMap
                                  ? InteractiveFlag.drag | InteractiveFlag.pinchZoom
                                  : InteractiveFlag.none,
                            ),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'lv.surpriseride.app',
                            ),
                            if (_previewRoutePoints.isNotEmpty)
                              PolylineLayer(
                                polylines: [
                                  Polyline(
                                    points: _previewRoutePoints
                                        .map((p) => ll.LatLng(p.lat, p.lon))
                                        .toList(),
                                    strokeWidth: 5,
                                    gradientColors: const [
                                      Color(0xFF9E1B32),
                                      Color(0xFF071C25),
                                    ],
                                  ),
                                ],
                              ),
                            MarkerLayer(
                              markers: [
                                if (_selectedStart != null)
                                  Marker(
                                    point: ll.LatLng(
                                      _selectedStart!.location.lat,
                                      _selectedStart!.location.lon,
                                    ),
                                    width: 38,
                                    height: 38,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF9E1B32),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 3,
                                        ),
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'A',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (_selectedDestination != null)
                                  Marker(
                                    point: ll.LatLng(
                                      _selectedDestination!.location.lat,
                                      _selectedDestination!.location.lon,
                                    ),
                                    width: 38,
                                    height: 38,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: turquoiseDark,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 3,
                                        ),
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'B',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (_pickingPointOnMap)
                              const IgnorePointer(
                                child: Center(
                                  child: Icon(
                                    Icons.my_location_rounded,
                                    color: Color(0xFF087A45),
                                    size: 36,
                                    shadows: [
                                      Shadow(
                                        color: Colors.white,
                                        blurRadius: 5,
                                      ),
                                      Shadow(
                                        color: Colors.white,
                                        blurRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (_pickingPointOnMap)
                              Positioned(
                                bottom: 10,
                                left: 12,
                                right: 12,
                                child: ElevatedButton(
                                  onPressed: _confirmMapPointSelection,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF10D9D1),
                                    foregroundColor: const Color(0xFF071C25),
                                  ),
                                  child: Text(
                                    AppLanguageService.tr(
                                      lv: 'Apstiprināt punktu',
                                      en: 'Confirm point',
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),


                      SizedBox(
                        height: 58,
                        child: FilledButton.icon(
                          onPressed: _findPlacesAlongRoute,
                          icon: const Icon(Icons.alt_route_rounded),
                          label: Text(
                            AppLanguageService.tr(
                              lv: 'Atrast vietas pa ceļam',
                              en: 'Find places along route',
                            ),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: turquoise,
                            foregroundColor: const Color(0xFF042126),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (AdConsentService.canRequestAds &&
                  MediaQuery.of(context).viewInsets.bottom == 0)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: AdMobBanner(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildLocationCard({
    required String title,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
    required List<PlaceSuggestion> suggestions,
    required bool isSearching,
    required ValueChanged<PlaceSuggestion> onSuggestionTap,
    required VoidCallback onMapTap,
    required VoidCallback onMicTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF10D9D1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF10D9D1).withValues(alpha: 0.85),
              width: 1.4,
            ),
          ),
          child: Text(
            title,
            style: const TextStyle(
              color: const Color(0xFF071C25),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),

        const SizedBox(height: 8),

        TextField(
          controller: controller,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            prefixIcon: Icon(
              icon,
              color: const Color(0xFF6B52E5),
              size: 23,
            ),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 96,
              minHeight: 48,
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: onMicTap,
                  tooltip: AppLanguageService.tr(
                    lv: 'Balss ievade',
                    en: 'Voice input',
                  ),
                  icon: Icon(
                    _isListening &&
                        _listeningField ==
                            (identical(controller, _startController) ? 'A' : 'B')
                        ? Icons.mic_rounded
                        : Icons.mic_none_rounded,
                    color: _isListening &&
                        _listeningField ==
                            (identical(controller, _startController) ? 'A' : 'B')
                        ? Colors.redAccent
                        : const Color(0xFFB348FF),
                    size: 24,
                  ),
                ),
                IconButton(
                  onPressed: onMapTap,
                  tooltip: AppLanguageService.tr(
                    lv: 'Izvēlēties kartē',
                    en: 'Choose on map',
                  ),
                  icon: const Icon(
                    Icons.map_outlined,
                    color: Color(0xFF6B52E5),
                    size: 24,
                  ),
                ),
              ],
            ),
            filled: true,
            fillColor: const Color(0xFFFAF8FD),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(
                color: Colors.grey.shade300,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(
                color: Color(0xFF6B52E5),
                width: 2,
              ),
            ),
          ),
        ),

        if (isSearching) ...[
          const SizedBox(height: 8),
          const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),
          ),
        ],

        if (!isSearching && suggestions.isNotEmpty) ...[
          const SizedBox(height: 8),

          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFAF8FD),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.grey.shade300,
              ),
            ),
            child: Column(
              children: suggestions.map((suggestion) {
                return ListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  leading: const Icon(
                    Icons.place_outlined,
                    color: Color(0xFF6B52E5),
                    size: 20,
                  ),
                  title: Text(
                    suggestion.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    onSuggestionTap(suggestion);
                  },
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }
}


