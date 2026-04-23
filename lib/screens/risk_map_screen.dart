import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../services/location_service.dart';
import '../utils/theme.dart';

// ═══════════════════════════════════════════════════════════════════════
//  SENSOR MODEL  —  RTDB path: /Sensors/current
// ═══════════════════════════════════════════════════════════════════════
class SensorData {
  final String airQuality;
  final int    airRaw;
  final double altitude;
  final double distance;
  final bool   gpsValid;
  final bool   isRaining;
  final bool   polluted;
  final double pressure;
  final String rain;
  final int    rainRaw;
  final double temperature;
  final LatLng? gpsPosition;

  const SensorData({
    required this.airQuality,
    required this.airRaw,
    required this.altitude,
    required this.distance,
    required this.gpsValid,
    required this.isRaining,
    required this.polluted,
    required this.pressure,
    required this.rain,
    required this.rainRaw,
    required this.temperature,
    this.gpsPosition,
  });

  factory SensorData.fromMap(Map<dynamic, dynamic> m) {
    final bool valid = m['gps_valid'] == true;
    LatLng? pos;
    if (valid && m['latitude'] != null && m['longitude'] != null) {
      pos = LatLng(
        (m['latitude']  as num).toDouble(),
        (m['longitude'] as num).toDouble(),
      );
    }
    return SensorData(
      airQuality : (m['air_quality']  as String? ?? 'Good'),
      airRaw     : (m['air_raw']      as num?    ?? 0).toInt(),
      altitude   : (m['altitude']     as num?    ?? 0).toDouble(),
      distance   : (m['distance']     as num?    ?? 0).toDouble(),
      gpsValid   : valid,
      isRaining  : m['is_raining']    == true,
      polluted   : m['polluted']      == true,
      pressure   : (m['pressure']     as num?    ?? 0).toDouble(),
      rain       : (m['rain']         as String? ?? 'No Rain'),
      rainRaw    : (m['rain_raw']     as num?    ?? 0).toInt(),
      temperature: (m['temperature']  as num?    ?? 0).toDouble(),
      gpsPosition: pos,
    );
  }

