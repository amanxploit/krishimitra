import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import '../theme/app_theme.dart';

class SensorDashboardScreen extends StatefulWidget {
  const SensorDashboardScreen({Key? key}) : super(key: key);

  @override
  State<SensorDashboardScreen> createState() => _SensorDashboardScreenState();
}

class _SensorDashboardScreenState extends State<SensorDashboardScreen> {
  List<Map<String, dynamic>> _sensorHistory = [];
  Map<String, dynamic>? _latestData;
  bool _isLoading = true;
  String? _errorMessage;
  Timer? _refreshTimer;

  // Audio player for alert sounds
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _soundAlertsEnabled = true;

  // Chart data points
  List<FlSpot> _soilPoints = [];
  List<FlSpot> _tempPoints = [];
  List<FlSpot> _humidityPoints = [];

  @override
  void initState() {
    super.initState();
    _fetchSensorData();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _startAutoRefresh() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _fetchSensorData();
    });
  }

  /// Play alert sound when critical sensor conditions are detected
  Future<void> _playAlertSound() async {
    if (!_soundAlertsEnabled) return;
    try {
      await _audioPlayer.setUrl(
        'https://actions.google.com/sounds/v1/alarms/beep_short.ogg',
      );
      await _audioPlayer.play();
    } catch (e) {
      // Silently fail if sound can't play
    }
  }

  /// Check if any alert condition is met and play sound
  void _checkAlertConditions(Map<String, dynamic> data) {
    final soil = data['soil_percent'] ?? 50;
    final temp = data['temperature'] ?? 25;
    final humidity = data['humidity'] ?? 50;
    final obstacle = data['obstacle_detected'] ?? false;
    final distance = data['distance_cm'] ?? -1.0;

    bool shouldAlert = false;

    if (soil < 30) shouldAlert = true; // Soil dry
    if (temp > 35) shouldAlert = true; // High temperature
    if (humidity > 85) shouldAlert = true; // High humidity
    if (obstacle) shouldAlert = true; // Object detected
    if (distance >= 0 && distance < 15) shouldAlert = true; // Object close

    if (shouldAlert) {
      _playAlertSound();
    }
  }

  Future<void> _fetchSensorData() async {
    try {
      final response = await http.get(
        Uri.parse('http://192.168.0.108:8000/api/sensor-data/history?limit=20'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          _sensorHistory = data.cast<Map<String, dynamic>>();
          _latestData = _sensorHistory.isNotEmpty ? _sensorHistory.last : null;
          _isLoading = false;
          _errorMessage = null;
          _updateChartData();

          // Play alert sound if conditions warrant
          if (_latestData != null) {
            _checkAlertConditions(_latestData!);
          }
        });
      } else {
        if (_isLoading) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Failed to load sensor data';
          });
        }
      }
    } catch (e) {
      if (_isLoading) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Could not connect to sensor server';
        });
      }
    }
  }

  void _updateChartData() {
    _soilPoints = [];
    _tempPoints = [];
    _humidityPoints = [];

    for (int i = 0; i < _sensorHistory.length; i++) {
      final reading = _sensorHistory[i];
      _soilPoints.add(FlSpot(i.toDouble(), (reading['soil_percent'] ?? 0).toDouble()));
      _tempPoints.add(FlSpot(i.toDouble(), (reading['temperature'] ?? 0).toDouble()));
      _humidityPoints.add(FlSpot(i.toDouble(), (reading['humidity'] ?? 0).toDouble()));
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

  String _getFarmingAdvice(Map<String, dynamic> data) {
    final soil = data['soil_percent'] ?? 50;
    final temp = data['temperature'] ?? 25;
    final humidity = data['humidity'] ?? 50;

    if (soil < 30) {
      return 'Soil is dry - irrigate your field soon';
    } else if (temp > 35) {
      return 'High temperature - spray crops in early morning';
    } else if (humidity > 85) {
      return 'High humidity - watch for fungal diseases';
    } else if (soil >= 30 && soil <= 70 && temp < 35) {
      return 'Field conditions are good for crops';
    }
    return 'Monitor field conditions regularly';
  }

  IconData _getFarmingAdviceIcon(Map<String, dynamic> data) {
    final soil = data['soil_percent'] ?? 50;
    final temp = data['temperature'] ?? 25;
    final humidity = data['humidity'] ?? 50;

    if (soil < 30) return Icons.water_drop;
    if (temp > 35) return Icons.wb_sunny;
    if (humidity > 85) return Icons.bug_report;
    return Icons.check_circle;
  }

  Color _getAdviceColor(Map<String, dynamic> data) {
    final soil = data['soil_percent'] ?? 50;
    final temp = data['temperature'] ?? 25;
    final humidity = data['humidity'] ?? 50;

    if (soil < 30 || temp > 35 || humidity > 85) return AppColors.danger;
    return AppColors.primary;
  }

  Widget _buildChart({
    required String title,
    required List<FlSpot> spots,
    required Color color,
    required String unit,
    required double minY,
    required double maxY,
  }) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.trending_up, color: color, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: (maxY - minY) / 4,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: AppColors.line,
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (value, meta) {
                          if (value.toInt() % 5 == 0) {
                            return Text(
                              '${value.toInt()}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          }
                          return const Text('');
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.toInt().toString(),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        },
                      ),
                    ),
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border.all(color: AppColors.line),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots.isNotEmpty ? spots : [FlSpot(0, 0)],
                      isCurved: true,
                      color: color,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: color.withOpacity(0.15),
                      ),
                    ),
                  ],
                  minY: minY,
                  maxY: maxY,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              spots.isNotEmpty
                  ? 'Current: ${spots.last.y.toStringAsFixed(1)}$unit'
                  : 'No data$unit',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String status,
  }) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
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
            const SizedBox(height: 14),
            Text(
              value,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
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

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      Scaffold(
        backgroundColor: Colors.green[50],
        appBar: AppBar(
          title: const Text('Field Sensor',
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
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _isLoading ? Colors.orange : AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Live',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _fetchSensorData,
                ),
              ],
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

  Widget _buildDashboard() {
    if (_latestData == null) {
      return _buildErrorView();
    }

    final soilPercent = (_latestData!['soil_percent'] ?? 0) as int;
    final temperature = (_latestData!['temperature'] ?? 0.0) as double;
    final humidity = (_latestData!['humidity'] ?? 0.0) as double;
    final obstacleDetected = (_latestData!['obstacle_detected'] ?? false) as bool;
    final distance = (_latestData!['distance_cm'] ?? -1.0) as double;
    final soilStatus = _getSoilStatus(soilPercent);
    final soilColor = _getSoilColor(soilPercent);
    final advice = _getFarmingAdvice(_latestData!);
    final adviceIcon = _getFarmingAdviceIcon(_latestData!);
    final adviceColor = _getAdviceColor(_latestData!);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Card with Farming Advice
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
                          color: adviceColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(adviceIcon, color: adviceColor, size: 28),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Field Sensor Status',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Live • Auto-refresh 5s',
                                  style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Sound toggle switch
                      Switch(
                        value: _soundAlertsEnabled,
                        onChanged: (val) => setState(() => _soundAlertsEnabled = val),
                        activeColor: AppColors.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: adviceColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: adviceColor.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(adviceIcon, color: adviceColor, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            advice,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: adviceColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Stat Cards Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildStatCard(
                  title: 'Soil Moisture',
                  value: '$soilPercent%',
                  subtitle: soilStatus,
                  icon: Icons.water_drop,
                  color: soilColor,
                  status: soilPercent < 30 ? 'DRY' : soilPercent < 70 ? 'GOOD' : 'WET',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  title: 'Temperature',
                  value: '${temperature.round()}°C',
                  subtitle: temperature > 35 ? 'HOT' : 'NORMAL',
                  icon: Icons.thermostat,
                  color: temperature > 35 ? AppColors.warn : AppColors.primary,
                  status: temperature > 35 ? 'ALERT' : 'OK',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildStatCard(
                  title: 'Humidity',
                  value: '${humidity.round()}%',
                  subtitle: humidity > 80 ? 'HIGH' : 'NORMAL',
                  icon: Icons.water_drop_outlined,
                  color: humidity > 80 ? AppColors.warn : AppColors.primary,
                  status: humidity > 80 ? 'WATCH' : 'OK',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  title: 'Distance',
                  value: distance < 0 ? 'N/A' : '${distance.round()} cm',
                  subtitle: distance < 15 && distance >= 0 ? 'CLOSE' : 'CLEAR',
                  icon: Icons.straighten,
                  color: distance < 15 && distance >= 0 ? AppColors.danger : AppColors.primary,
                  status: distance < 15 && distance >= 0 ? 'ALERT' : 'OK',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Charts Section
          const Text(
            'Field Conditions Over Time',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 12),

          _buildChart(
            title: 'Soil Moisture %',
            spots: _soilPoints,
            color: AppColors.primary,
            unit: '%',
            minY: 0,
            maxY: 100,
          ),
          const SizedBox(height: 16),
          _buildChart(
            title: 'Temperature °C',
            spots: _tempPoints,
            color: AppColors.warn,
            unit: '°C',
            minY: 0,
            maxY: 50,
          ),
          const SizedBox(height: 16),
          _buildChart(
            title: 'Humidity %',
            spots: _humidityPoints,
            color: Colors.blue[700]!,
            unit: '%',
            minY: 0,
            maxY: 100,
          ),
          const SizedBox(height: 20),

          // Obstacle Alert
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

          // Soil Status Banner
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
                                ? 'Soil moisture is adequate for crops.'
                                : 'Soil is wet. Good for planting.',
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
}
