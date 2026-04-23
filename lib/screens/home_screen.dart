import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'risk_map_screen.dart';
import 'alerts_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// HOME SCREEN (Tab Controller)
// ─────────────────────────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      const DashboardScreen(),
      const RiskMapScreen(),
      const AlertsScreen(),
      const HistoryScreen(),
      const ProfileScreen(),
    ];
  }

  void navigateTo(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_selectedIndex],
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenHeight = MediaQuery.of(context).size.height;
    final vertPad = screenHeight < 700 ? 5.0 : 10.0;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A1628) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withOpacity(0.07)
                : Colors.grey.shade200,
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.5)
                : Colors.black.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: vertPad),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(0, Icons.dashboard_rounded, 'Dashboard'),
              _navItem(1, Icons.map_rounded, 'Risk Map'),
              _navItem(2, Icons.notifications_rounded, 'Alerts'),
              _navItem(3, Icons.history_rounded, 'History'),
              _navItem(4, Icons.person_rounded, 'Profile'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final bool isSelected = _selectedIndex == index;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final unselectedColor =
    isDark ? Colors.white.withOpacity(0.4) : Colors.grey.shade500;
    final screenWidth = MediaQuery.of(context).size.width;
    final horizPad = screenWidth < 380 ? 8.0 : 12.0;

    return GestureDetector(
      onTap: () => navigateTo(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(horizontal: horizPad, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.orange.shade700.withOpacity(0.22)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: isSelected
              ? Border.all(
              color: Colors.orange.shade600.withOpacity(0.45), width: 1)
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.15 : 1.0,
              duration: const Duration(milliseconds: 280),
              child: Icon(
                icon,
                color: isSelected ? Colors.orange.shade400 : unselectedColor,
                size: 22,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                color: isSelected ? Colors.orange.shade300 : unselectedColor,
                letterSpacing: 0.3,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SENSOR DATA MODEL
// ─────────────────────────────────────────────────────────────────────────────

class SensorReading {
  final String temperature;
  final String airQuality;
  final String rainStatus;
  final String pressure;
  final String altitude;
  final String pollution;
  final String safeRoute;

  final double rawTemperature;
  final double rawAirQuality;
  final double rawPressure;
  final double rawAltitude;
  final double rawPollution;
  final double rawRain;
  final double rawLatitude;
  final double rawLongitude;

  final double riskScore;
  final String riskLevel;

  const SensorReading({
    this.temperature = '--',
    this.airQuality = '--',
    this.rainStatus = '--',
    this.pressure = '--',
    this.altitude = '--',
    this.pollution = '--',
    this.safeRoute = 'Highway 101',
    this.rawTemperature = 0.0,
    this.rawAirQuality = 0.0,
    this.rawPressure = 0.0,
    this.rawAltitude = 0.0,
    this.rawPollution = 0.0,
    this.rawRain = 0.0,
    this.rawLatitude = 0.0,
    this.rawLongitude = 0.0,
    this.riskScore = 0.0,
    this.riskLevel = 'Unknown',
  });

  factory SensorReading.fromMap(Map<dynamic, dynamic> raw) {
    double toD(dynamic v) {
      if (v == null) return 0.0;
      if (v is num) return v.toDouble();
      if (v is bool) return v ? 1.0 : 0.0;
      return double.tryParse(v.toString()) ?? 0.0;
    }

    String fmtNum(dynamic v, String unit) {
      final d = toD(v);
      return '${d.toStringAsFixed(1)}$unit';
    }

    final rawTemp = toD(raw['temperature']);

    final rawAQ = toD(raw['air_raw']);
    final aqLabel = raw['air_quality']?.toString() ?? '';
    final aqDisplay = aqLabel.isNotEmpty ? aqLabel : fmtNum(rawAQ, '');

    final isRaining = raw['is_raining'];
    double parseRain(dynamic v) {
      if (v == null) return 0.0;
      if (v is bool) return v ? 1.0 : 0.0;
      if (v is num) return v.toDouble().clamp(0.0, 1.0);
      final s = v.toString().toLowerCase();
      return (s == 'true' ||
          s == '1' ||
          s == 'raining' ||
          s == 'rain' ||
          s == 'wet')
          ? 1.0
          : 0.0;
    }

    final rainRaw = parseRain(isRaining);
    final rainLabel = raw['rain']?.toString() ?? '';
    final rainDisplay = rainLabel.isNotEmpty
        ? rainLabel
        : (rainRaw >= 0.5 ? 'Raining 🌧' : 'No Rain ☀️');

    final rawPres = toD(raw['pressure']);
    final rawAlt = toD(raw['altitude']);

    final pollutedBool = raw['polluted'];
    final rawPoll = parseRain(pollutedBool);
    final pollDisplay = rawPoll >= 0.5 ? 'Polluted ⚠️' : 'Clean ✅';

    final gpsValid = raw['gps_valid'];
    final isGpsOk = (gpsValid is bool && gpsValid) ||
        (gpsValid is String && gpsValid.toLowerCase() == 'true');
    final rawLat = isGpsOk ? toD(raw['latitude'] ?? raw['lat']) : 0.0;
    final rawLng = isGpsOk
        ? toD(raw['longitude'] ?? raw['lng'] ?? raw['lon'])
        : 0.0;

    final safeRoute =
    (raw['safeRoute'] ?? raw['safe_route'] ?? 'Highway 101').toString();

    return SensorReading(
      temperature: fmtNum(rawTemp, '°C'),
      airQuality: aqDisplay,
      rainStatus: rainDisplay,
      pressure: fmtNum(rawPres, ' hPa'),
      altitude: fmtNum(rawAlt, ' m'),
      pollution: pollDisplay,
      safeRoute: safeRoute,
      rawTemperature: rawTemp,
      rawAirQuality: rawAQ,
      rawPressure: rawPres,
      rawAltitude: rawAlt,
      rawPollution: rawPoll,
      rawRain: rainRaw,
      rawLatitude: rawLat,
      rawLongitude: rawLng,
    );
  }

  SensorReading copyWithRisk(double score, String level) => SensorReading(
    temperature: temperature,
    airQuality: airQuality,
    rainStatus: rainStatus,
    pressure: pressure,
    altitude: altitude,
    pollution: pollution,
    safeRoute: safeRoute,
    rawTemperature: rawTemperature,
    rawAirQuality: rawAirQuality,
    rawPressure: rawPressure,
    rawAltitude: rawAltitude,
    rawPollution: rawPollution,
    rawRain: rawRain,
    rawLatitude: rawLatitude,
    rawLongitude: rawLongitude,
    riskScore: score,
    riskLevel: level,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// TFLITE RISK ENGINE
// ─────────────────────────────────────────────────────────────────────────────

class RiskEngine {
  static const _modelAsset =
      'assets/models/road_accident_model_quantized (1).tflite';

  Interpreter? _interp;
  bool _ready = false;

  bool get isReady => _ready;

  Future<void> load() async {
    try {
      _interp = await Interpreter.fromAsset(_modelAsset);
      _ready = true;
      debugPrint('[RiskEngine] ✓ Model loaded');
    } catch (e) {
      debugPrint('[RiskEngine] ✗ Could not load model: $e');
    }
  }

  double infer(SensorReading s, double lat, double lng) {
    if (!_ready || _interp == null) return _heuristic(s);

    try {
      final input = [
        [
          s.rawTemperature,
          s.rawAirQuality,
          s.rawPressure,
          s.rawAltitude,
          s.rawPollution,
          s.rawRain,
          lat,
          lng,
        ]
      ];
      final output = List.generate(1, (_) => List.filled(1, 0.0));
      _interp!.run(input, output);
      final score = (output[0][0] as double).clamp(0.0, 1.0);
      debugPrint('[RiskEngine] score=$score  lat=$lat  lng=$lng');
      return score;
    } catch (e) {
      debugPrint('[RiskEngine] inference error: $e');
      return _heuristic(s);
    }
  }

  double _heuristic(SensorReading s) {
    double score = 0.0;
    score += (s.rawTemperature.clamp(0, 50) / 50) * 0.10;
    score += (s.rawAirQuality.clamp(0, 4095) / 4095) * 0.20;
    score += s.rawPollution * 0.25;
    score += (s.rawPressure > 0
        ? (1 - (s.rawPressure.clamp(900, 1050) - 900) / 150) * 0.10
        : 0.0);
    score += s.rawRain * 0.35;
    return score.clamp(0.0, 1.0);
  }

  void dispose() => _interp?.close();
}

// ─────────────────────────────────────────────────────────────────────────────
// DASHBOARD SCREEN
// ─────────────────────────────────────────────────────────────────────────────

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin {
  bool _animationReady = false;
  AnimationController? _animController;
  Animation<double>? _fadeAnim;
  Animation<Offset>? _slideAnim;

  bool _isRefreshing = false;

  String _userName = '';
  bool _loadingUser = true;

  SensorReading _sensor = const SensorReading();
  bool _dbError = false;

  double _deviceLat = 0.0;
  double _deviceLng = 0.0;
  String _locationSource = '';

  int _unreadCount = 0;

  final RiskEngine _riskEngine = RiskEngine();

  DatabaseReference? _sensorRef;

  // --- NEW: for saving predictions ---
  double _lastSavedRisk = -1.0;

  @override
  void initState() {
    super.initState();
    _initAnimation();
    _loadModel();
    _initLocation();
    _initFirebase();
  }

  Future<void> _loadModel() async {
    await _riskEngine.load();
    if (mounted && _sensor.rawTemperature != 0.0) _runInference(_sensor);
  }

  Future<void> _initLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      if (mounted) {
        _deviceLat = pos.latitude;
        _deviceLng = pos.longitude;
        _runInference(_sensor);
      }
    } catch (e) {
      debugPrint('[GPS] $e');
    }
  }

  // --- NEW: helper to collect risk factors ---
  List<String> _getRiskFactors(SensorReading s) {
    List<String> factors = [];
    if (s.rawTemperature > 40) factors.add('High temperature');
    if (s.rawTemperature < 0) factors.add('Freezing temperature');
    if (s.rawRain > 0.5) factors.add('Rainy conditions');
    if (s.rawPollution > 0.5) factors.add('High pollution');
    if (s.rawAirQuality > 300) factors.add('Poor air quality');
    if (s.riskScore > 0.7) factors.add('High risk zone');
    if (s.riskScore > 0.4 && s.riskScore <= 0.7) factors.add('Moderate risk zone');
    return factors;
  }

  // --- NEW: save prediction to Firebase ---
  Future<void> _savePrediction(double riskScore, String riskLevel, SensorReading sensor) async {
    try {
      final ref = FirebaseDatabase.instance.ref('predictions/${DateTime.now().millisecondsSinceEpoch}');
      await ref.set({
        'timestamp': DateTime.now().toIso8601String(),
        'riskScore': riskScore,
        'riskLevel': riskLevel,
        'location': sensor.safeRoute,
        'factors': _getRiskFactors(sensor),
        'safePath': sensor.safeRoute,
      });
      debugPrint('✅ Prediction saved to Firebase');
    } catch (e) {
      debugPrint('❌ Failed to save prediction: $e');
    }
  }

  // --- MODIFIED: run inference AND save prediction ---
  void _runInference(SensorReading s) {
    final useSensorGps = s.rawLatitude != 0.0 && s.rawLongitude != 0.0;
    final lat = useSensorGps ? s.rawLatitude : _deviceLat;
    final lng = useSensorGps ? s.rawLongitude : _deviceLng;
    final src = useSensorGps ? 'Sensor GPS' : 'Device GPS';

    final score = _riskEngine.infer(s, lat, lng);
    final level = score < 0.4 ? 'Low' : score < 0.7 ? 'Moderate' : 'High';

    if (mounted) {
      setState(() {
        _sensor = s.copyWithRisk(score, level);
        _locationSource = src;
      });
      // Save only if risk score changed significantly (avoid flooding)
      if ((score - _lastSavedRisk).abs() > 0.05) {
        _lastSavedRisk = score;
        _savePrediction(score, level, _sensor);
      }
    }
  }

  void _initFirebase() {
    final db = FirebaseDatabase.instance;
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() {
        _userName = 'Driver';
        _loadingUser = false;
      });
    } else if (user.displayName?.isNotEmpty == true) {
      _userName = user.displayName!.split(' ').first;
      _loadingUser = false;
    } else {
      db.ref('users/${user.uid}').onValue.listen((event) {
        if (!mounted) return;
        final data = event.snapshot.value;
        String name = 'Driver';
        if (data is Map) {
          name = (data['name'] ??
              data['displayName'] ??
              data['username'] ??
              user.email?.split('@').first ??
              'Driver')
              .toString()
              .split(' ')
              .first;
        } else {
          name = user.email?.split('@').first ?? 'Driver';
        }
        setState(() {
          _userName = name;
          _loadingUser = false;
        });
      }, onError: (_) {
        if (mounted) {
          setState(() {
            _userName = user.email?.split('@').first ?? 'Driver';
            _loadingUser = false;
          });
        }
      });
    }

    // Database path is already correct: Sensors/current
    _sensorRef = db.ref('Sensors/current');
    _sensorRef!.onValue.listen((event) {
      if (!mounted) return;
      final raw = event.snapshot.value;
      if (raw is Map) {
        setState(() => _dbError = false);
        _runInference(SensorReading.fromMap(raw));
      }
    }, onError: (_) {
      if (mounted) setState(() => _dbError = true);
    });

    _listenToAlerts(db, user);
  }

  void _listenToAlerts(FirebaseDatabase db, User? user) {
    db.ref('alerts').onValue.listen((event) {
      if (!mounted) return;
      final data = event.snapshot.value;
      debugPrint('[ALERTS] alerts node: $data');
      int count = _countUnread(data);

      if (user != null) {
        db.ref('users/${user.uid}/alerts').get().then((snap) {
          if (!mounted) return;
          count += _countUnread(snap.value);
          debugPrint('[ALERTS] total unread: $count');
          setState(() => _unreadCount = count);
        });
      } else {
        setState(() => _unreadCount = count);
      }
    }, onError: (e) {
      debugPrint('[ALERTS] alerts node error: $e');
      if (user != null) {
        db.ref('users/${user.uid}/alerts').onValue.listen((event) {
          if (!mounted) return;
          final count = _countUnread(event.snapshot.value);
          debugPrint('[ALERTS] user alerts unread: $count');
          setState(() => _unreadCount = count);
        });
      }
    });
  }

  int _countUnread(dynamic data) {
    if (data == null) return 0;
    if (data is int) return data;
    if (data is double) return data.toInt();
    if (data is Map) {
      if (data.containsKey('count')) {
        return (data['count'] as num?)?.toInt() ?? 0;
      }
      int count = 0;
      data.forEach((key, value) {
        if (value is Map) {
          if (value['read'] != true) count++;
        } else {
          count++;
        }
      });
      return count;
    }
    if (data is List) {
      return data.where((item) {
        if (item is Map) return item['read'] != true;
        return item != null;
      }).length;
    }
    return 0;
  }

  void _initAnimation() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _animController = AnimationController(
          vsync: this, duration: const Duration(milliseconds: 900));
      _fadeAnim =
          CurvedAnimation(parent: _animController!, curve: Curves.easeIn);
      _slideAnim =
          Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
              CurvedAnimation(parent: _animController!, curve: Curves.easeOut));
      setState(() => _animationReady = true);
      _animController!.forward();
    });
  }

  @override
  void dispose() {
    _animController?.dispose();
    _riskEngine.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _isRefreshing = true);
    await _initLocation();
    try {
      final snap = await _sensorRef!.get();
      if (snap.value is Map && mounted) {
        _runInference(SensorReading.fromMap(snap.value as Map));
      }
    } catch (_) {}
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) setState(() => _isRefreshing = false);
  }

  void _goToTab(int i) =>
      context.findAncestorStateOfType<_HomeScreenState>()?.navigateTo(i);

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  Color get _riskColor => _sensor.riskScore < 0.4
      ? const Color(0xFF22C55E)
      : _sensor.riskScore < 0.7
      ? const Color(0xFFF59E0B)
      : const Color(0xFFEF4444);

  String get _riskAdvice => _sensor.riskScore < 0.4
      ? 'Road conditions are safe.\nDrive with normal caution.'
      : _sensor.riskScore < 0.7
      ? 'Moderate risk detected.\nReduce speed & stay alert.'
      : 'High risk conditions!\nConsider an alternate route.';

  List<Map<String, dynamic>> get _cards => [
    {
      'title': 'Temperature',
      'icon': Icons.thermostat_rounded,
      'value': _sensor.temperature,
      'sub': 'Ambient °C',
      'grad': [const Color(0xFFFF6B35), const Color(0xFFFF8C42)],
      'glow': const Color(0xFFFF6B35),
    },
    {
      'title': 'Air Quality',
      'icon': Icons.air_rounded,
      'value': _sensor.airQuality,
      'sub': 'Air Quality Index',
      'grad': [const Color(0xFF00B4D8), const Color(0xFF0096C7)],
      'glow': const Color(0xFF00B4D8),
    },
    {
      'title': 'Rain Status',
      'icon': Icons.water_drop_rounded,
      'value': _sensor.rainStatus,
      'sub': 'Precipitation',
      'grad': [const Color(0xFF4361EE), const Color(0xFF3A0CA3)],
      'glow': const Color(0xFF4361EE),
    },
    {
      'title': 'Pressure',
      'icon': Icons.speed_rounded,
      'value': _sensor.pressure,
      'sub': 'Atmospheric hPa',
      'grad': [const Color(0xFF7209B7), const Color(0xFF560BAD)],
      'glow': const Color(0xFF7209B7),
    },
    {
      'title': 'Altitude',
      'icon': Icons.terrain_rounded,
      'value': _sensor.altitude,
      'sub': 'Above sea level m',
      'grad': [const Color(0xFF2EC4B6), const Color(0xFF1A936F)],
      'glow': const Color(0xFF2EC4B6),
    },
    {
      'title': 'Pollution',
      'icon': Icons.warning_amber_rounded,
      'value': _sensor.pollution,
      'sub': 'Air Pollution Status',
      'grad': [const Color(0xFFE63946), const Color(0xFFC1121F)],
      'glow': const Color(0xFFE63946),
    },
  ];

  @override
  Widget build(BuildContext context) {
    if (!_animationReady) return const _LoadingShell();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: [0.0, 0.45, 1.0],
            colors: [
              Color(0xFF0D1B3E),
              Color(0xFF1A1060),
              Color(0xFF110830)
            ],
          )
              : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.grey.shade100,
              Colors.white,
              Colors.grey.shade50
            ],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim!,
            child: SlideTransition(
              position: _slideAnim!,
              child: RefreshIndicator(
                onRefresh: _refresh,
                color: Colors.orange.shade400,
                backgroundColor: const Color(0xFF1A1060),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    _pad(_buildAppBar()),
                    _gap(22),
                    if (_dbError) _pad(_buildErrorBanner()),
                    _pad(_buildRiskCard()),
                    _gap(8),
                    if (_locationSource.isNotEmpty)
                      _pad(_buildLocationChip()),
                    _gap(8),
                    _pad(_buildSafePathBanner()),
                    _gap(22),
                    _pad(_buildSensorHeader()),
                    _gap(12),
                    _buildSensorGrid(),
                    _gap(22),
                    _pad(Builder(builder: (ctx) {
                      final isDark =
                          Theme.of(ctx).brightness == Brightness.dark;
                      return Text('Quick Actions',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black87,
                              letterSpacing: 0.4));
                    })),
                    _gap(12),
                    _pad(_buildQuickActions()),
                    _gap(30),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  SliverToBoxAdapter _pad(Widget w) => SliverToBoxAdapter(
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22), child: w));
  SliverToBoxAdapter _gap(double h) =>
      SliverToBoxAdapter(child: SizedBox(height: h));

  Widget _buildAppBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor =
    isDark ? Colors.white.withOpacity(0.55) : Colors.black45;
    final bgColor = isDark
        ? Colors.white.withOpacity(0.08)
        : Colors.black.withOpacity(0.06);
    final borderColor = isDark
        ? Colors.white.withOpacity(0.15)
        : Colors.black.withOpacity(0.10);
    final iconColor =
    isDark ? Colors.white.withOpacity(0.75) : Colors.black54;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_greeting(),
                  style: TextStyle(
                      fontSize: 12,
                      color: subColor,
                      letterSpacing: 0.5,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Hello, ',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w300,
                          color: textColor)),
                  _loadingUser
                      ? Container(
                      width: 80,
                      height: 22,
                      decoration: BoxDecoration(
                          color: textColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6)))
                      : Flexible(
                    child: Text(
                      '$_userName 👋',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                          letterSpacing: 0.3),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text('SAFETY DASHBOARD',
                  style: TextStyle(
                      fontSize: 11,
                      color: Colors.orange.shade400,
                      letterSpacing: 2.0,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _iconBtn(Icons.refresh_rounded, _isRefreshing ? null : _refresh,
                loading: _isRefreshing),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 6),
              child: GestureDetector(
                onTap: () => _goToTab(2),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 3))
                        ],
                      ),
                      child: Icon(Icons.notifications_outlined,
                          color: iconColor, size: 20),
                    ),
                    if (_unreadCount > 0)
                      Positioned(
                        top: -6,
                        right: -6,
                        child: Container(
                          constraints: const BoxConstraints(
                              minWidth: 20, minHeight: 20),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red.shade600,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF0D1B3E)
                                  : Colors.white,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.red.withOpacity(0.6),
                                blurRadius: 8,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Text(
                            _unreadCount > 99 ? '99+' : '$_unreadCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildErrorBanner() => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.red.withOpacity(0.12),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.red.withOpacity(0.35)),
    ),
    child: Row(children: [
      const Icon(Icons.wifi_off_rounded, color: Colors.red, size: 18),
      const SizedBox(width: 10),
      Expanded(
          child: Text(
              'Cannot reach database. Showing last known values.',
              style: TextStyle(
                  color: Colors.red.shade300,
                  fontSize: 12,
                  fontWeight: FontWeight.w500))),
    ]),
  );

  Widget _buildLocationChip() {
    final isSensor = _locationSource == 'Sensor GPS';
    final color =
    isSensor ? const Color(0xFF22C55E) : const Color(0xFF00B4D8);
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(
              isSensor ? Icons.sensors_rounded : Icons.smartphone_rounded,
              size: 11,
              color: color),
          const SizedBox(width: 5),
          Text('Location: $_locationSource',
              style: TextStyle(
                  fontSize: 10,
                  color: color,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3)),
        ]),
      ),
    );
  }

  Widget _buildRiskCard() {
    return LayoutBuilder(builder: (context, constraints) {
      final isNarrow = constraints.maxWidth < 320;
      final circleSize = isNarrow ? 80.0 : 95.0;
      final percentFontSize = isNarrow ? 16.0 : 20.0;
      final levelFontSize = isNarrow ? 20.0 : 26.0;

      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withOpacity(0.09),
              Colors.white.withOpacity(0.04)
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withOpacity(0.13)),
          boxShadow: [
            BoxShadow(
                color: _riskColor.withOpacity(0.18),
                blurRadius: 30,
                offset: const Offset(0, 10),
                spreadRadius: 2)
          ],
        ),
        child: Row(children: [
          SizedBox(
            width: circleSize,
            height: circleSize,
            child: Stack(alignment: Alignment.center, children: [
              Container(
                  width: circleSize,
                  height: circleSize,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: _riskColor.withOpacity(0.28),
                            blurRadius: 20,
                            spreadRadius: 2)
                      ])),
              SizedBox(
                width: circleSize - 7,
                height: circleSize - 7,
                child: CircularProgressIndicator(
                    value: _sensor.riskScore,
                    strokeWidth: 7,
                    backgroundColor: Colors.white.withOpacity(0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(_riskColor),
                    strokeCap: StrokeCap.round),
              ),
              Text('${(_sensor.riskScore * 100).toInt()}%',
                  style: TextStyle(
                      fontSize: percentFontSize,
                      fontWeight: FontWeight.bold,
                      color: _riskColor,
                      letterSpacing: -0.5)),
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('CURRENT RISK LEVEL',
                        style: TextStyle(
                            fontSize: 10,
                            color: Colors.white.withOpacity(0.45),
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                              color: _riskColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                    color: _riskColor.withOpacity(0.7),
                                    blurRadius: 8,
                                    spreadRadius: 2)
                              ])),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(_sensor.riskLevel,
                            style: TextStyle(
                                fontSize: levelFontSize,
                                fontWeight: FontWeight.w800,
                                color: _riskColor,
                                letterSpacing: 0.3,
                                height: 1),
                            overflow: TextOverflow.ellipsis),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text(_riskAdvice,
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withOpacity(0.5),
                            height: 1.55)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                          color: _riskColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: _riskColor.withOpacity(0.35))),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.model_training_rounded,
                            size: 10, color: _riskColor),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                              _riskEngine.isReady
                                  ? 'AI Model · Live'
                                  : 'Heuristic · Live',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: _riskColor,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ]),
                    ),
                  ])),
        ]),
      );
    });
  }

  Widget _buildSafePathBanner() => GestureDetector(
    onTap: () => _goToTab(1),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: [Colors.orange.shade800, Colors.deepOrange.shade600],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.orange.shade700.withOpacity(0.45),
              blurRadius: 22,
              offset: const Offset(0, 8),
              spreadRadius: 1)
        ],
      ),
      child: Row(children: [
        Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.18),
                borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.route_rounded,
                color: Colors.white, size: 26)),
        const SizedBox(width: 14),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Safe Route Available',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          letterSpacing: 0.3)),
                  const SizedBox(height: 3),
                  Text('Take ${_sensor.safeRoute} to avoid risk zones',
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.4),
                      overflow: TextOverflow.ellipsis),
                ])),
        const SizedBox(width: 10),
        Container(
          padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 3))
              ]),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Go',
                style: TextStyle(
                    color: Colors.orange.shade700,
                    fontWeight: FontWeight.w900,
                    fontSize: 13)),
            const SizedBox(width: 4),
            Icon(Icons.arrow_forward_rounded,
                size: 14, color: Colors.orange.shade700),
          ]),
        ),
      ]),
    ),
  );

  Widget _buildSensorHeader() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('Sensor Readings',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.black87,
                letterSpacing: 0.4)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF22C55E).withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border:
            Border.all(color: const Color(0xFF22C55E).withOpacity(0.4)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                    color: Color(0xFF22C55E), shape: BoxShape.circle)),
            const SizedBox(width: 5),
            const Text('Live',
                style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFF22C55E),
                    fontWeight: FontWeight.w700)),
          ]),
        ),
      ],
    );
  }

  SliverPadding _buildSensorGrid() {
    final screenWidth = MediaQuery.of(context).size.width;
    final aspectRatio = screenWidth < 360
        ? 1.10
        : screenWidth < 400
        ? 1.20
        : 1.35;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
                (_, i) => _buildSensorCard(_cards[i]),
            childCount: _cards.length),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: aspectRatio,
        ),
      ),
    );
  }

  Widget _buildSensorCard(Map<String, dynamic> data) {
    final grad = data['grad'] as List<Color>;
    final glow = data['glow'] as Color;
    final value = data['value'] as String;
    final isWaiting = value == '--';

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            grad[0].withOpacity(0.28),
            grad[1].withOpacity(0.13)
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: grad[0].withOpacity(0.40), width: 1.2),
        boxShadow: [
          BoxShadow(
              color: glow.withOpacity(0.20),
              blurRadius: 16,
              offset: const Offset(0, 6))
        ],
      ),
      child: Stack(children: [
        Positioned(
            top: -16,
            right: -16,
            child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      grad[0].withOpacity(0.32),
                      Colors.transparent
                    ])))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.max,
            children: [
              Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                            colors: [
                              grad[0].withOpacity(0.55),
                              grad[1].withOpacity(0.35)
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight),
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                              color: glow.withOpacity(0.35),
                              blurRadius: 6,
                              offset: const Offset(0, 2))
                        ],
                      ),
                      child: Icon(data['icon'] as IconData,
                          color: Colors.white, size: 16),
                    ),
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.only(top: 3),
                      decoration: BoxDecoration(
                        color: isWaiting ? Colors.orange : grad[0],
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                              color: (isWaiting ? Colors.orange : grad[0])
                                  .withOpacity(0.6),
                              blurRadius: 5,
                              spreadRadius: 1)
                        ],
                      ),
                    ),
                  ]),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  isWaiting
                      ? Container(
                      width: 60,
                      height: 16,
                      decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(4)))
                      : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.2)),
                  ),
                  const SizedBox(height: 2),
                  Text(data['title'] as String,
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withOpacity(0.65),
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 1),
                  Text(data['sub'] as String,
                      style: TextStyle(
                          fontSize: 9,
                          color: grad[0].withOpacity(0.9),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1),
                ],
              ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _buildQuickActions() => Row(children: [
    Expanded(
        child: _actionBtn(Icons.map_rounded, 'Risk Map',
            const Color(0xFF3B82F6), () => _goToTab(1))),
    const SizedBox(width: 12),
    Expanded(
        child: _actionBtn(Icons.history_rounded, 'Trip History',
            const Color(0xFFA855F7), () => _goToTab(3))),
    const SizedBox(width: 12),
    Expanded(
        child: _actionBtn(Icons.share_location_rounded, 'Share Location',
            const Color(0xFF14B8A6), _showShareSheet)),
  ]);

  Widget _actionBtn(
      IconData icon, String label, Color color, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color.withOpacity(0.20),
                color.withOpacity(0.08)
              ]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.35)),
          boxShadow: [
            BoxShadow(
                color: color.withOpacity(0.10),
                blurRadius: 12,
                offset: const Offset(0, 4))
          ],
        ),
        child: Column(children: [
          Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: color.withOpacity(0.15), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 20)),
          const SizedBox(height: 7),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? Colors.white.withOpacity(0.85)
                        : Colors.black87,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                maxLines: 2),
          ),
        ]),
      ),
    );
  }

  Future<String> _getLocationText() async {
    if (_sensor.rawLatitude != 0.0 && _sensor.rawLongitude != 0.0) {
      return 'https://maps.google.com/?q=${_sensor.rawLatitude},${_sensor.rawLongitude}';
    }
    if (_deviceLat != 0.0 && _deviceLng != 0.0) {
      return 'https://maps.google.com/?q=$_deviceLat,$_deviceLng';
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      return 'https://maps.google.com/?q=${pos.latitude},${pos.longitude}';
    } catch (_) {
      return 'https://maps.google.com';
    }
  }

  Future<void> _shareVia(String app) async {
    Navigator.pop(context);
    final locationUrl = await _getLocationText();
    final message = Uri.encodeComponent(
        '📍 My current location (Traffic Safety AI):\n$locationUrl');
    Uri uri;
    switch (app) {
      case 'whatsapp':
        uri = Uri.parse('whatsapp://send?text=$message');
        break;
      case 'sms':
        uri = Uri.parse('sms:?body=$message');
        break;
      case 'maps':
        uri = Uri.parse(locationUrl);
        break;
      default:
        return;
    }
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(app == 'whatsapp'
              ? '⚠️ WhatsApp not installed on this device.'
              : '⚠️ Could not open app. Try another option.'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ));
      }
    }
  }

  void _showShareSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1A1060) : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withOpacity(0.2)
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          Text('Share Your Location',
              style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('Choose how to share your live location',
              style: TextStyle(
                  color: isDark
                      ? Colors.white.withOpacity(0.45)
                      : Colors.black45,
                  fontSize: 13)),
          const SizedBox(height: 28),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _shareOption(
                color: const Color(0xFF25D366),
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                isDark: isDark,
                onTap: () => _shareVia('whatsapp')),
            _shareOption(
                color: const Color(0xFF00B4D8),
                icon: Icons.sms_rounded,
                label: 'Message',
                isDark: isDark,
                onTap: () => _shareVia('sms')),
            _shareOption(
                color: const Color(0xFFEA4335),
                icon: Icons.map_rounded,
                label: 'Maps',
                isDark: isDark,
                onTap: () => _shareVia('maps')),
          ]),
          const SizedBox(height: 24),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.06)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.10)
                      : Colors.grey.shade300),
            ),
            child: Row(children: [
              Icon(Icons.location_on_rounded,
                  color: Colors.orange.shade400, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _sensor.rawLatitude != 0.0
                      ? 'Lat: ${_sensor.rawLatitude.toStringAsFixed(5)}, '
                      'Lng: ${_sensor.rawLongitude.toStringAsFixed(5)}'
                      : _deviceLat != 0.0
                      ? 'Lat: ${_deviceLat.toStringAsFixed(5)}, '
                      'Lng: ${_deviceLng.toStringAsFixed(5)}'
                      : 'Fetching location...',
                  style: TextStyle(
                      color: isDark
                          ? Colors.white.withOpacity(0.6)
                          : Colors.black54,
                      fontSize: 12,
                      fontWeight: FontWeight.w500),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _shareOption({
    required Color color,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDark = true,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: color.withOpacity(0.40), width: 1.5),
              boxShadow: [
                BoxShadow(
                    color: color.withOpacity(0.20),
                    blurRadius: 14,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? Colors.white.withOpacity(0.75)
                      : Colors.black87,
                  fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _iconBtn(IconData icon, VoidCallback? onTap,
      {bool loading = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? Colors.white.withOpacity(0.08)
        : Colors.black.withOpacity(0.06);
    final borderColor = isDark
        ? Colors.white.withOpacity(0.15)
        : Colors.black.withOpacity(0.10);
    final iconColor =
    isDark ? Colors.white.withOpacity(0.75) : Colors.black54;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 8,
                offset: const Offset(0, 3))
          ],
        ),
        child: loading
            ? Padding(
            padding: const EdgeInsets.all(11),
            child: CircularProgressIndicator(
                strokeWidth: 2, color: Colors.orange.shade300))
            : Icon(icon, color: iconColor, size: 20),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LOADING SHELL
// ─────────────────────────────────────────────────────────────────────────────

class _LoadingShell extends StatelessWidget {
  const _LoadingShell();
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: isDark
            ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.45, 1.0],
          colors: [
            Color(0xFF0D1B3E),
            Color(0xFF1A1060),
            Color(0xFF110830)
          ],
        )
            : LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.grey.shade100, Colors.white],
        ),
      ),
      child: const Center(child: CircularProgressIndicator()),
    );
  }
}