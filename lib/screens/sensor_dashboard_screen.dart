import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import '../theme/app_theme.dart';

// ───────────────────────── settings ─────────────────────────

/// Address of your sensor server (same Wi-Fi as the phone).
const String _kSensorBaseUrl = 'http://10.36.192.183:8000';
const Duration _kRefreshEvery = Duration(seconds: 5);
const int _kHistoryCount = 20;

const double _kSoilDry = 30;
const double _kSoilWet = 70;
const double _kTempHigh = 35;
const double _kTempLow = 10;
const double _kHumidityHigh = 85;
const double _kObjectClose = 15;

const String _kAlertSoundUrl =
    'https://actions.google.com/sounds/v1/alarms/beep_short.ogg';

Color _tint(Color c, double opacity) => c.withAlpha((opacity * 255).round());

double? _toDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

// ───────────────────────── data ─────────────────────────

class _Reading {
  final double? soil;
  final double? temp;
  final double? humidity;
  final double? distance;
  final bool obstacle;

  const _Reading({
    this.soil,
    this.temp,
    this.humidity,
    this.distance,
    this.obstacle = false,
  });

  factory _Reading.fromJson(Map<String, dynamic> j) {
    final o = j['obstacle_detected'];
    return _Reading(
      soil: _toDouble(j['soil_percent']),
      temp: _toDouble(j['temperature']),
      humidity: _toDouble(j['humidity']),
      distance: _toDouble(j['distance_cm']),
      obstacle: o == true || o == 1,
    );
  }

  bool get hasDistance => distance != null && distance! >= 0;
  bool get objectClose => hasDistance && distance! < _kObjectClose;
}

class _Alert {
  final String id;
  final IconData icon;
  final String text;
  final Color color;
  _Alert(this.id, this.icon, this.text, this.color);
}

List<_Alert> _alertsFor(_Reading r) {
  final out = <_Alert>[];
  final soil = r.soil;
  final temp = r.temp;
  final hum = r.humidity;

  if (soil != null && soil < _kSoilDry) {
    out.add(_Alert('dry', Icons.water_drop_rounded,
        'Soil is dry – irrigate your field soon', AppColors.danger));
  }
  if (temp != null && temp > _kTempHigh) {
    out.add(_Alert('hot', Icons.wb_sunny_rounded,
        'High temperature – spray crops in the early morning', AppColors.warn));
  }
  if (hum != null && hum > _kHumidityHigh) {
    out.add(_Alert('humid', Icons.bug_report_rounded,
        'High humidity – watch for fungal diseases', AppColors.warn));
  }
  if (r.obstacle || r.objectClose) {
    out.add(_Alert('object', Icons.warning_amber_rounded,
        'Something is near the sensor', AppColors.danger));
  }
  return out;
}

enum _Metric { soil, temp, humidity }

// ───────────────────────── screen ─────────────────────────

class SensorDashboardScreen extends StatefulWidget {
  const SensorDashboardScreen({Key? key}) : super(key: key);

  @override
  State<SensorDashboardScreen> createState() => _SensorDashboardScreenState();
}

