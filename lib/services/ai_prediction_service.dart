import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

class AIPredictionService {
  // Load and run TensorFlow Lite model
  Future<Map<String, dynamic>> predictRisk(Map<String, dynamic> sensorData) async {
    // In production, load your .tflite model
    // final interpreter = await Interpreter.fromAsset('assets/models/road_accident_model_quantized.tflite');
    
    // Extract features from sensor data
    final features = _extractFeatures(sensorData);
    
    // Run inference (simulated for now)
    final riskScore = _calculateRiskScore(features);
    
    // Explain prediction (XAI)
    final explanation = _generateExplanation(features, riskScore);
    
    return {
      'riskScore': riskScore,
      'riskLevel': _getRiskLevel(riskScore),
      'riskColor': _getRiskColor(riskScore),
      'explanation': explanation,
      'confidence': _calculateConfidence(features),
    };
  }

  List<double> _extractFeatures(Map<String, dynamic> data) {
    return [
      data['temperature']?.toDouble() ?? 26.7,
      data['pressure']?.toDouble() ?? 946.4,
      data['altitude']?.toDouble() ?? 572.1,
      data['distance']?.toDouble() ?? 122.0,
      data['is_raining'] == true ? 1.0 : 0.0,
      data['polluted'] == true ? 1.0 : 0.0,
    ];
  }

  double _calculateRiskScore(List<double> features) {
    // Simplified risk calculation
    // In production, use your trained model
    double risk = 0.0;
    
    // Temperature effect (optimal: 20-25°C)
    if (features[0] < 0 || features[0] > 40) risk += 0.3;
    else if (features[0] < 10 || features[0] > 35) risk += 0.15;
    
    // Pressure effect (low pressure = bad weather)
    if (features[1] < 1000) risk += 0.2;
    
    // Rain effect
    if (features[4] == 1) risk += 0.35;
    
    // Pollution effect
    if (features[5] == 1) risk += 0.15;
    
    return min(risk, 1.0);
  }

  String _getRiskLevel(double score) {
    if (score >= 0.7) return 'Critical';
    if (score >= 0.5) return 'High';
    if (score >= 0.3) return 'Medium';
    return 'Low';
  }

  Color _getRiskColor(double score) {
    if (score >= 0.7) return Colors.red;
    if (score >= 0.5) return Colors.orange;
    if (score >= 0.3) return Colors.yellow;
    return Colors.green;
  }

  String _generateExplanation(List<double> features, double riskScore) {
    List<String> factors = [];
    
    if (features[4] == 1) factors.add('rainy conditions');
    if (features[5] == 1) factors.add('high pollution');
    if (features[0] < 10) factors.add('low temperature');
    if (features[0] > 35) factors.add('high temperature');
    if (features[1] < 1000) factors.add('low atmospheric pressure');
    
    if (factors.isEmpty) {
      return 'Current conditions are favorable for safe driving';
    } else {
      return 'High risk detected due to: ${factors.join(", ")}';
    }
  }

  double _calculateConfidence(List<double> features) {
    // Calculate prediction confidence based on feature completeness
    double confidence = 0.85; // Base confidence
    if (features[4] == 1) confidence -= 0.05;
    if (features[5] == 1) confidence -= 0.05;
    return confidence;
  }
}