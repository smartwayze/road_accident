import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:firebase_database/firebase_database.dart';
import '../utils/theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<PredictionHistory> _predictions = [];
  bool _isLoading = true;
  String _selectedPeriod = 'Week';
  final List<String> _periods = ['Day', 'Week', 'Month'];

  late DatabaseReference _databaseRef;
  final List<StreamSubscription<DatabaseEvent>> _subscriptions = [];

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

  @override
  void initState() {
    super.initState();
    _databaseRef = FirebaseDatabase.instance.ref();
    _setupRealtimePredictionsListener();
  }

  void _setupRealtimePredictionsListener() {
    final predictionsRef = _databaseRef.child('predictions');
    final subscription = predictionsRef.onValue.listen((event) {
      if (event.snapshot.value != null) {
        final Map<String, dynamic> predictionsMap =
        Map<String, dynamic>.from(event.snapshot.value as Map);
        List<PredictionHistory> loadedPredictions = [];
        predictionsMap.forEach((key, value) {
          final data = Map<String, dynamic>.from(value);
          loadedPredictions.add(PredictionHistory(
            id: key,
            timestamp: DateTime.parse(data['timestamp'] ?? data['dateTime']),
            riskScore: (data['riskScore'] ?? data['risk_score'] ?? 0.0).toDouble(),
            riskLevel: data['riskLevel'] ?? _getRiskLevelFromScore(data['riskScore']),
            location: data['location'] ?? 'Unknown',
            factors: List<String>.from(data['factors'] ?? []),
            safePath: data['safePath'] ?? 'No alternative route available',
          ));
        });
        loadedPredictions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        setState(() {
          _predictions = loadedPredictions;
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    }, onError: (error) {
      debugPrint('Error loading predictions: $error');
      setState(() => _isLoading = false);
    });
    _subscriptions.add(subscription);
  }

  String _getRiskLevelFromScore(double score) {
    if (score >= 0.7) return 'High';
    if (score >= 0.4) return 'Medium';
    return 'Low';
  }

  List<PredictionHistory> get _filteredPredictions {
    final now = DateTime.now();
    switch (_selectedPeriod) {
      case 'Day':
        return _predictions.where((p) => p.timestamp.isAfter(now.subtract(const Duration(days: 1)))).toList();
      case 'Week':
        return _predictions.where((p) => p.timestamp.isAfter(now.subtract(const Duration(days: 7)))).toList();
      case 'Month':
        return _predictions;
      default:
        return _predictions;
    }
  }

  double get _averageRisk {
    if (_filteredPredictions.isEmpty) return 0;
    final sum = _filteredPredictions.fold(0.0, (sum, p) => sum + p.riskScore);
    return sum / _filteredPredictions.length;
  }

  int get _highRiskCount => _filteredPredictions.where((p) => p.riskScore >= 0.7).length;
  int get _safeTripCount => _filteredPredictions.where((p) => p.riskScore < 0.4).length;

  @override
  void dispose() {
    for (var sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeNotifier.instance,
      builder: (context, themeMode, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final gradient = isDark ? _darkGradient : _lightGradient;
        final textColor = isDark ? Colors.white : Colors.black87;
        final textSecondary = isDark ? Colors.white70 : Colors.black54;
        final cardBgLight = Colors.white.withOpacity(0.9);
        final cardBgDark = const Color(0xCC1E1E2E);
        final cardBg = isDark ? cardBgDark : cardBgLight;
        final borderColor = isDark ? Colors.white12 : Colors.grey.shade200;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Container(
            decoration: BoxDecoration(gradient: gradient),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              appBar: _buildAppBar(isDark),
              body: _isLoading
                  ? _buildLoadingState(isDark)
                  : RefreshIndicator(
                onRefresh: () async => Future.delayed(const Duration(milliseconds: 500)),
                child: _buildMainContent(isDark, textColor, textSecondary, cardBg, borderColor),
              ),
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(bool isDark) {
    return AppBar(
      title: const Text(
        'Risk History',
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 24,
          letterSpacing: -0.5,
        ),
      ),
      titleTextStyle: TextStyle(color: isDark ? Colors.white : Colors.black87, fontSize: 24, fontWeight: FontWeight.w600),
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black87),
      centerTitle: false,
    );
  }

  Widget _buildLoadingState(bool isDark) {
    return Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(isDark ? Colors.white : Colors.blue.shade700),
        strokeWidth: 3,
      ),
    );
  }

  Widget _buildMainContent(bool isDark, Color textColor, Color textSecondary, Color cardBg, Color borderColor) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          const SizedBox(height: 8),
          _buildPeriodSelector(isDark),
          const SizedBox(height: 24),
          if (_filteredPredictions.isNotEmpty) ...[
            _buildStatsGrid(isDark),
            const SizedBox(height: 24),
          ],
          _buildHistoryList(isDark, textColor, textSecondary, cardBg, borderColor),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildPeriodSelector(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.15) : Colors.black.withOpacity(0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.2) : Colors.grey.shade300, width: 1),
      ),
      child: Row(
        children: _periods.map((period) {
          final isSelected = _selectedPeriod == period;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedPeriod = period),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? (isDark ? Colors.white : Colors.white) : Colors.transparent,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: isSelected && !isDark
                      ? [BoxShadow(color: Colors.grey.shade300, blurRadius: 8, offset: const Offset(0, 2))]
                      : null,
                ),
                child: Center(
                  child: Text(
                    period,
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected ? (isDark ? Colors.deepPurple.shade900 : Colors.blue.shade900) : (isDark ? Colors.white : Colors.black87),
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // Responsive stats grid – prevents overflow on small screens
  Widget _buildStatsGrid(bool isDark) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrow = screenWidth < 360;

    return Row(
      children: [
        Expanded(child: _buildStatCard('Average Risk', '${(_averageRisk * 100).toInt()}%', _getRiskColor(_averageRisk), Icons.trending_up, isDark, isNarrow)),
        const SizedBox(width: 8),
        Expanded(child: _buildStatCard('High Risk', '$_highRiskCount', Colors.orange, Icons.warning_rounded, isDark, isNarrow)),
        const SizedBox(width: 8),
        Expanded(child: _buildStatCard('Safe Trips', '$_safeTripCount', Colors.green, Icons.shield_rounded, isDark, isNarrow)),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, Color color, IconData icon, bool isDark, bool isNarrow) {
    final iconSize = isNarrow ? 18.0 : 24.0;
    final valueFontSize = isNarrow ? 18.0 : 24.0;
    final titleFontSize = isNarrow ? 9.0 : 11.0;
    final padding = isNarrow ? 6.0 : 10.0;
    final verticalSpacing = isNarrow ? 4.0 : 6.0;

    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [Colors.white.withOpacity(0.2), Colors.white.withOpacity(0.08)]
              : [Colors.white, Colors.grey.shade50],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.2) : Colors.grey.shade300, width: 1),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(isDark ? 0.1 : 0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(isNarrow ? 5 : 7),
            decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: iconSize),
          ),
          SizedBox(height: verticalSpacing),
          Text(
            value,
            style: TextStyle(fontSize: valueFontSize, fontWeight: FontWeight.bold, color: color, height: 1),
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(fontSize: titleFontSize, fontWeight: FontWeight.w600, color: isDark ? Colors.white.withOpacity(0.9) : Colors.black87),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList(bool isDark, Color textColor, Color textSecondary, Color cardBg, Color borderColor) {
    if (_filteredPredictions.isEmpty) {
      return _buildEmptyState(isDark);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text('Recent Predictions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: isDark ? Colors.white.withOpacity(0.9) : Colors.black87)),
        ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _filteredPredictions.length,
          itemBuilder: (context, index) {
            final prediction = _filteredPredictions[index];
            return TweenAnimationBuilder(
              tween: Tween<double>(begin: 0, end: 1),
              duration: Duration(milliseconds: 300 + (index * 50)),
              builder: (context, value, child) => Opacity(opacity: value, child: Transform.translate(offset: Offset(0, 20 * (1 - value)), child: child)),
              child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _buildHistoryCard(prediction, isDark)),
            );
          },
        ),
      ],
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [
          (isDark ? Colors.white : Colors.grey).withOpacity(0.1),
          (isDark ? Colors.white : Colors.grey).withOpacity(0.05)
        ]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: (isDark ? Colors.white : Colors.grey).withOpacity(0.2), width: 1),
      ),
      child: Column(
        children: [
          Icon(Icons.history_edu, size: 80, color: (isDark ? Colors.white : Colors.grey).withOpacity(0.4)),
          const SizedBox(height: 16),
          Text('No History Yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: isDark ? Colors.white.withOpacity(0.8) : Colors.black87)),
          const SizedBox(height: 8),
          Text('Your prediction history will appear here', style: TextStyle(fontSize: 14, color: isDark ? Colors.white.withOpacity(0.6) : Colors.black54), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(PredictionHistory prediction, bool isDark) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrow = screenWidth < 360;
    final padding = isNarrow ? 12.0 : 16.0;
    final iconSize = isNarrow ? 36.0 : 48.0;
    final titleFontSize = isNarrow ? 14.0 : 16.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showPredictionDetails(prediction, isDark),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [Colors.white.withOpacity(0.15), Colors.white.withOpacity(0.08)]
                  : [Colors.white, Colors.grey.shade50],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isDark ? Colors.white.withOpacity(0.2) : Colors.grey.shade300, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: iconSize,
                    height: iconSize,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [_getRiskColor(prediction.riskScore), _getRiskColor(prediction.riskScore).withOpacity(0.5)]),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(_getRiskIcon(prediction.riskScore), color: Colors.white, size: iconSize * 0.5),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          prediction.location,
                          style: TextStyle(fontSize: titleFontSize, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.access_time, size: 10, color: isDark ? Colors.white.withOpacity(0.6) : Colors.black54),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                DateFormat('MMM dd, yyyy • hh:mm a').format(prediction.timestamp),
                                style: TextStyle(fontSize: 10, color: isDark ? Colors.white.withOpacity(0.7) : Colors.black54),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getRiskColor(prediction.riskScore).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _getRiskColor(prediction.riskScore).withOpacity(0.3), width: 1),
                    ),
                    child: Text(
                      prediction.riskLevel,
                      style: TextStyle(color: _getRiskColor(prediction.riskScore), fontWeight: FontWeight.w700, fontSize: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (prediction.factors.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: prediction.factors.take(2).map((factor) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: (isDark ? Colors.white : Colors.black).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.warning_amber_rounded, size: 10, color: Colors.orange.shade300),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          factor,
                          style: TextStyle(fontSize: 10, color: isDark ? Colors.white.withOpacity(0.9) : Colors.black87),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ]),
                  )).toList(),
                ),
                if (prediction.factors.length > 2)
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text('+${prediction.factors.length - 2} more', style: TextStyle(fontSize: 9, color: isDark ? Colors.white.withOpacity(0.5) : Colors.black54))),
              ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade700.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade300.withOpacity(0.3), width: 1),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.route_outlined, size: 14, color: Colors.white70),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        prediction.safePath,
                        style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black87),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPredictionDetails(PredictionHistory prediction, bool isDark) {
    final isNarrow = MediaQuery.of(context).size.width < 400;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            gradient: isDark ? _darkGradient : _lightGradient,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            children: [
              Container(margin: const EdgeInsets.only(top: 12), width: 60, height: 4, decoration: BoxDecoration(color: (isDark ? Colors.white : Colors.black).withOpacity(0.3), borderRadius: BorderRadius.circular(2))),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  prediction.location,
                                  style: TextStyle(fontSize: isNarrow ? 20 : 24, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  DateFormat('EEEE, MMMM d, yyyy').format(prediction.timestamp),
                                  style: TextStyle(fontSize: isNarrow ? 12 : 14, color: isDark ? Colors.white.withOpacity(0.7) : Colors.black54),
                                ),
                                Text(
                                  DateFormat('hh:mm a').format(prediction.timestamp),
                                  style: TextStyle(fontSize: isNarrow ? 12 : 14, color: isDark ? Colors.white.withOpacity(0.7) : Colors.black54),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _getRiskColor(prediction.riskScore).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: _getRiskColor(prediction.riskScore).withOpacity(0.3), width: 1),
                            ),
                            child: Text(
                              prediction.riskLevel,
                              style: TextStyle(color: _getRiskColor(prediction.riskScore), fontWeight: FontWeight.bold, fontSize: isNarrow ? 14 : 16),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Divider(color: (isDark ? Colors.white : Colors.black).withOpacity(0.2), height: 1),
                      const SizedBox(height: 20),
                      const Text('Risk Score', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: LinearProgressIndicator(value: prediction.riskScore, backgroundColor: (isDark ? Colors.white : Colors.black).withOpacity(0.2), color: _getRiskColor(prediction.riskScore), minHeight: 8, borderRadius: BorderRadius.circular(5))),
                          const SizedBox(width: 10),
                          Text('${(prediction.riskScore * 100).toInt()}%', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _getRiskColor(prediction.riskScore))),
                        ],
                      ),
                      if (prediction.factors.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        const Text('Risk Factors', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                        const SizedBox(height: 10),
                        ...prediction.factors.map((factor) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: (isDark ? Colors.white : Colors.black).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                            child: Row(children: [
                              Icon(Icons.warning, size: 18, color: Colors.orange.shade300),
                              const SizedBox(width: 10),
                              Expanded(child: Text(factor, style: TextStyle(color: isDark ? Colors.white70 : Colors.black87, fontSize: 13))),
                            ]),
                          ),
                        )),
                      ],
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [Colors.green.shade800.withOpacity(0.3), Colors.green.shade900.withOpacity(0.2)]),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.green.shade300.withOpacity(0.3), width: 1),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.route, color: Colors.green.shade300, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Recommended Safe Path', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13)),
                                  const SizedBox(height: 4),
                                  Text(prediction.safePath, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            foregroundColor: isDark ? Colors.white : Colors.black87,
                            backgroundColor: (isDark ? Colors.white : Colors.black).withOpacity(0.2),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: const Text('Close', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getRiskColor(double score) {
    if (score >= 0.7) return Colors.red;
    if (score >= 0.4) return Colors.orange;
    return Colors.green;
  }

  IconData _getRiskIcon(double score) {
    if (score >= 0.7) return Icons.warning_rounded;
    if (score >= 0.4) return Icons.info_outline;
    return Icons.check_circle_rounded;
  }
}

class PredictionHistory {
  final String id;
  final DateTime timestamp;
  final double riskScore;
  final String riskLevel;
  final String location;
  final List<String> factors;
  final String safePath;

  PredictionHistory({
    required this.id,
    required this.timestamp,
    required this.riskScore,
    required this.riskLevel,
    required this.location,
    required this.factors,
    required this.safePath,
  });
}