class _SensorDashboardScreenState extends State<SensorDashboardScreen>
    with WidgetsBindingObserver {
  List<_Reading> _history = [];
  _Reading? _latest;
  DateTime? _updated;

  bool _loading = true;
  bool _fetching = false;
  int _failures = 0;
  String? _error;

  Timer? _timer;
  final AudioPlayer _player = AudioPlayer();
  bool _sound = true;
  String _lastAlertKey = '';

  _Metric _metric = _Metric.soil;

  Uri get _uri => Uri.parse(
      '$_kSensorBaseUrl/api/sensor-data/history?limit=$_kHistoryCount');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetch();
    _startTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
      _fetch();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_kRefreshEvery, (_) => _fetch());
  }

  Future<void> _fetch() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final res = await http.get(_uri).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) {
        throw Exception('Server replied ${res.statusCode}');
      }
      final decoded = json.decode(res.body);
      if (decoded is! List) throw const FormatException('Unexpected data');

      final list = decoded
          .whereType<Map>()
          .map((m) => _Reading.fromJson(Map<String, dynamic>.from(m)))
          .toList();

      if (!mounted) return;
      setState(() {
        _history = list;
        _latest = list.isEmpty ? null : list.last;
        _updated = DateTime.now();
        _loading = false;
        _failures = 0;
        _error = null;
      });
      if (_latest != null) _maybeAlert(_alertsFor(_latest!));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _failures++;
        _loading = false;
        if (_latest == null) {
          _error = e is TimeoutException
              ? 'The sensor server took too long to respond.'
              : 'Could not connect to the sensor server.';
        }
      });
    } finally {
      _fetching = false;
    }
  }

  void _maybeAlert(List<_Alert> alerts) {
    final key = alerts.map((a) => a.id).join(',');
    final isNew = key.isNotEmpty && key != _lastAlertKey;
    _lastAlertKey = key;
    if (isNew && _sound) _playAlert();
  }

  Future<void> _playAlert() async {
    HapticFeedback.heavyImpact();
    try {
      await _player.setUrl(_kAlertSoundUrl);
      await _player.play();
    } catch (_) {
      SystemSound.play(SystemSoundType.alert);
    }
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      Scaffold(
        appBar: AppBar(
          title: const Text('Field sensors'),
          actions: [
            IconButton(
              tooltip: _sound ? 'Mute alerts' : 'Unmute alerts',
              icon: Icon(_sound
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded),
              onPressed: () => setState(() => _sound = !_sound),
            ),
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _fetch,
            ),
          ],
        ),
        body: _body(),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 16),
            Text('Connecting to sensors…',
                style: TextStyle(color: AppColors.muted)),
          ],
        ),
      );
    }

    final r = _latest;
    if (r == null) {
      final host = Uri.parse(_kSensorBaseUrl).host;
      return _Message(
        icon: _error != null
            ? Icons.sensors_off_rounded
            : Icons.sensors_rounded,
        color: _error != null ? AppColors.danger : AppColors.muted,
        title: _error != null ? 'Sensors unavailable' : 'No readings yet',
        message: _error != null
            ? '$_error\n\nMake sure your phone is on the same Wi-Fi as the sensor server ($host) and that the server is running.'
            : 'The sensor server has not sent any readings yet.',
        onRetry: _fetch,
      );
    }

    final alerts = _alertsFor(r);
    final offline = _failures >= 2;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _fetch,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (offline) ...[
            _OfflineBanner(updated: _updated),
            const SizedBox(height: 12),
          ],
          _hero(alerts, offline),
          const SizedBox(height: 18),
          _sectionTitle('Live readings'),
          const SizedBox(height: 10),
          _pair(_soilCard(r), _tempCard(r)),
          const SizedBox(height: 12),
          _pair(_humidityCard(r), _distanceCard(r)),
          const SizedBox(height: 22),
          _sectionTitle('Trends'),
          const SizedBox(height: 10),
          _trends(),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t) => Text(
        t,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
      );

  Widget _pair(Widget a, Widget b) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: a),
            const SizedBox(width: 12),
            Expanded(child: b),
          ],
        ),
      );

  // ───────────────────────── hero ─────────────────────────

  Widget _hero(List<_Alert> alerts, bool offline) {
    final Color color;
    final IconData icon;
    final String title;

    if (offline) {
      color = AppColors.muted;
      icon = Icons.cloud_off_rounded;
      title = 'Showing last reading';
    } else if (alerts.isEmpty) {
      color = AppColors.primary;
      icon = Icons.check_circle_rounded;
      title = 'All good';
    } else {
      color = alerts.any((a) => a.color == AppColors.danger)
          ? AppColors.danger
          : AppColors.warn;
      icon = Icons.error_rounded;
      title = alerts.length == 1
          ? '1 thing needs attention'
          : '${alerts.length} things need attention';
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _tint(color, 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _tint(color, 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _tint(color, 0.18),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: offline ? AppColors.muted : AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _AgoText(
                          time: _updated,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (alerts.isEmpty)
            Text(
              'Field conditions are good for crops.',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            )
          else
            for (final a in alerts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(a.icon, size: 19, color: a.color),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        a.text,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  // ───────────────────────── metric cards ─────────────────────────

  String _fmt(double? v, String suffix) =>
      v == null ? '—' : '${v.round()}$suffix';

  Widget _soilCard(_Reading r) {
    final s = r.soil;
    Color c = AppColors.muted;
    String status = 'No data';
    if (s != null) {
      if (s < _kSoilDry) {
        c = AppColors.danger;
        status = 'Dry';
      } else if (s <= _kSoilWet) {
        c = AppColors.primary;
        status = 'Good';
      } else {
        c = Colors.blue.shade700;
        status = 'Wet';
      }
    }
    return _MetricCard(
      icon: Icons.water_drop_rounded,
      label: 'Soil moisture',
      value: _fmt(s, '%'),
      status: status,
      color: c,
      progress: s == null ? null : (s / 100).clamp(0.0, 1.0),
    );
  }

  Widget _tempCard(_Reading r) {
    final t = r.temp;
    Color c = AppColors.muted;
    String status = 'No data';
    if (t != null) {
      if (t > _kTempHigh) {
        c = AppColors.warn;
        status = 'Hot';
      } else if (t < _kTempLow) {
        c = Colors.blue.shade700;
        status = 'Cold';
      } else {
        c = AppColors.primary;
        status = 'Normal';
      }
    }
    return _MetricCard(
      icon: Icons.thermostat_rounded,
      label: 'Temperature',
      value: _fmt(t, '°C'),
      status: status,
      color: c,
    );
  }

  Widget _humidityCard(_Reading r) {
    final h = r.humidity;
    Color c = AppColors.muted;
    String status = 'No data';
    if (h != null) {
      if (h > _kHumidityHigh) {
        c = AppColors.warn;
        status = 'High';
      } else {
        c = AppColors.primary;
        status = 'Normal';
      }
    }
    return _MetricCard(
      icon: Icons.cloud_rounded,
      label: 'Humidity',
      value: _fmt(h, '%'),
      status: status,
      color: c,
      progress: h == null ? null : (h / 100).clamp(0.0, 1.0),
    );
  }

  Widget _distanceCard(_Reading r) {
    Color c = AppColors.primary;
    String status = 'Clear';
    if (r.obstacle || r.objectClose) {
      c = AppColors.danger;
      status = 'Object near';
    } else if (!r.hasDistance) {
      c = AppColors.muted;
      status = 'No data';
    }
    return _MetricCard(
      icon: Icons.straighten_rounded,
      label: 'Distance',
      value: r.hasDistance ? '${r.distance!.round()} cm' : 'N/A',
      status: status,
      color: c,
    );
  }

  // ───────────────────────── trends ─────────────────────────

  List<double?> _series(_Metric m) {
    return _history.map((r) {
      switch (m) {
        case _Metric.soil:
          return r.soil;
        case _Metric.temp:
          return r.temp;
        case _Metric.humidity:
          return r.humidity;
      }
    }).toList();
  }

  Widget _trends() {
    final Color color;
    final String unit;
    final bool fixedRange;
    switch (_metric) {
      case _Metric.soil:
        color = AppColors.primary;
        unit = '%';
        fixedRange = true;
        break;
      case _Metric.temp:
        color = AppColors.warn;
        unit = '°C';
        fixedRange = false;
        break;
      case _Metric.humidity:
        color = Colors.blue.shade700;
        unit = '%';
        fixedRange = true;
        break;
    }

    Widget chip(_Metric m, String label, IconData icon) {
      final sel = _metric == m;
      return ChoiceChip(
        avatar: Icon(icon, size: 17, color: sel ? AppColors.primary : AppColors.muted),
        label: Text(label),
        selected: sel,
        showCheckmark: false,
        onSelected: (_) => setState(() => _metric = m),
        selectedColor: _tint(AppColors.primary, 0.16),
        labelStyle: TextStyle(
          color: AppColors.ink,
          fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
        ),
        side: BorderSide(color: sel ? AppColors.primary : AppColors.line),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            chip(_Metric.soil, 'Soil', Icons.water_drop_rounded),
            chip(_Metric.temp, 'Temperature', Icons.thermostat_rounded),
            chip(_Metric.humidity, 'Humidity', Icons.cloud_rounded),
          ],
        ),
        const SizedBox(height: 12),
        _TrendPanel(
          values: _series(_metric),
          color: color,
          unit: unit,
          fixedRange: fixedRange,
        ),
      ],
    );
  }
}

// ───────────────────────── widgets ─────────────────────────

class _Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Panel({required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: child,
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String status;
  final Color color;
  final double? progress;

  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.status,
    required this.color,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _tint(color, 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 23),
              ),
              const Spacer(),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: _tint(color, 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                color: color,
                backgroundColor: _tint(color, 0.15),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrendPanel extends StatelessWidget {
  final List<double?> values;
  final Color color;
  final String unit;
  final bool fixedRange;

  const _TrendPanel({
    required this.values,
    required this.color,
    required this.unit,
    required this.fixedRange,
  });

  @override
  Widget build(BuildContext context) {
    final spots = <FlSpot>[];
    final nums = <double>[];
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v != null) {
        spots.add(FlSpot(i.toDouble(), v));
        nums.add(v);
      }
    }

    if (nums.isEmpty) {
      return _Panel(
        child: SizedBox(
          height: 120,
          child: Center(
            child: Text('No data yet',
                style: TextStyle(color: AppColors.muted)),
          ),
        ),
      );
    }

    final minV = nums.reduce((a, b) => a < b ? a : b);
    final maxV = nums.reduce((a, b) => a > b ? a : b);
    final avg = nums.reduce((a, b) => a + b) / nums.length;

    double minY = 0;
    double maxY = 100;
    if (!fixedRange) {
      minY = (minV - 4).floorToDouble();
      maxY = (maxV + 4).ceilToDouble();
      if (maxY - minY < 10) maxY = minY + 10;
    }

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 190,
            child: LineChart(
              LineChartData(
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: (maxY - minY) / 4,
                  getDrawingHorizontalLine: (value) =>
                      FlLine(color: AppColors.line, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      interval: (maxY - minY) / 4,
                      getTitlesWidget: (value, meta) => Text(
                        value.toInt().toString(),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: color,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(show: spots.length < 3),
                    belowBarData: BarAreaData(
                      show: true,
                      color: _tint(color, 0.14),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Last ${values.length} readings  •  oldest → newest',
              style: TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Stat(label: 'Min', value: '${minV.toStringAsFixed(1)}$unit'),
              _Stat(label: 'Average', value: '${avg.toStringAsFixed(1)}$unit'),
              _Stat(label: 'Max', value: '${maxV.toStringAsFixed(1)}$unit'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  final DateTime? updated;
  const _OfflineBanner({required this.updated});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _tint(AppColors.warn, 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _tint(AppColors.warn, 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: AppColors.warn, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Can\'t reach the sensors. Retrying automatically…',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final VoidCallback onRetry;

  const _Message({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: _tint(color, 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: color),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Updated 12s ago" label that ticks on its own, so the whole
/// dashboard doesn't rebuild every second.
class _AgoText extends StatefulWidget {
  final DateTime? time;
  final TextStyle style;
  const _AgoText({required this.time, required this.style});

  @override
  State<_AgoText> createState() => _AgoTextState();
}

class _AgoTextState extends State<_AgoText> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.time;
    String label = 'Waiting for data';
    if (t != null) {
      final s = DateTime.now().difference(t).inSeconds;
      if (s < 5) {
        label = 'Updated just now';
      } else if (s < 60) {
        label = 'Updated ${s}s ago';
      } else {
        label = 'Updated ${s ~/ 60} min ago';
      }
    }
    return Text(label, style: widget.style);
  }
}