  RiskLevel get derivedRisk {
    int score = 0;
    if (polluted)                            score += 2;
    if (isRaining)                           score += 1;
    if (airQuality.toLowerCase() == 'poor')  score += 2;
    if (airQuality.toLowerCase() == 'moderate') score += 1;
    if (distance   < 30)                     score += 2;
    if (temperature > 40 || temperature < 0) score += 1;
    if (score >= 4) return RiskLevel.high;
    if (score >= 2) return RiskLevel.medium;
    return RiskLevel.low;
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  RISK ZONE MODEL  —  Firestore collection: risk_zones
// ═══════════════════════════════════════════════════════════════════════
enum RiskLevel { high, medium, low }

class RiskZoneModel {
  final String       id;
  final String       name;
  final RiskLevel    level;
  final List<LatLng> points;
  final DateTime     updatedAt;

  const RiskZoneModel({
    required this.id,
    required this.name,
    required this.level,
    required this.points,
    required this.updatedAt,
  });

  factory RiskZoneModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final points = (data['points'] as List<dynamic>? ?? []).map((p) {
      final gp = p as GeoPoint;
      return LatLng(gp.latitude, gp.longitude);
    }).toList();

    RiskLevel level;
    switch ((data['riskLevel'] as String? ?? '').toLowerCase()) {
      case 'high':   level = RiskLevel.high;   break;
      case 'medium': level = RiskLevel.medium; break;
      default:       level = RiskLevel.low;
    }
    return RiskZoneModel(
      id       : doc.id,
      name     : data['name']      as String? ?? 'Unknown Zone',
      level    : level,
      points   : points,
      updatedAt: (data['updatedAt'] as Timestamp? ?? Timestamp.now()).toDate(),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  SCREEN
// ═══════════════════════════════════════════════════════════════════════
class RiskMapScreen extends StatefulWidget {
  const RiskMapScreen({super.key});
  @override
  State<RiskMapScreen> createState() => _RiskMapScreenState();
}

class _RiskMapScreenState extends State<RiskMapScreen>
    with TickerProviderStateMixin {

  // ── Map ──────────────────────────────────────────────────
  GoogleMapController? _mapController;
  final Completer<GoogleMapController> _mapControllerCompleter = Completer();
  LatLng _activePosition = const LatLng(33.5651, 73.0169);
  LatLng? _pendingCameraMove;  // store move request if map not ready

  final Set<Marker>  _markers   = {};
  final Set<Polygon> _riskZones = {};

  // ── Firebase RTDB ────────────────────────────────────────
  final _rtdbRef = FirebaseDatabase.instance.ref('Sensors/current');
  StreamSubscription<DatabaseEvent>? _sensorSub;
  SensorData? _sensor;

  // ── Firestore zones ──────────────────────────────────────
  StreamSubscription<QuerySnapshot>? _zonesSub;
  List<RiskZoneModel> _zones = [];

  // ── UI state ─────────────────────────────────────────────
  bool           _loadingZones  = true;
  bool           _loadingSensor = true;
  bool           _fabLoading    = false;
  String?        _errorMsg;
  RiskZoneModel? _selectedZone;
  bool           _legendOpen   = true;
  bool           _sensorOpen   = true;
  String         _locSource    = 'Mobile GPS';
  bool           _initialLocationDone = false;

  // ── Animations ───────────────────────────────────────────
  late AnimationController _pulseCtrl, _panelCtrl;
  late Animation<double>   _pulseAnim;
  late Animation<Offset>   _panelSlide;

  static const _darkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0D47A1), Color(0xFF6A1B9A), Color(0xFF1A237E)],
  );
  static const _lightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE3F2FD), Color(0xFFF3E5F5), Color(0xFFEDE7F6)],
  );

  static const _riskClr = {
    RiskLevel.high   : Color(0xFFEF5350),
    RiskLevel.medium : Color(0xFFFF9800),
    RiskLevel.low    : Color(0xFF66BB6A),
  };
  static const _riskLbl = {
    RiskLevel.high   : 'High Risk',
    RiskLevel.medium : 'Medium Risk',
    RiskLevel.low    : 'Low Risk',
  };

  static const _darkMapStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#0e1626"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#8ec3ff"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#0e1626"}]},
  {"featureType":"administrative","elementType":"geometry","stylers":[{"color":"#253557"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#1a2e52"}]},
  {"featureType":"road.arterial","elementType":"geometry","stylers":[{"color":"#243566"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#2c4280"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#081526"}]},
  {"featureType":"poi","elementType":"geometry","stylers":[{"color":"#132039"}]},
  {"featureType":"transit","elementType":"geometry","stylers":[{"color":"#132039"}]}
]''';

  static const _lightMapStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#f5f5f5"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#333333"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#ffffff"}]},
  {"featureType":"road.arterial","elementType":"geometry","stylers":[{"color":"#f0f0f0"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#e0e0e0"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#c8e6f5"}]},
  {"featureType":"poi","elementType":"geometry","stylers":[{"color":"#e9e9e9"}]}
]''';

  // ═══════════════════════════════════════════════════════
  //  Lifecycle
  // ═══════════════════════════════════════════════════════
  @override
  void initState() {
    super.initState();
    _initAnimations();
    _fetchMobileGPS().then((ll) {
      if (ll != null && mounted) {
        _initialLocationDone = true;
        _moveCam(ll);
      }
    });
    _listenSensor();
    _listenZones();
  }

  void _initAnimations() {
    _pulseCtrl = AnimationController(
        vsync: this, duration: const Duration(seconds: 2))
      ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.78, end: 1.0).animate(
        CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));

    _panelCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 380),
        value: 1.0);
    _panelSlide =
        Tween<Offset>(begin: const Offset(0, 1.6), end: Offset.zero).animate(
            CurvedAnimation(parent: _panelCtrl, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _sensorSub?.cancel();
    _zonesSub?.cancel();
    _mapController?.dispose();
    _pulseCtrl.dispose();
    _panelCtrl.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════
  //  Location logic  ✅ FIXED
  // ═══════════════════════════════════════════════════════
  Future<LatLng?> _fetchMobileGPS() async {
    final pos = await LocationService.getCurrentLocation();
    if (pos == null || !mounted) return null;

    final ll = LatLng(pos.latitude, pos.longitude);

    setState(() {
      _activePosition = ll;
      _locSource = 'Mobile GPS';
    });

    _placeUserMarker(ll);
    await _moveCamAsync(ll, zoom: 15);
    return ll;
  }

  void _placeUserMarker(LatLng pos) {
    _markers.removeWhere((m) => m.markerId.value == 'user_loc');
    _markers.add(Marker(
      markerId  : const MarkerId('user_loc'),
      position  : pos,
      zIndex    : 10,
      infoWindow: InfoWindow(title: 'You · $_locSource'),
      icon      : BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
    ));
    if (mounted) setState(() {});
  }

  void _placeSensorMarker(LatLng pos, RiskLevel risk) {
    _markers.removeWhere((m) => m.markerId.value == 'sensor_loc');
    _markers.add(Marker(
      markerId  : const MarkerId('sensor_loc'),
      position  : pos,
      zIndex    : 9,
      infoWindow: InfoWindow(
        title  : '📡 Sensor · ${_riskLbl[risk]}',
        snippet: '${_sensor!.temperature}°C · '
            '${_sensor!.airQuality} air · ${_sensor!.rain}',
      ),
      icon: BitmapDescriptor.defaultMarkerWithHue(
        risk == RiskLevel.high   ? BitmapDescriptor.hueRed
            : risk == RiskLevel.medium ? BitmapDescriptor.hueOrange
            : BitmapDescriptor.hueGreen,
      ),
    ));
    if (mounted) setState(() {});
  }

  void _moveCam(LatLng pos, {double zoom = 14}) {
    if (_mapController == null) return;
    _mapController!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: pos, zoom: zoom),
      ),
    );
  }

  // ✅ ROBUST camera move that always works
  Future<void> _moveCamAsync(LatLng pos, {double zoom = 15}) async {
    // If controller is already available, move immediately
    if (_mapController != null) {
      try {
        await _mapController!.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: pos, zoom: zoom),
          ),
        );
        debugPrint('✅ Camera moved to $pos');
        return;
      } catch (e) {
        debugPrint('⚠️ Direct camera move failed: $e');
      }
    }

    // Otherwise, wait for the completer (up to 5 seconds)
    try {
      final controller = await _mapControllerCompleter.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw Exception('Map controller timeout'),
      );
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: pos, zoom: zoom),
        ),
      );
      debugPrint('✅ Camera moved after waiting for controller');
    } catch (e) {
      debugPrint('❌ Camera move failed: $e');
      // Store the move for later when map is created
      _pendingCameraMove = pos;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Map not ready, will move when loaded')),
        );
      }
    }
  }

  // ═══════════════════════════════════════════════════════
  //  Firebase RTDB
  // ═══════════════════════════════════════════════════════
  void _listenSensor() {
    _sensorSub = _rtdbRef.onValue.listen((event) {
      if (!mounted) return;
      final raw = event.snapshot.value;
      if (raw == null) {
        setState(() => _loadingSensor = false);
        return;
      }

      final data = SensorData.fromMap(raw as Map<dynamic, dynamic>);
      setState(() {
        _sensor        = data;
        _loadingSensor = false;
      });

      if (data.gpsValid && data.gpsPosition != null) {
        _locSource = 'Sensor GPS';
        setState(() => _activePosition = data.gpsPosition!);
        _placeSensorMarker(data.gpsPosition!, data.derivedRisk);
        _moveCam(data.gpsPosition!);
      } else {
        _locSource = 'Mobile GPS';
        setState(() {});
        _fetchMobileGPS().then((ll) {
          if (!mounted) return;
          _placeSensorMarker(_activePosition, data.derivedRisk);
          if (ll != null && !_initialLocationDone) {
            _initialLocationDone = true;
            _moveCam(ll);
          }
        });
      }
    }, onError: (Object e) {
      if (mounted) setState(() { _errorMsg = 'Sensor error: $e'; _loadingSensor = false; });
    });
  }

  // ═══════════════════════════════════════════════════════
  //  Firestore zones
  // ═══════════════════════════════════════════════════════
  void _listenZones() {
    _zonesSub = FirebaseFirestore.instance
        .collection('risk_zones')
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .listen(_onZonesSnap, onError: (Object e) {
      if (mounted) setState(() { _errorMsg = 'Zones error: $e'; _loadingZones = false; });
    });
  }

  void _onZonesSnap(QuerySnapshot snap) {
    if (!mounted) return;
    final models = snap.docs.map(RiskZoneModel.fromFirestore).toList();

    final polys   = <Polygon>{};
    final markers = <Marker>{};

    markers.addAll(_markers.where(
            (m) => ['user_loc', 'sensor_loc'].contains(m.markerId.value)));

    for (final z in models) {
      if (z.points.length < 3) continue;
      final c = _riskClr[z.level]!;

      polys.add(Polygon(
        polygonId       : PolygonId(z.id),
        points          : z.points,
        fillColor       : c.withOpacity(0.22),
        strokeColor     : c,
        strokeWidth     : 2,
        consumeTapEvents: true,
        onTap           : () => _tapZone(z),
      ));

      markers.add(Marker(
        markerId  : MarkerId('lbl_${z.id}'),
        position  : _centroid(z.points),
        infoWindow: InfoWindow(title: z.name, snippet: _riskLbl[z.level]),
        icon      : BitmapDescriptor.defaultMarkerWithHue(
          z.level == RiskLevel.high   ? BitmapDescriptor.hueRed
              : z.level == RiskLevel.medium ? BitmapDescriptor.hueOrange
              : BitmapDescriptor.hueGreen,
        ),
        onTap: () => _tapZone(z),
      ));
    }

    setState(() {
      _zones = models;
      _riskZones ..clear()..addAll(polys);
      _markers   ..clear()..addAll(markers);
      _loadingZones = false;
    });
  }

  LatLng _centroid(List<LatLng> pts) {
    double la = 0, lo = 0;
    for (final p in pts) { la += p.latitude; lo += p.longitude; }
    return LatLng(la / pts.length, lo / pts.length);
  }

  void _tapZone(RiskZoneModel z) {
    setState(() => _selectedZone = z);
    _panelCtrl.forward(from: 0);
    _moveCam(_centroid(z.points));
  }

  void _closeZone() => _panelCtrl.reverse()
      .then((_) { if (mounted) setState(() => _selectedZone = null); });

  // ═══════════════════════════════════════════════════════
  //  BUILD
  // ═══════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeNotifier.instance,
      builder: (context, themeMode, _) {
        final isDark      = Theme.of(context).brightness == Brightness.dark;
        final gradient    = isDark ? _darkGradient : _lightGradient;
        final mapStyle    = isDark ? _darkMapStyle : _lightMapStyle;
        final textColor   = isDark ? Colors.white : Colors.black87;
        final textSecondary = isDark ? Colors.white70 : Colors.black54;
        final borderColor = isDark ? Colors.white12 : Colors.grey.shade300;
        final loading     = _loadingZones || _loadingSensor;

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: _appBar(isDark),
          body: Stack(children: [
            GoogleMap(
              onMapCreated: (c) {
                _mapController = c;
                c.setMapStyle(mapStyle);
                if (!_mapControllerCompleter.isCompleted) {
                  _mapControllerCompleter.complete(c);
                }
                // If there was a pending camera move (from FAB tapped before map was ready), apply it now
                if (_pendingCameraMove != null) {
                  _moveCamAsync(_pendingCameraMove!, zoom: 16).then((_) {
                    _pendingCameraMove = null;
                  });
                } else {
                  Future.delayed(const Duration(milliseconds: 300), () {
                    if (mounted) _moveCam(_activePosition, zoom: 15);
                  });
                }
              },
              initialCameraPosition: CameraPosition(target: _activePosition, zoom: 13),
              markers  : _markers,
              polygons : _riskZones,
              myLocationEnabled      : false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled    : false,
              compassEnabled         : false,
              onTap: (_) => _closeZone(),
            ),
            Positioned(
              top: 0, left: 0, right: 0, height: 140,
              child: IgnorePointer(child: Container(
                decoration: BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [gradient.colors.first.withOpacity(0.92), Colors.transparent],
                )),
              )),
            ),
            if (loading) _loadingOverlay(isDark),
            if (!loading) ...[
              Positioned(
                top  : kToolbarHeight + MediaQuery.of(context).padding.top + 6,
                left : 12, right: 12,
                child: _statsBar(isDark, textColor, textSecondary),
              ),
              // ✅ ADDED: SizedBox before sensor card
              Positioned(
                top  : kToolbarHeight + MediaQuery.of(context).padding.top + 68,
                left : 12, right: 12,
                child: Column(children: [
                  const SizedBox(height: 8), // ✅ extra spacing
                  _sensorCard(_sensor!, isDark, textColor, textSecondary, borderColor),
                ]),
              ),
            ],
            if (_errorMsg != null) _errorBanner(isDark),
            Positioned(
              bottom: _selectedZone != null ? 236 : 90,
              right : 12,
              child : _legend(isDark, textColor, textSecondary),
            ),
            Positioned(
              bottom: _selectedZone != null ? 236 : 90,
              left  : 12,
              child : _fab(isDark),
            ),
            if (_selectedZone != null)
              Positioned(
                bottom: 0, left: 0, right: 0,
                child: SlideTransition(
                  position: _panelSlide,
                  child: _zonePanel(_selectedZone!, isDark, textColor, textSecondary, borderColor),
                ),
              ),
          ]),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════
  //  WIDGET BUILDERS
  // ═══════════════════════════════════════════════════════

  PreferredSizeWidget _appBar(bool isDark) => AppBar(
    backgroundColor: Colors.transparent, elevation: 0,
    title: Text('Risk Map', style: TextStyle(
        color: isDark ? Colors.white : Colors.black87,
        fontWeight: FontWeight.w800, letterSpacing: 1.3, fontSize: 20)),
    actions: [
      _badge(
        icon : _locSource == 'Sensor GPS' ? Icons.sensors : Icons.smartphone,
        label: _locSource,
        color: Colors.blueAccent.shade100,
        isDark: isDark,
      ),
      const SizedBox(width: 6),
      ScaleTransition(scale: _pulseAnim,
        child: _badge(
          icon : Icons.circle, iconSize: 8,
          label: 'LIVE',
          color: Colors.greenAccent,
          isDark: isDark,
        ),
      ),
      const SizedBox(width: 10),
    ],
  );

  Widget _badge({
    required IconData icon,
    required String   label,
    required Color    color,
    required bool     isDark,
    double iconSize = 12,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color        : color.withOpacity(0.15),
      borderRadius : BorderRadius.circular(20),
      border       : Border.all(color: color.withOpacity(0.7), width: 1),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: color, size: iconSize),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(
          color: color, fontSize: 10,
          fontWeight: FontWeight.bold, letterSpacing: 0.8)),
    ]),
  );

  Widget _statsBar(bool isDark, Color textColor, Color textSecondary) {
    int hi = 0, me = 0, lo = 0;
    for (final z in _zones) {
      if (z.level == RiskLevel.high)   hi++;
      if (z.level == RiskLevel.medium) me++;
      if (z.level == RiskLevel.low)    lo++;
    }
    return _glass(isDark: isDark, child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _chip(hi, 'High',   _riskClr[RiskLevel.high]!, isDark),
        _vDiv(isDark),
        _chip(me, 'Medium', _riskClr[RiskLevel.medium]!, isDark),
        _vDiv(isDark),
        _chip(lo, 'Low',    _riskClr[RiskLevel.low]!, isDark),
        _vDiv(isDark),
        _chip(_zones.length, 'Total', Colors.white70, isDark),
      ],
    ));
  }

  Widget _sensorCard(SensorData s, bool isDark, Color textColor, Color textSecondary, Color borderColor) {
    final rc = _riskClr[s.derivedRisk]!;
    return GestureDetector(
      onTap: () => setState(() => _sensorOpen = !_sensorOpen),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 320), curve: Curves.easeInOut,
        child: _glass(isDark: isDark, borderColor: rc.withOpacity(0.5), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              ScaleTransition(scale: _pulseAnim, child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color : rc.withOpacity(0.15), shape: BoxShape.circle,
                  border: Border.all(color: rc, width: 1.2),
                ),
                child: Icon(Icons.sensors, color: rc, size: 15),
              )),
              const SizedBox(width: 10),
              Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Live Sensor', style: TextStyle(
                    color: textColor, fontWeight: FontWeight.w700,
                    fontSize: 13, letterSpacing: 0.4)),
                Text(
                  s.gpsValid
                      ? 'Sensor GPS: ${s.gpsPosition!.latitude.toStringAsFixed(4)}, '
                      '${s.gpsPosition!.longitude.toStringAsFixed(4)}'
                      : 'Sensor GPS invalid · using Mobile GPS',
                  style: TextStyle(
                      color: s.gpsValid
                          ? Colors.greenAccent.shade200
                          : Colors.orange.shade200,
                      fontSize: 10),
                ),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: rc.withOpacity(0.18), borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: rc),
                ),
                child: Text(_riskLbl[s.derivedRisk]!.toUpperCase(),
                    style: TextStyle(color: rc, fontSize: 9,
                        fontWeight: FontWeight.w800, letterSpacing: 0.8)),
              ),
              const SizedBox(width: 6),
              Icon(_sensorOpen ? Icons.expand_less : Icons.expand_more,
                  color: isDark ? Colors.white38 : Colors.black38, size: 18),
            ]),
            if (_sensorOpen) ...[
              const SizedBox(height: 12),
              _metricGrid(s, isDark, textColor),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (s.polluted)  _pill(Icons.cloud,      'Polluted',    const Color(0xFFEF5350), isDark),
                if (s.isRaining) _pill(Icons.water_drop, s.rain,        const Color(0xFF42A5F5), isDark),
                if (!s.gpsValid) _pill(Icons.gps_off,    'GPS Invalid', const Color(0xFFFF9800), isDark),
                if (!s.polluted && !s.isRaining && s.gpsValid)
                  _pill(Icons.check_circle, 'All Clear', const Color(0xFF66BB6A), isDark),
              ]),
            ],
          ],
        )),
      ),
    );
  }

  Widget _metricGrid(SensorData s, bool isDark, Color textColor) => GridView.count(
    crossAxisCount : 3,
    shrinkWrap     : true,
    physics        : const NeverScrollableScrollPhysics(),
    childAspectRatio: 2.2,
    mainAxisSpacing : 6,
    crossAxisSpacing: 6,
    children: [
      _metric(Icons.thermostat, '${s.temperature}°C',                   'Temp',     isDark),
      _metric(Icons.air,         s.airQuality,                           'Air',      isDark),
      _metric(Icons.water_drop,  s.rain,                                 'Rain',     isDark),
      _metric(Icons.compress,   '${s.pressure} hPa',                    'Pressure', isDark),
      _metric(Icons.height,     '${s.altitude.toStringAsFixed(1)} m',   'Altitude', isDark),
      _metric(Icons.straighten, '${s.distance.toStringAsFixed(0)} cm', 'Distance', isDark),
    ],
  );

  Widget _metric(IconData icon, String val, String lbl, bool isDark) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
    decoration: BoxDecoration(
      color : isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: isDark ? Colors.white12 : Colors.grey.shade300),
    ),
    child: Row(children: [
      Icon(icon, color: isDark ? Colors.white38 : Colors.black38, size: 13),
      const SizedBox(width: 5),
      Expanded(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment : MainAxisAlignment.center,
        children: [
          Text(val, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: isDark ? Colors.white : Colors.black87,
                  fontSize: 11, fontWeight: FontWeight.w700)),
          Text(lbl, style: TextStyle(
              color: isDark ? Colors.white38 : Colors.black38, fontSize: 9)),
        ],
      )),
    ]),
  );

  Widget _pill(IconData icon, String label, Color color, bool isDark) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color        : color.withOpacity(0.15),
      borderRadius : BorderRadius.circular(20),
      border       : Border.all(color: color.withOpacity(0.6)),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: color, size: 11),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
    ]),
  );

  Widget _legend(bool isDark, Color textColor, Color textSecondary) => GestureDetector(
    onTap: () => setState(() => _legendOpen = !_legendOpen),
    child: AnimatedSize(
      duration: const Duration(milliseconds: 260), curve: Curves.easeInOut,
      child: _glass(isDark: isDark, padding: const EdgeInsets.all(10), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text('LEGEND', style: TextStyle(
                color: isDark ? Colors.white54 : Colors.black54, fontSize: 9,
                fontWeight: FontWeight.w800, letterSpacing: 1.2)),
            const SizedBox(width: 4),
            Icon(_legendOpen ? Icons.expand_less : Icons.expand_more,
                color: isDark ? Colors.white38 : Colors.black38, size: 14),
          ]),
          if (_legendOpen) ...[
            const SizedBox(height: 8),
            ..._riskClr.entries.map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 13, height: 13, decoration: BoxDecoration(
                  color : e.value.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: e.value, width: 1.5),
                )),
                const SizedBox(width: 7),
                Text(_riskLbl[e.key]!, style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 11, fontWeight: FontWeight.w500)),
              ]),
            )),
            Divider(color: isDark ? Colors.white12 : Colors.black12, height: 10),
            _legendDot(Colors.blueAccent,  'You',    isDark),
            const SizedBox(height: 5),
            _legendDot(Colors.greenAccent, 'Sensor', isDark),
          ],
        ],
      )),
    ),
  );

  Widget _legendDot(Color c, String lbl, bool isDark) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 12, height: 12,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 7),
        Text(lbl, style: TextStyle(
            color: isDark ? Colors.white : Colors.black87,
            fontSize: 11, fontWeight: FontWeight.w500)),
      ]);

  // ✅ FIXED: FAB with robust camera move
  Widget _fab(bool isDark) => GestureDetector(
    onTap: _fabLoading ? null : () async {
      if (!mounted) return;
      setState(() => _fabLoading = true);

      try {
        final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        final ll = LatLng(pos.latitude, pos.longitude);

        if (mounted) {
          setState(() {
            _activePosition = ll;
            _locSource = 'Mobile GPS';
          });
          _placeUserMarker(ll);
          await _moveCamAsync(ll, zoom: 16);

          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Row(children: const [
              Icon(Icons.my_location, color: Colors.white, size: 16),
              SizedBox(width: 8),
              Text('Moved to your location'),
            ]),
            backgroundColor: Colors.green.shade700,
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Location error: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ));
        }
      } finally {
        if (mounted) setState(() => _fabLoading = false);
      }
    },
    child: Container(
      width: 48, height: 48,
      decoration: BoxDecoration(
        gradient    : isDark ? _darkGradient : _lightGradient,
        borderRadius: BorderRadius.circular(14),
        border      : Border.all(
            color: isDark ? Colors.white.withOpacity(0.2) : Colors.grey.shade300),
        boxShadow: [BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.6)
                : Colors.grey.shade400.withOpacity(0.4),
            blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: _fabLoading
          ? const Padding(
        padding: EdgeInsets.all(13),
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: Colors.white,
        ),
      )
          : const Icon(Icons.my_location, color: Colors.white, size: 22),
    ),
  );

  Widget _zonePanel(RiskZoneModel z, bool isDark, Color textColor,
      Color textSecondary, Color borderColor) {
    final c = _riskClr[z.level]!;
    return Container(
      margin  : const EdgeInsets.all(12),
      padding : const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient    : isDark ? _darkGradient : _lightGradient,
        borderRadius: BorderRadius.circular(22),
        border      : Border.all(color: c.withOpacity(0.45), width: 1.5),
        boxShadow   : [BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 24, offset: const Offset(0, -6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: c.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c)),
              child: Text(_riskLbl[z.level]!.toUpperCase(), style: TextStyle(
                  color: c, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
            ),
            const Spacer(),
            GestureDetector(
              onTap: _closeZone,
              child: Container(padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : Colors.black12,
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(Icons.close,
                      color: isDark ? Colors.white54 : Colors.black54, size: 16)),
            ),
          ]),
          const SizedBox(height: 10),
          Text(z.name, style: TextStyle(
              color: isDark ? Colors.white : Colors.black87, fontSize: 20,
              fontWeight: FontWeight.w800, letterSpacing: 0.3)),
          const SizedBox(height: 4),
          Text('Updated: ${_fmt(z.updatedAt)}',
              style: TextStyle(
                  color: isDark ? Colors.white38 : Colors.black38, fontSize: 11)),
          const SizedBox(height: 14),
          Row(children: [
            _infoTile(Icons.place_outlined, 'Centre',
                '${_centroid(z.points).latitude.toStringAsFixed(4)}, '
                    '${_centroid(z.points).longitude.toStringAsFixed(4)}', isDark),
            const SizedBox(width: 10),
            _infoTile(Icons.crop_square_outlined, 'Boundary',
                '${z.points.length} pts', isDark),
          ]),
          if (_sensor != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color : isDark
                    ? Colors.white.withOpacity(0.05)
                    : Colors.black.withOpacity(0.03),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: isDark ? Colors.white12 : Colors.grey.shade300),
              ),
              child: Row(children: [
                Icon(Icons.sensors,
                    color: isDark ? Colors.white38 : Colors.black38, size: 14),
                const SizedBox(width: 8),
                Expanded(child: Text(
                    '${_sensor!.temperature}°C · ${_sensor!.airQuality} air · '
                        '${_sensor!.rain} · ${_riskLbl[_sensor!.derivedRisk]}',
                    style: TextStyle(
                        color: isDark ? Colors.white60 : Colors.black54,
                        fontSize: 11))),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _loadingOverlay(bool isDark) => Container(
    color: isDark ? Colors.black54 : Colors.white70,
    child: Center(child: _glass(isDark: isDark,
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(
            color: isDark ? Colors.white : Colors.blue.shade700, strokeWidth: 2),
        const SizedBox(height: 14),
        Text('Syncing live data…', style: TextStyle(
            color: isDark ? Colors.white70 : Colors.black54,
            fontSize: 13, letterSpacing: 0.5)),
      ]),
    )),
  );

  Widget _errorBanner(bool isDark) => Positioned(
    bottom: 80, left: 12, right: 12,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.red.shade900.withOpacity(0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade300),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline, color: Colors.white70, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(_errorMsg!,
            style: const TextStyle(color: Colors.white70, fontSize: 12))),
        GestureDetector(
            onTap: () => setState(() => _errorMsg = null),
            child: const Icon(Icons.close, color: Colors.white38, size: 16)),
      ]),
    ),
  );

  // ═══════════════════════════════════════════════════════
  //  Shared primitives
  // ═══════════════════════════════════════════════════════
  Widget _glass({
    required Widget child,
    EdgeInsetsGeometry padding =
    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    Color? borderColor,
    required bool isDark,
  }) =>
      Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient    : isDark ? _darkGradient : _lightGradient,
          borderRadius: BorderRadius.circular(16),
          border      : Border.all(
              color: borderColor ??
                  (isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.grey.shade300)),
          boxShadow: [
            BoxShadow(
                color: isDark
                    ? Colors.black.withOpacity(0.35)
                    : Colors.grey.shade400.withOpacity(0.2),
                blurRadius: 12,
                offset: const Offset(0, 4))
          ],
        ),
        child: child,
      );

  Widget _chip(int n, String lbl, Color c, bool isDark) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Text('$n',
            style: TextStyle(
                color: c, fontSize: 18, fontWeight: FontWeight.w800)),
        Text(lbl,
            style: TextStyle(
                color: isDark ? Colors.white54 : Colors.black54,
                fontSize: 10,
                letterSpacing: 0.5)),
      ]);

  Widget _vDiv(bool isDark) => Container(
      width: 1,
      height: 28,
      color: isDark ? Colors.white12 : Colors.black12);

  Widget _infoTile(IconData icon, String lbl, String val, bool isDark) =>
      Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.06)
                  : Colors.black.withOpacity(0.03),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: isDark ? Colors.white12 : Colors.grey.shade300),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon,
                    color: isDark ? Colors.white38 : Colors.black38, size: 13),
                const SizedBox(width: 4),
                Text(lbl,
                    style: TextStyle(
                        color: isDark ? Colors.white38 : Colors.black38,
                        fontSize: 10)),
              ]),
              const SizedBox(height: 4),
              Text(val,
                  style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ]),
          ));

  String _fmt(DateTime d) =>
      '${d.day}/${d.month}/${d.year}  '
          '${d.hour.toString().padLeft(2, '0')}:'
          '${d.minute.toString().padLeft(2, '0')}';
}