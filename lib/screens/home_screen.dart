import 'dart:async';

import 'package:flutter/material.dart';

import '../services/farming_tips_service.dart';
import '../services/field_context_service.dart';
import '../services/market_price_service.dart';
import '../theme/app_theme.dart';
import 'farming_tips_screen.dart';
import 'market_price_screen.dart';
import 'plant_diagnosis_screen.dart';
import 'video_call_screen.dart';
import 'sensor_dashboard_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  final Set<int> _visited = {0, 1, 2, 3, 4, 5};

  void _go(int i) => setState(() {
        _index = i;
        _visited.add(i);
      });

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
      case 4:
        return const VideoCallScreen();
      case 5:
        return const SensorDashboardScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  void initState() {
    super.initState();
    // Show weather toast when API works (like original)
    _showWeatherApiToast();
  }

  void _showWeatherApiToast() {
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('API is now Working'),
            backgroundColor: AppColors.primary,
            duration: Duration(seconds: 3),
          ),
        );
      }
    });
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
            children: List.generate(6, _page),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _go,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded, color: AppColors.primary),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.photo_camera_outlined),
                selectedIcon: Icon(Icons.photo_camera_rounded, color: AppColors.primary),
                label: 'Check crop',
              ),
              NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront_rounded, color: AppColors.primary),
                label: 'Prices',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book_rounded, color: AppColors.primary),
                label: 'Tips',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded, color: AppColors.primary),
                label: 'Agent',
              ),
              NavigationDestination(
                icon: Icon(Icons.sensors_outlined),
                selectedIcon: Icon(Icons.sensors_rounded, color: AppColors.primary),
                label: 'Sensors',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
  final ValueChanged<int> onNavigate;

  const _HomeTab({Key? key, required this.onNavigate}) : super(key: key);

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  FarmLocation? _location;
  FieldWeather? _weather;
  LocationException? _locationError;
  bool _locationLoading = true;

  List<CropPrice> _prices = [];
  bool _pricesLoading = true;
  bool _pricesFailed = false;
  int _priceRequestId = 0;

  late final List<FarmingTip> _tips;

  @override
  void initState() {
    super.initState();
    List<FarmingTip> tips = [];
    try {
      tips = FarmingTipsService.getAllTips().take(6).toList();
    } catch (_) {}
    _tips = tips;

    _loadPrices();
    _loadLocation();
  }

  Future<void> _loadLocation() async {
    setState(() {
      _locationLoading = true;
      _locationError = null;
    });
    try {
      final loc = await LocationService.getCurrentLocation().timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw const LocationException(
          LocationIssue.unavailable,
          'Location timeout. Please check GPS and try again.',
        ),
      );
      if (!mounted) return;
      setState(() => _location = loc);

      if (loc.state != null) _loadPrices(state: loc.state);

      final w = await WeatherService.fetch(loc.latitude, loc.longitude).timeout(
        const Duration(seconds: 12),
      );
      if (!mounted) return;
      setState(() => _weather = w);
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() => _locationError = e);
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationError = const LocationException(
            LocationIssue.unavailable,
            'Could not get your location. Please try again.',
          ));
    } finally {
      if (mounted) setState(() => _locationLoading = false);
    }
  }

  Future<void> _loadPrices({String? state}) async {
    final id = ++_priceRequestId;

    if (state == null) {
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
    await Future.wait([_loadLocation(), _loadPrices()]);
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

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refreshAll,
      color: AppColors.primary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            _buildDiagnoseHero(),
            const SizedBox(height: 20),
            SectionHeader(
              title: 'Market Prices',
              actionLabel: 'View All',
              onAction: () => widget.onNavigate(2),
            ),
            const SizedBox(height: 10),
            _buildPricesPreview(),
            const SizedBox(height: 20),
            SectionHeader(title: 'Farming Tips'),
            const SizedBox(height: 10),
            _buildTipsRow(),
            const SizedBox(height: 20),
            _buildComingSoon(),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.deep,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.agriculture_rounded,
                        color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'KrishiMitra',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                _greeting(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              _buildLocationLine(),
              const SizedBox(height: 18),
              _buildWeatherPanel(),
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
      return const Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.gold),
          ),
          SizedBox(width: 8),
          Text(
            'Finding your field…',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
        ],
      );
    }

    if (_location != null) {
      return Row(
        children: [
          const Icon(Icons.location_on_rounded,
              color: AppColors.gold, size: 18),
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

    return const Text(
      'Location is off',
      style: TextStyle(
        color: Colors.white70,
        fontSize: 14,
      ),
    );
  }

  Widget _buildWeatherPanel() {
    if (_locationError != null && _weather == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.09),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.14)),
        ),
        child: Row(
          children: [
            const Icon(Icons.location_off_rounded, color: AppColors.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Weather unavailable',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _locationError!.message,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _fixLocation,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.ink,
                minimumSize: const Size(80, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: const TextStyle(fontSize: 12),
              ),
              child: Text(_locationError!.actionLabel),
            ),
          ],
        ),
      );
    }

    final w = _weather;
    if (w == null) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.09),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.14)),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.gold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Loading weather…',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    // Show realtime weather prominently - temperature, humidity, conditions
    String condition;
    IconData conditionIcon;
    if (w.precipitationMm > 0.5 || w.rainChance >= 60) {
      condition = 'Rainy';
      conditionIcon = Icons.waves;
    } else if (w.temperatureC >= 35) {
      condition = 'Hot';
      conditionIcon = Icons.wb_sunny;
    } else if (w.temperatureC <= 15) {
      condition = 'Cool';
      conditionIcon = Icons.ac_unit;
    } else if (w.windKmh >= 20) {
      condition = 'Windy';
      conditionIcon = Icons.air;
    } else {
      condition = 'Clear';
      conditionIcon = Icons.wb_sunny;
    }

    final advices = WeatherService.buildAdvisories(w, fungal: false);
    final advice = advices.isNotEmpty ? advices.first : null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.deep, Color(0xFF1B5E20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.14)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(conditionIcon, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${w.temperatureC.round()}°',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          condition,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.water_drop, size: 16, color: AppColors.gold),
                        const SizedBox(width: 6),
                        Text(
                          'Humidity ${w.humidity}%  •  Wind ${w.windKmh.round()} km/h',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.8),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (advice != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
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
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      advice.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
        Icon(icon, size: 20, color: Colors.white.withOpacity(0.8)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.65),
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }

  Widget _buildDiagnoseHero() {
    return Material(
      color: AppColors.tint,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => widget.onNavigate(1),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Is your crop sick?',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Take a photo of the leaf and get treatment advice in seconds.',
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.4,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => widget.onNavigate(1),
                      icon: const Icon(Icons.photo_camera_rounded),
                      label: const Text('Check my crop'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size(0, 50),
                        textStyle: const TextStyle(
                          fontSize: 16,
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
                width: 84,
                height: 84,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.eco_rounded,
                  size: 46,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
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
          children: const [
            Icon(Icons.wifi_off_rounded, color: AppColors.muted),
            SizedBox(width: 12),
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
              const Divider(height: 1, indent: 70, color: AppColors.line),
          ],
        ],
      ),
    );
  }

  Widget _priceRow(CropPrice p) {
    final place = [p.market, p.district]
        .where((s) => s.trim().isNotEmpty)
        .join(', ');

    return InkWell(
      onTap: () => widget.onNavigate(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.tint,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                p.commodity.isEmpty ? '?' : p.commodity[0].toUpperCase(),
                style: const TextStyle(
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
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  p.formattedModalPrice,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  p.unit,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                  ),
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
      height: 178,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: _tips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final tip = _tips[i];
          return SizedBox(
            width: 250,
            child: AppCard(
              onTap: () => _showFarmingTipDetail(context, tip),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: tip.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(tip.icon, color: tip.color, size: 24),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tip.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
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
                      style: const TextStyle(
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
        const Text(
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

  void _showFarmingTipDetail(BuildContext context, FarmingTip tip) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ListView(
        controller: ScrollController(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: tip.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(tip.icon, color: tip.color, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tip.title,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: Colors.green[900],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${tip.category}  •  ${tip.subcategory}',
                      style: TextStyle(fontSize: 13.5, color: Colors.green[700]),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetaPill(text: tip.difficulty, color: Colors.orange),
              _MetaPill(text: tip.season, color: Colors.blue),
              _MetaPill(text: tip.cost, color: Colors.green),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              tip.description,
              style: TextStyle(
                fontSize: 15.5,
                height: 1.5,
                color: Colors.green[800],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('How to do it',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.green[900])),
          const SizedBox(height: 12),
          _GuideText(text: tip.detailedContent),
          if (tip.tags.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Related topics',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.green[900])),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in tip.tags) _MetaPill(text: tag, color: Colors.green[600]!),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _MetaPill({required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
            color: Colors.green[800],
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
    );
  }

  Widget _GuideText({required String text}) {
    final lines = text.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

    final children = <Widget>[];
    for (final raw in lines) {
      final clean = _clean(raw);
      if (clean.isEmpty) continue;
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          clean,
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: Colors.green[800],
          ),
        ),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _row({required Widget leading, required String text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 15, height: 1.5, color: Colors.green[800]),
            ),
          ),
        ],
      ),
    );
  }

  String _clean(String s) {
    return s
        .replaceAll(RegExp(r'\*{1,3}|_{2,}|`+'), '')
        .replaceAll(RegExp(r'^\s*#{1,6}\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-•]\s+', multiLine: true), '')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .trim();
  }
}
