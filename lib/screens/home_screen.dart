import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/farming_tips_service.dart';
import '../services/field_context_service.dart';
import '../services/market_price_service.dart';
import '../theme/app_theme.dart';
import 'farming_tips_screen.dart';
import 'market_price_screen.dart';
import 'plant_diagnosis_screen.dart';
import 'sensor_dashboard_screen.dart';
import 'video_call_screen.dart';

/// White with a given opacity (0..1), without using deprecated APIs.
Color _white(double opacity) =>
    Colors.white.withAlpha((opacity * 255).round());

// ═══════════════════════════ Shell ═══════════════════════════

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  final Set<int> _visited = {0};

  void _go(int i) {
    if (i == _index) return;
    setState(() {
      _index = i;
      _visited.add(i);
    });
  }

  // Tabs are built the first time they are opened, then kept alive.
  Widget _page(int i) {
    if (!_visited.contains(i)) return const SizedBox.shrink();
    switch (i) {
      case 0:
        return _HomeTab(onNavigate: _go);
      case 1:
        return const PlantDiagnosisScreen();
      case 2:
        return const MarketPriceScreen();
      case 3:
        return const FarmingTipsScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _go(0);
        },
        child: Scaffold(
          body: IndexedStack(
            index: _index,
            children: List.generate(4, _page),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _go,
            height: 68,
            indicatorColor: AppColors.tint,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon:
                    Icon(Icons.home_rounded, color: AppColors.primary),
                label: 'Home',
              ),
              NavigationDestination(
                icon: const Icon(Icons.photo_camera_outlined),
                selectedIcon: Icon(Icons.photo_camera_rounded,
                    color: AppColors.primary),
                label: 'Check crop',
              ),
              NavigationDestination(
                icon: const Icon(Icons.storefront_outlined),
                selectedIcon:
                    Icon(Icons.storefront_rounded, color: AppColors.primary),
                label: 'Prices',
              ),
              NavigationDestination(
                icon: const Icon(Icons.menu_book_outlined),
                selectedIcon:
                    Icon(Icons.menu_book_rounded, color: AppColors.primary),
                label: 'Tips',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════ Home tab ═══════════════════════════

class _SoonItem {
  final IconData icon;
  final String label;
  const _SoonItem(this.icon, this.label);
}

const List<_SoonItem> _comingSoonItems = [
  _SoonItem(Icons.water_drop_outlined, 'Irrigation'),
  _SoonItem(Icons.science_outlined, 'Soil health'),
  _SoonItem(Icons.bug_report_outlined, 'Pest control'),
  _SoonItem(Icons.agriculture_outlined, 'Crop advisory'),
];

class _HomeTab extends StatefulWidget {
  const _HomeTab({required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  FarmLocation? _location;
  FieldWeather? _weather;
  LocationException? _locationError;
  bool _locationLoading = true;
  bool _weatherFailed = false;

  List<CropPrice> _prices = [];
  bool _pricesLoading = true;
  bool _pricesFailed = false;
  int _priceRequestId = 0;

  List<FarmingTip> _tips = [];

  @override
  void initState() {
    super.initState();
    _loadTips();
    _loadPrices();
    _loadLocation();
  }

  // ───────────────────────── data ─────────────────────────

  Future<void> _loadTips() async {
    try {
      final all = await FarmingTipsService.getAllTips();
      if (!mounted) return;
      setState(() => _tips = all.take(6).toList());
    } catch (_) {
      // Tips are optional on Home; the section just stays hidden.
    }
  }

  Future<void> _loadLocation() async {
    setState(() {
      _locationLoading = true;
      _locationError = null;
      _weatherFailed = false;
    });

    FarmLocation? loc;
    try {
      loc = await LocationService.getCurrentLocation().timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw const LocationException(
          LocationIssue.unavailable,
          'Location timeout. Please check GPS and try again.',
        ),
      );
    } on LocationException catch (e) {
      if (mounted) setState(() => _locationError = e);
    } catch (_) {
      if (mounted) {
        setState(() => _locationError = const LocationException(
              LocationIssue.unavailable,
              'Could not get your location. Please try again.',
            ));
      }
    }

    if (!mounted) return;
    if (loc == null) {
      setState(() => _locationLoading = false);
      return;
    }

    setState(() => _location = loc);
    if (loc.state != null) _loadPrices(state: loc.state);

    try {
      final w = await WeatherService.fetch(loc.latitude, loc.longitude)
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      setState(() => _weather = w);
    } catch (_) {
      if (mounted) setState(() => _weatherFailed = true);
    }
    if (mounted) setState(() => _locationLoading = false);
  }

  Future<void> _loadPrices({String? state}) async {
    final id = ++_priceRequestId;
    if (state == null && !_pricesLoading && _prices.isEmpty) {
      setState(() {
        _pricesLoading = true;
        _pricesFailed = false;
      });
    }
    try {
      var prices = await MarketPriceService.getMarketPrices(
        state: state,
        searchQuery: null,
      ).timeout(const Duration(seconds: 15));
      if (prices.isEmpty && state != null) {
        prices = await MarketPriceService.getMarketPrices(
          state: null,
          searchQuery: null,
        ).timeout(const Duration(seconds: 15));
      }
      if (!mounted || id != _priceRequestId) return;
      setState(() {
        _prices = prices.take(5).toList();
        _pricesLoading = false;
        _pricesFailed = false;
      });
    } catch (_) {
      if (!mounted || id != _priceRequestId) return;
      setState(() {
        _pricesLoading = false;
        _pricesFailed = _prices.isEmpty;
      });
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([_loadLocation(), _loadPrices(), _loadTips()]);
  }

  Future<void> _fixLocation() async {
    final err = _locationError;
    if (err == null) return;
    if (err.opensSettings) {
      await LocationService.openFixSettings(err.issue);
      await Future.delayed(const Duration(seconds: 1));
    }
    _loadLocation();
  }

  // ───────────────────────── actions ─────────────────────────

  /// Tells the expert where the farmer is and what the weather is like.
  Map<String, dynamic> _farmContext() {
    final loc = _location;
    final w = _weather;
    final st = loc?.state;
    return <String, dynamic>{
      if (loc != null) 'location': loc.fullLabel,
      if (st != null) 'state': st,
      if (w != null) 'temperature_c': w.temperatureC.round(),
      if (w != null) 'humidity_percent': w.humidity.round(),
      if (w != null) 'rain_chance_percent': w.rainChance.round(),
    };
  }

  void _openExpert() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoCallScreen(farmContext: _farmContext()),
      ),
    );
  }

  void _openSensors() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SensorDashboardScreen()),
    );
  }

  // ───────────────────────── build ─────────────────────────

  Widget _pad(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: RefreshIndicator(
        onRefresh: _refreshAll,
        color: AppColors.primary,
        backgroundColor: Colors.white,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _buildHeader(),
            const SizedBox(height: 18),
            _pad(_buildDiagnoseHero()),
            const SizedBox(height: 12),
            _pad(_buildFeatureTiles()),
            const SizedBox(height: 24),
            _pad(SectionHeader(
              title: 'Market prices',
              actionLabel: 'View all',
              onAction: () => widget.onNavigate(2),
            )),
            const SizedBox(height: 10),
            _pad(_buildPricesPreview()),
            if (_tips.isNotEmpty) ...[
              const SizedBox(height: 24),
              _pad(SectionHeader(
                title: 'Farming tips',
                actionLabel: 'View all',
                onAction: () => widget.onNavigate(3),
              )),
              const SizedBox(height: 10),
              _buildTipsRow(),
            ],
            const SizedBox(height: 24),
            _pad(_buildComingSoon()),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── header ─────────────────────────

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.deep, Color(0xFF1B5E20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.agriculture_rounded,
                        color: AppColors.primary, size: 21),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'KrishiMitra',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: _locationLoading ? null : _refreshAll,
                    icon: Icon(Icons.refresh_rounded, color: _white(0.9)),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Here is how your field looks today.',
                      style: TextStyle(color: _white(0.75), fontSize: 14),
                    ),
                    const SizedBox(height: 10),
                    _buildLocationLine(),
                    const SizedBox(height: 16),
                    _buildWeatherPanel(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _buildLocationLine() {
    if (_locationLoading && _location == null) {
      return Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: AppColors.gold),
          ),
          const SizedBox(width: 8),
          Text('Finding your field…',
              style: TextStyle(color: _white(0.75), fontSize: 14)),
        ],
      );
    }
    if (_location != null) {
      return Row(
        children: [
          Icon(Icons.location_on_rounded, color: AppColors.gold, size: 18),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              _location!.fullLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }
    return Text('Location is off',
        style: TextStyle(color: _white(0.75), fontSize: 14));
  }

  BoxDecoration _glass() => BoxDecoration(
        color: _white(0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _white(0.16)),
      );

  Widget _infoPanel({
    required IconData icon,
    required String title,
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _glass(),
      child: Row(
        children: [
          Icon(icon, color: AppColors.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(color: _white(0.75), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onAction,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.ink,
              minimumSize: const Size(80, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle: const TextStyle(fontSize: 12),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }

  Widget _buildWeatherPanel() {
    final w = _weather;

    if (w == null && _locationError != null) {
      return _infoPanel(
        icon: Icons.location_off_rounded,
        title: 'Weather unavailable',
        message: _locationError!.message,
        actionLabel: _locationError!.actionLabel,
        onAction: _fixLocation,
      );
    }
    if (w == null && _weatherFailed) {
      return _infoPanel(
        icon: Icons.cloud_off_rounded,
        title: 'Weather did not load',
        message: 'Check your internet connection and try again.',
        actionLabel: 'Retry',
        onAction: _loadLocation,
      );
    }
    if (w == null) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        decoration: _glass(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                  strokeWidth: 2.5, color: AppColors.gold),
            ),
            const SizedBox(height: 8),
            Text('Loading weather…',
                style: TextStyle(color: _white(0.75), fontSize: 13)),
          ],
        ),
      );
    }

    String condition;
    IconData conditionIcon;
    if (w.precipitationMm > 0.5 || w.rainChance >= 60) {
      condition = 'Rainy';
      conditionIcon = Icons.grain_rounded;
    } else if (w.temperatureC >= 35) {
      condition = 'Hot';
      conditionIcon = Icons.wb_sunny_rounded;
    } else if (w.temperatureC <= 15) {
      condition = 'Cool';
      conditionIcon = Icons.ac_unit_rounded;
    } else if (w.windKmh >= 20) {
      condition = 'Windy';
      conditionIcon = Icons.air_rounded;
    } else {
      condition = 'Clear';
      conditionIcon = Icons.wb_sunny_rounded;
    }

    final advices = WeatherService.buildAdvisories(w, fungal: false);
    final advice = advices.isNotEmpty ? advices.first : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _glass(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: _white(0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(conditionIcon, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${w.temperatureC.round()}°',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      condition,
                      style: TextStyle(
                        color: _white(0.92),
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _stat(Icons.water_drop_outlined,
                    '${w.humidity.round()}%', 'Humidity'),
              ),
              _statDivider(),
              Expanded(
                child: _stat(Icons.air_rounded,
                    '${w.windKmh.round()} km/h', 'Wind'),
              ),
              _statDivider(),
              Expanded(
                child: _stat(Icons.umbrella_outlined,
                    '${w.rainChance.round()}%', 'Rain chance'),
              ),
            ],
          ),
          if (advice != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _white(0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    advice.level == AdvisoryLevel.good
                        ? Icons.check_circle_rounded
                        : Icons.error_outline_rounded,
                    color: advice.level == AdvisoryLevel.good
                        ? const Color(0xFF7CD67F)
                        : AppColors.gold,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      advice.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stat(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, size: 20, color: _white(0.85)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        Text(label, style: TextStyle(color: _white(0.65), fontSize: 11.5)),
      ],
    );
  }

  Widget _statDivider() =>
      Container(width: 1, height: 34, color: _white(0.18));

  // ───────────────────────── body sections ─────────────────────────

  Widget _buildDiagnoseHero() {
    return Material(
      color: AppColors.tint,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onNavigate(1),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Is your crop sick?',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Take a photo of the leaf and get treatment advice in seconds.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => widget.onNavigate(1),
                      icon: const Icon(Icons.photo_camera_rounded),
                      label: const Text('Check my crop'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size(0, 48),
                        textStyle: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.eco_rounded,
                    size: 44, color: AppColors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureTiles() {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _FeatureTile(
              icon: Icons.video_call_rounded,
              title: 'Talk to expert',
              subtitle: 'Live video help',
              filled: true,
              onTap: _openExpert,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _FeatureTile(
              icon: Icons.sensors_rounded,
              title: 'Field sensors',
              subtitle: 'Live readings',
              onTap: _openSensors,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPricesPreview() {
    if (_pricesLoading) {
      return AppCard(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: const Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (_pricesFailed || _prices.isEmpty) {
      return AppCard(
        onTap: () => _loadPrices(),
        child: Row(
          children: [
            Icon(Icons.wifi_off_rounded, color: AppColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Prices did not load. Tap to try again.',
                style: TextStyle(color: AppColors.ink, fontSize: 14.5),
              ),
            ),
            Icon(Icons.refresh_rounded, color: AppColors.primary),
          ],
        ),
      );
    }
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (int i = 0; i < _prices.length; i++) ...[
            _priceRow(_prices[i]),
            if (i < _prices.length - 1)
              Divider(height: 1, indent: 70, color: AppColors.line),
          ],
        ],
      ),
    );
  }

  Widget _priceRow(CropPrice p) {
    final place =
        [p.market, p.district].where((s) => s.trim().isNotEmpty).join(', ');
    return InkWell(
      onTap: () => widget.onNavigate(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.tint,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                p.commodity.isEmpty ? '?' : p.commodity[0].toUpperCase(),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.dark,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.commodity,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  if (place.isNotEmpty)
                    Text(
                      place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  p.formattedModalPrice,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  p.unit,
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTipsRow() {
    return SizedBox(
      height: 190,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _tips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final tip = _tips[i];
          return SizedBox(
            width: 250,
            child: AppCard(
              onTap: () => showFarmingTipDetail(context, tip),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: tip.color.withAlpha(31),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(tip.icon, color: tip.color, size: 24),
                      ),
                      const Spacer(),
                      Text(
                        tip.difficulty,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tip.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Text(
                      tip.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildComingSoon() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Coming soon',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in _comingSoonItems)
              MetaPill(
                text: item.label,
                icon: item.icon,
                color: AppColors.muted,
              ),
          ],
        ),
      ],
    );
  }
}

// ═══════════════════════════ Small widgets ═══════════════════════════

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : AppColors.ink;
    final sub = filled ? _white(0.8) : AppColors.muted;

    return Material(
      color: filled ? AppColors.primary : Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: filled ? Colors.transparent : AppColors.line,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: filled ? _white(0.2) : AppColors.tint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  size: 26,
                  color: filled ? Colors.white : AppColors.primary,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 13, color: sub)),
            ],
          ),
        ),
      ),
    );
  }
}