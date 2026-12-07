import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../theme/app_theme.dart';

class SensorDashboardScreen extends StatefulWidget {
  const SensorDashboardScreen({Key? key}) : super(key: key);

  @override
  State<SensorDashboardScreen> createState() => _SensorDashboardScreenState();
}

class _SensorDashboardScreenState extends State<SensorDashboardScreen> {
  Map<String, dynamic>? _latestData;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchSensorData();
  }

  Future<void> _fetchSensorData() async {
    try {
      final response = await http.get(
        Uri.parse('http://192.168.0.108:8000/api/sensor-data/latest'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        setState(() {
          _latestData = json.decode(response.body);
          _isLoading = false;
          _errorMessage = null;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load sensor data';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not connect to sensor server';
      });
    }
  }

  String _getSoilStatus(int percent) {
    if (percent < 30) return 'DRY';
    if (percent < 70) return 'MODERATE';
    return 'WET';
  }

  Color _getSoilColor(int percent) {
    if (percent < 30) return AppColors.danger;
    if (percent < 70) return AppColors.warn;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      Scaffold(
        backgroundColor: Colors.green[50],
        appBar: AppBar(
          title: const Text('Sensor Dashboard',
              style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _fetchSensorData,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : _errorMessage != null
                ? _buildErrorView()
                : _buildDashboard(),
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.sensors_off, size: 64, color: AppColors.danger),
          const SizedBox(height: 16),
          Text(
            'Sensor Data Unavailable',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.danger),
          ),
          const SizedBox(height: 8),
          Text(_errorMessage!, style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _fetchSensorData,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    final soilPercent = _latestData!['soil_percent'] ?? 0;
    final temperature = _latestData!['temperature'] ?? 0.0;
    final humidity = _latestData!['humidity'] ?? 0.0;
    final obstacleDetected = _latestData!['obstacle_detected'] ?? false;
    final distance = _latestData!['distance_cm'] ?? -1.0;
    final soilStatus = _getSoilStatus(soilPercent);
    final soilColor = _getSoilColor(soilPercent);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.sensors, color: AppColors.primary, size: 30),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Field Sensor Status',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
                            const SizedBox(height: 4),
                            Text('Last updated: ${_latestData!['timestamp'] ?? 'Just now'}',
                                style: TextStyle(fontSize: 13, color: AppColors.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _sensorCard(
                title: 'Soil Moisture',
                value: '$soilPercent%',
                subtitle: soilStatus,
                icon: Icons.water_drop,
                color: soilColor,
                status: soilPercent < 30 ? 'Needs Water' : 'OK',
              ),
              _sensorCard(
                title: 'Temperature',
                value: '${temperature.round()}°C',
                subtitle: temperature > 35 ? 'Hot' : 'Normal',
                icon: Icons.thermostat,
                color: temperature > 35 ? AppColors.warn : AppColors.primary,
                status: temperature > 35 ? 'Heat Alert' : 'OK',
              ),
              _sensorCard(
                title: 'Humidity',
                value: '${humidity.round()}%',
                subtitle: humidity > 80 ? 'High' : 'Normal',
                icon: Icons.water_drop_outlined,
                color: humidity > 80 ? AppColors.warn : AppColors.primary,
                status: humidity > 80 ? 'Humid' : 'OK',
              ),
              _sensorCard(
                title: 'Distance',
                value: distance < 0 ? 'N/A' : '${distance.round()} cm',
                subtitle: distance < 15 && distance >= 0 ? 'Close' : 'Clear',
                icon: Icons.straighten,
                color: distance < 15 && distance >= 0 ? AppColors.danger : AppColors.primary,
                status: distance < 15 && distance >= 0 ? 'Alert' : 'OK',
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (obstacleDetected) ...[
            Card(
              color: Colors.red[50],
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.warning, color: AppColors.danger, size: 32),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Object Detected!',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.danger)),
                          const SizedBox(height: 4),
                          Text('Something is near the sensor field.',
                              style: TextStyle(color: Colors.red[700])),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: soilColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: soilColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(
                  soilPercent < 30 ? Icons.landscape : Icons.eco,
                  color: soilColor,
                  size: 32,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Soil Status: $soilStatus',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: soilColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        soilPercent < 30
                            ? 'Soil is dry. Consider irrigation.'
                            : soilPercent < 70
                                ? 'Soil moisture is adequate.'
                                : 'Soil is wet. Good for crops.',
                        style: TextStyle(fontSize: 14, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _sensorCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String status,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 28),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.muted),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
