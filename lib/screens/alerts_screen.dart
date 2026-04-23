import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_database/firebase_database.dart';
import '../services/notification_service.dart';
import '../utils/theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Alert‑specific colors
// ─────────────────────────────────────────────────────────────────────────────

class _C {
  static const highFill   = Color(0x14FF4141);
  static const highBorder = Color(0x38FF4141);
  static const highIcon   = Color(0x2EFF4141);
  static const highText   = Color(0xFFFF8585);
  static const highDot    = Color(0xFFFF6B6B);

  static const medFill    = Color(0x12FFAF28);
  static const medBorder  = Color(0x33FFAF28);
  static const medIcon    = Color(0x28FFAF28);
  static const medText    = Color(0xFFFFD080);
  static const medDot     = Color(0xFFFFC04D);

  static const lowFill    = Color(0x1228D778);
  static const lowBorder  = Color(0x2E28D778);
  static const lowIcon    = Color(0x2228D778);
  static const lowText    = Color(0xFF5DE8A0);

  static const readFill   = Color(0x0AFFFFFF);
  static const readBorder = Color(0x12FFFFFF);
  static const readIcon   = Color(0x12FFFFFF);

  static const darkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0D47A1), Color(0xFF6A1B9A), Color(0xFF1A237E)],
  );

  static const lightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE3F2FD), Color(0xFFF3E5F5), Color(0xFFEDE7F6)],
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  List<Alert> _alerts = [];
  bool _isLoading = true;
  String _selectedFilter = 'All';

  // ── Search state ─────────────────────────────────────────────────────────────
  bool _searchActive = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  // ── Cooldown map to prevent duplicate alerts (fixed) ────────────────────────
  final Map<String, DateTime> _lastAlertTime = {};

  late DatabaseReference _databaseRef;
  final List<StreamSubscription<DatabaseEvent>> _subscriptions = [];
  final List<String> _filters = ['All', 'High Risk', 'Medium Risk', 'Low Risk'];

  static const double _highDist = 50.0;
  static const double _medDist  = 100.0;
  static const double _highTemp = 40.0;
  static const double _medTemp  = 35.0;

  @override
  void initState() {
    super.initState();
    _databaseRef = FirebaseDatabase.instance.ref();
    _setupRealtimeListeners();
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    for (final s in _subscriptions) s.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ── Search helpers ────────────────────────────────────────────────────────────

  void _openSearch() {
    setState(() => _searchActive = true);
    Future.delayed(const Duration(milliseconds: 80), () {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchController.clear();
    setState(() {
      _searchActive = false;
      _searchQuery = '';
    });
    _searchFocus.unfocus();
  }

  // ── Firebase ──────────────────────────────────────────────────────────────────

  void _setupRealtimeListeners() {
    final ref = _databaseRef.child('Sensors/current');
    void sub(Stream<DatabaseEvent> s, void Function(DatabaseEvent) h) =>
        _subscriptions.add(s.listen(h));

    sub(ref.child('distance').onValue, (e) {
      if (e.snapshot.value != null)
        _checkDistance((e.snapshot.value as num).toDouble());
    });
    sub(ref.child('temperature').onValue, (e) {
      if (e.snapshot.value != null)
        _checkTemperature((e.snapshot.value as num).toDouble());
    });
    sub(ref.child('polluted').onValue, (e) {
      if (e.snapshot.value != null) _checkPollution(e.snapshot.value as bool);
    });
    sub(ref.child('is_raining').onValue, (e) {
      if (e.snapshot.value != null) _checkRain(e.snapshot.value as bool);
    });
    sub(ref.child('gps_valid').onValue, (e) {
      if (e.snapshot.value != null && !(e.snapshot.value as bool)) {
        _addAlert(
          title: 'GPS signal lost',
          message: 'GPS is weak or unavailable. Position tracking may be affected.',
          type: AlertType.medium,
          location: 'System',
        );
      }
    });

    _loadExisting();
    setState(() => _isLoading = false);
  }

  void _checkDistance(double d) {
    if (d <= _highDist) {
      _addAlert(
        title: 'Critical: obstacle detected',
        message: 'Object at ${d.toStringAsFixed(1)} cm — immediate action required.',
        type: AlertType.high,
        location: 'Front Sensor',
      );
    } else if (d <= _medDist) {
      _addAlert(
        title: 'Warning: close object ahead',
        message: 'Object at ${d.toStringAsFixed(1)} cm. Please be cautious.',
        type: AlertType.medium,
        location: 'Front Sensor',
      );
    }
  }

  void _checkTemperature(double t) {
    if (t >= _highTemp) {
      _addAlert(
        title: 'High temperature alert',
        message: 'Engine at ${t.toStringAsFixed(1)}°C — risk of overheating.',
        type: AlertType.high,
        location: 'Engine Compartment',
      );
    } else if (t >= _medTemp) {
      _addAlert(
        title: 'Temperature warning',
        message: 'Engine at ${t.toStringAsFixed(1)}°C. Monitor closely.',
        type: AlertType.medium,
        location: 'Engine Compartment',
      );
    }
  }

  void _checkPollution(bool isPolluted) {
    if (isPolluted) {
      _addAlert(
        title: 'Poor air quality',
        message: 'High pollution detected. Switch to recirculation mode.',
        type: AlertType.medium,
        location: 'Environment',
      );
    } else {
      _addAlert(
        title: 'Good air quality',
        message: 'Air quality is good — windows can be opened safely.',
        type: AlertType.low,
        location: 'Environment',
      );
    }
  }

  void _checkRain(bool isRaining) {
    if (isRaining) {
      _addAlert(
        title: 'Rain detected',
        message: 'Reduce speed and increase following distance.',
        type: AlertType.medium,
        location: 'Weather',
      );
    }
  }

  Future<void> _addAlert({
    required String title,
    required String message,
    required AlertType type,
    required String location,
  }) async {
    // Use the cooldown map instead of scanning _alerts
    final now = DateTime.now();
    final last = _lastAlertTime[title];
    if (last != null && now.difference(last).inMinutes < 5) {
      return; // duplicate within 5 minutes
    }

    final alert = Alert(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      message: message,
      type: type,
      timestamp: now,
      isRead: false,
      location: location,
    );

    try {
      await _databaseRef.child('alerts/${alert.id}').set({
        'id': alert.id,
        'title': alert.title,
        'message': alert.message,
        'type': type.index,
        'timestamp': alert.timestamp.toIso8601String(),
        'isRead': alert.isRead,
        'location': alert.location,
      });
    } catch (e) {
      debugPrint('Save alert error: $e');
    }

    setState(() {
      _alerts.insert(0, alert);
      _lastAlertTime[title] = now; // record the time
    });
    if (type == AlertType.high) await NotificationService.showHighRiskAlert(message);
  }

  Future<void> _loadExisting() async {
    try {
      final snap = await _databaseRef.child('alerts').once();
      if (snap.snapshot.value == null) return;
      final map = Map<String, dynamic>.from(snap.snapshot.value as Map);
      final loaded = map.values.map((v) {
        final d = Map<String, dynamic>.from(v);
        return Alert(
          id: d['id'],
          title: d['title'],
          message: d['message'],
          type: AlertType.values[d['type']],
          timestamp: DateTime.parse(d['timestamp']),
          isRead: d['isRead'],
          location: d['location'],
        );
      }).toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      setState(() => _alerts = loaded);
      // Also populate cooldown map from existing alerts (optional)
      for (final alert in loaded) {
        _lastAlertTime[alert.title] = alert.timestamp;
      }
    } catch (e) {
      debugPrint('Load alerts error: $e');
    }
  }

  // ── Derived list: filter chip + search query applied together ────────────────

  List<Alert> get _filtered {
    List<Alert> list;
    switch (_selectedFilter) {
      case 'High Risk':
        list = _alerts.where((a) => a.type == AlertType.high).toList();
        break;
      case 'Medium Risk':
        list = _alerts.where((a) => a.type == AlertType.medium).toList();
        break;
      case 'Low Risk':
        list = _alerts.where((a) => a.type == AlertType.low).toList();
        break;
      default:
        list = _alerts;
    }

    if (_searchQuery.isEmpty) return list;
    return list.where((a) {
      return a.title.toLowerCase().contains(_searchQuery) ||
          a.message.toLowerCase().contains(_searchQuery) ||
          a.location.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  int get _highCount => _alerts.where((a) => a.type == AlertType.high).length;
  int get _medCount  => _alerts.where((a) => a.type == AlertType.medium).length;
  int get _lowCount  => _alerts.where((a) => a.type == AlertType.low).length;

  // ── Actions ───────────────────────────────────────────────────────────────────

  Future<void> _markRead(Alert alert) async {
    setState(() => alert.isRead = true);
    await _databaseRef.child('alerts/${alert.id}/isRead').set(true);
  }

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeNotifier.instance,
        builder: (context, themeMode, _) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Dialog(
            backgroundColor: isDark ? const Color(0xFF1E1E2E) : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Clear all alerts',
                      style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text('This will permanently remove all alert history.',
                      style: TextStyle(
                          color: isDark ? Colors.white70 : Colors.black54,
                          fontSize: 14,
                          height: 1.5)),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          backgroundColor: isDark
                              ? Colors.white.withOpacity(0.1)
                              : Colors.grey.shade100,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text('Cancel',
                            style: TextStyle(
                                color: isDark ? Colors.white70 : Colors.black54,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          backgroundColor: _C.highFill,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Clear all',
                            style: TextStyle(
                                color: _C.highText,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (ok != true || !mounted) return;
    for (final a in _alerts) {
      await _databaseRef.child('alerts/${a.id}').remove();
    }
    setState(() {
      _alerts.clear();
      _lastAlertTime.clear(); // 🔁 Reset cooldown map so new alerts can appear
      // Also reset search state
      _searchController.clear();
      _searchQuery = '';
      _searchActive = false;
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('All alerts cleared'),
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1E1E2E)
          : Colors.grey.shade200,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeNotifier.instance,
      builder: (context, themeMode, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final gradient = isDark ? _C.darkGradient : _C.lightGradient;
        final surfaceColor =
        isDark ? const Color(0xCC1E1E2E) : Colors.white.withOpacity(0.9);
        final textColor = isDark ? Colors.white : Colors.black87;
        final textSecondary = isDark ? Colors.white70 : Colors.black54;
        final textTertiary = isDark
            ? Colors.white.withOpacity(0.38)
            : Colors.black.withOpacity(0.38);
        final dividerColor = isDark ? Colors.white12 : Colors.black12;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Container(
            decoration: BoxDecoration(gradient: gradient),
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _buildBody(
              isDark: isDark,
              surfaceColor: surfaceColor,
              textColor: textColor,
              textSecondary: textSecondary,
              textTertiary: textTertiary,
              dividerColor: dividerColor,
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody({
    required bool isDark,
    required Color surfaceColor,
    required Color textColor,
    required Color textSecondary,
    required Color textTertiary,
    required Color dividerColor,
  }) {
    final top = MediaQuery.of(context).padding.top;
    return Column(children: [
      _buildHeader(top, isDark, surfaceColor, textColor, textSecondary, textTertiary),
      _buildSummaryRow(isDark, surfaceColor, textSecondary, textTertiary),
      _buildFilterChips(isDark, surfaceColor, textTertiary),
      const SizedBox(height: 4),
      Expanded(
          child: _buildList(isDark, textColor, textSecondary, textTertiary, dividerColor)),
    ]);
  }

  // ── Header: switches between title row and search bar ────────────────────────

  Widget _buildHeader(double top, bool isDark, Color surfaceColor,
      Color textColor, Color textSecondary, Color textTertiary) {
    return Container(
      color: surfaceColor,
      padding: EdgeInsets.fromLTRB(20, top + 14, 16, 14),
      child: AnimatedCrossFade(
        duration: const Duration(milliseconds: 200),
        crossFadeState:
        _searchActive ? CrossFadeState.showSecond : CrossFadeState.showFirst,
        // ── Normal title row ──────────────────────────────────────────────────
        firstChild: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Vehicle Monitor',
                  style: TextStyle(
                      color: textTertiary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8)),
              const SizedBox(height: 2),
              Text('Alerts',
                  style: TextStyle(
                      color: textColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5)),
            ]),
          ),
          if (_alerts.isNotEmpty) _navBtn(Icons.delete_sweep_outlined, _clearAll, isDark),
          const SizedBox(width: 8),
          _navBtn(Icons.search_rounded, _openSearch, isDark),
        ]),
        // ── Search bar row ────────────────────────────────────────────────────
        secondChild: Row(children: [
          Expanded(
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.1)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: isDark
                        ? Colors.white.withOpacity(0.18)
                        : Colors.grey.shade300),
              ),
              child: Row(children: [
                const SizedBox(width: 10),
                Icon(Icons.search_rounded,
                    size: 18,
                    color: isDark ? Colors.white54 : Colors.black38),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 14),
                    cursorColor: isDark ? Colors.white70 : Colors.black54,
                    decoration: InputDecoration(
                      hintText: 'Search alerts…',
                      hintStyle: TextStyle(
                          color: isDark ? Colors.white38 : Colors.black38,
                          fontSize: 14),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _searchFocus.unfocus(),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchController.clear();
                      _searchFocus.requestFocus();
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(Icons.cancel_rounded,
                          size: 16,
                          color: isDark ? Colors.white38 : Colors.black38),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _closeSearch,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: isDark
                          ? Colors.white.withOpacity(0.1)
                          : Colors.grey.shade300)),
              child: Icon(Icons.close_rounded,
                  color: isDark ? Colors.white70 : Colors.black54, size: 18),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _navBtn(IconData icon, VoidCallback onTap, bool isDark) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.1)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.grey.shade300)),
          child: Icon(icon,
              color: isDark ? Colors.white70 : Colors.black54, size: 18),
        ),
      );

  Widget _buildSummaryRow(bool isDark, Color surfaceColor, Color textSecondary,
      Color textTertiary) {
    return Container(
      color: surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Row(children: [
        _summaryCard(_highCount.toString(), 'Critical', _C.highDot, isDark),
        const SizedBox(width: 8),
        _summaryCard(_medCount.toString(), 'Warning', _C.medDot, isDark),
        const SizedBox(width: 8),
        _summaryCard(_lowCount.toString(), 'Info', _C.lowText, isDark),
      ]),
    );
  }

  Widget _summaryCard(String n, String label, Color accent, bool isDark) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.1)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.grey.shade300)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n,
                style: TextStyle(
                    color: accent,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1)),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(
                    color: isDark
                        ? Colors.white.withOpacity(0.38)
                        : Colors.black38,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5)),
          ]),
        ),
      );

  Widget _buildFilterChips(bool isDark, Color surfaceColor, Color textTertiary) {
    return Container(
      color: surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: SizedBox(
        height: 32,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _filters.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final f = _filters[i];
            final sel = _selectedFilter == f;
            final c = _chipColors(f);
            return GestureDetector(
              onTap: () => setState(() => _selectedFilter = f),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: sel
                      ? c[0]
                      : (isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: sel
                          ? c[1]
                          : (isDark
                          ? Colors.white.withOpacity(0.1)
                          : Colors.grey.shade300)),
                ),
                child: Text(f,
                    style: TextStyle(
                        color: sel ? c[2] : textTertiary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Color> _chipColors(String f) {
    switch (f) {
      case 'High Risk':
        return [_C.highFill, _C.highBorder, _C.highText];
      case 'Medium Risk':
        return [_C.medFill, _C.medBorder, _C.medText];
      case 'Low Risk':
        return [_C.lowFill, _C.lowBorder, _C.lowText];
      default:
        return [Colors.transparent, Colors.transparent, Colors.white];
    }
  }

  Widget _buildList(bool isDark, Color textColor, Color textSecondary,
      Color textTertiary, Color dividerColor) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());

    final results = _filtered;

    if (results.isEmpty) {
      return _buildEmpty(isDark, isSearchEmpty: _searchActive && _searchQuery.isNotEmpty);
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      itemCount: results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) =>
          _buildCard(results[i], isDark, textColor, textSecondary, textTertiary),
    );
  }

  Widget _buildEmpty(bool isDark, {bool isSearchEmpty = false}) =>
      Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.1)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20)),
            child: Icon(
                isSearchEmpty
                    ? Icons.search_off_rounded
                    : Icons.notifications_off_outlined,
                color:
                isDark ? Colors.white.withOpacity(0.38) : Colors.black38,
                size: 30),
          ),
          const SizedBox(height: 16),
          Text(
              isSearchEmpty ? 'No results found' : 'No alerts',
              style: TextStyle(
                  color: isDark ? Colors.white70 : Colors.black87,
                  fontSize: 17,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
              isSearchEmpty
                  ? 'Try a different search term'
                  : 'All sensors operating normally',
              style: TextStyle(
                  color: isDark
                      ? Colors.white.withOpacity(0.4)
                      : Colors.black45,
                  fontSize: 13)),
        ]),
      );

  Widget _buildCard(Alert alert, bool isDark, Color textColor,
      Color textSecondary, Color textTertiary) {
    final t = alert.type;
    return GestureDetector(
      onTap: () {
        if (!alert.isRead) _markRead(alert);
        _showDetail(alert, isDark);
      },
      child: Container(
        decoration: BoxDecoration(
          color: alert.isRead
              ? (isDark ? _C.readFill : Colors.grey.shade50)
              : t.fillColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: alert.isRead
                  ? (isDark ? _C.readBorder : Colors.grey.shade200)
                  : t.borderColor),
        ),
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
                color: alert.isRead
                    ? (isDark ? _C.readIcon : Colors.grey.shade100)
                    : t.iconBg,
                borderRadius: BorderRadius.circular(12)),
            child: Icon(t.icon,
                color: alert.isRead ? textTertiary : t.iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: _searchQuery.isNotEmpty
                      ? _highlightText(alert.title, _searchQuery,
                      baseStyle: TextStyle(
                        color: alert.isRead ? textTertiary : textColor,
                        fontSize: 13.5,
                        fontWeight: alert.isRead
                            ? FontWeight.w500
                            : FontWeight.w700,
                        height: 1.3,
                        letterSpacing: -0.1,
                      ))
                      : Text(alert.title,
                      style: TextStyle(
                        color: alert.isRead ? textTertiary : textColor,
                        fontSize: 13.5,
                        fontWeight: alert.isRead
                            ? FontWeight.w500
                            : FontWeight.w700,
                        height: 1.3,
                        letterSpacing: -0.1,
                      )),
                ),
                const SizedBox(width: 8),
                Row(children: [
                  if (!alert.isRead)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(top: 4, right: 6),
                      decoration: BoxDecoration(
                          color: t.dotColor, shape: BoxShape.circle),
                    ),
                  _badge(t),
                ]),
              ]),
              const SizedBox(height: 5),
              Text(alert.message,
                  style:
                  TextStyle(color: textTertiary, fontSize: 12, height: 1.5),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 10),
              Row(children: [
                _meta(Icons.location_on_outlined, alert.location, textTertiary),
                const SizedBox(width: 14),
                _meta(Icons.access_time_rounded, _timeAgo(alert.timestamp),
                    textTertiary),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _highlightText(String text, String query,
      {required TextStyle baseStyle}) {
    if (query.isEmpty) return Text(text, style: baseStyle);
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final spans = <TextSpan>[];
    int start = 0;
    int idx;
    while ((idx = lowerText.indexOf(lowerQuery, start)) != -1) {
      if (idx > start) {
        spans.add(TextSpan(text: text.substring(start, idx), style: baseStyle));
      }
      spans.add(TextSpan(
        text: text.substring(idx, idx + query.length),
        style: baseStyle.copyWith(
          color: const Color(0xFFFFC04D),
          fontWeight: FontWeight.w800,
          backgroundColor: const Color(0x22FFC04D),
        ),
      ));
      start = idx + query.length;
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start), style: baseStyle));
    }
    return RichText(text: TextSpan(children: spans));
  }

  Widget _badge(AlertType t) {
    switch (t) {
      case AlertType.high:
        return _badgeBox('High', _C.highFill, _C.highBorder, _C.highText);
      case AlertType.medium:
        return _badgeBox('Med', _C.medFill, _C.medBorder, _C.medText);
      case AlertType.low:
        return _badgeBox('Low', _C.lowFill, _C.lowBorder, _C.lowText);
    }
  }

  Widget _badgeBox(String l, Color bg, Color border, Color text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border)),
    child: Text(l,
        style: TextStyle(
            color: text,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4)),
  );

  Widget _meta(IconData icon, String text, Color color) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 11, color: color),
        const SizedBox(width: 4),
        Text(text,
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w500)),
      ]);

  void _showDetail(Alert alert, bool isDark) {
    final t = alert.type;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
            borderRadius:
            const BorderRadius.vertical(top: Radius.circular(24))),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withOpacity(0.25)
                            : Colors.black26,
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                      color: t.iconBg,
                      borderRadius: BorderRadius.circular(14)),
                  child: Icon(t.icon, color: t.iconColor, size: 26)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _badgeBox(t.label, t.fillColor, t.borderColor, t.iconColor),
                      const SizedBox(height: 6),
                      Text(alert.title,
                          style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                              letterSpacing: -0.3)),
                    ]),
              ),
            ]),
            const SizedBox(height: 20),
            Container(
                height: 1,
                color: isDark ? Colors.white12 : Colors.black12),
            const SizedBox(height: 20),
            Text(alert.message,
                style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.black87,
                    fontSize: 15,
                    height: 1.6)),
            const SizedBox(height: 20),
            Row(children: [
              _detailTile(Icons.location_on_outlined, 'Location',
                  alert.location, isDark),
              const SizedBox(width: 10),
              _detailTile(Icons.access_time_rounded, 'Time',
                  DateFormat('MMM d, h:mm a').format(alert.timestamp), isDark),
            ]),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  backgroundColor: t.iconBg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text('Dismiss',
                    style: TextStyle(
                        color: t.iconColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailTile(
      IconData icon, String label, String value, bool isDark) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.1)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.grey.shade300)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon,
                  size: 12,
                  color: isDark
                      ? Colors.white.withOpacity(0.38)
                      : Colors.black38),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      color: isDark
                          ? Colors.white.withOpacity(0.38)
                          : Colors.black38,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3)),
            ]),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.black87,
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ]),
        ),
      );

  String _timeAgo(DateTime dt) {
    final d = DateTime.now().difference(dt);
    if (d.inDays > 7) return DateFormat('MMM d, yyyy').format(dt);
    if (d.inDays > 0) return '${d.inDays}d ago';
    if (d.inHours > 0) return '${d.inHours}h ago';
    if (d.inMinutes > 0) return '${d.inMinutes}m ago';
    return 'Just now';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Models
// ─────────────────────────────────────────────────────────────────────────────

enum AlertType { high, medium, low }

extension AlertTypeX on AlertType {
  Color get fillColor   => [_C.highFill,   _C.medFill,   _C.lowFill  ][index];
  Color get borderColor => [_C.highBorder, _C.medBorder, _C.lowBorder][index];
  Color get iconBg      => [_C.highIcon,   _C.medIcon,   _C.lowIcon  ][index];
  Color get iconColor   => [_C.highText,   _C.medText,   _C.lowText  ][index];
  Color get dotColor    => [_C.highDot,    _C.medDot,    _C.lowText  ][index];
  String get label      => ['High',        'Medium',     'Low'       ][index];
  IconData get icon     => [
    Icons.warning_amber_rounded,
    Icons.info_outline_rounded,
    Icons.check_circle_outline_rounded,
  ][index];
}

class Alert {
  final String id;
  final String title;
  final String message;
  final AlertType type;
  final DateTime timestamp;
  bool isRead;
  final String location;

  Alert({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.timestamp,
    required this.isRead,
    required this.location,
  });
}