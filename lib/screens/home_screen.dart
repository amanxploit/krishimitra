import 'package:flutter/material.dart';

import '../services/farming_tips_service.dart';
import '../services/field_context_service.dart';
import '../services/market_price_service.dart';
import '../theme/app_theme.dart';
import 'farming_tips_screen.dart'; // provides showFarmingTipDetail
import 'market_price_screen.dart';
import 'plant_diagnosis_screen.dart';
import 'video_call_screen.dart';

/// App shell: Home, Diagnose, Prices and Tips as real tabs.
class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  // Tabs are created the first time they are opened, then kept alive.
  final Set<int> _visited = {0};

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
      default:
        return const FarmingTipsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      // Back button goes to Home first, then closes the app.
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
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon:
                    Icon(Icons.home_rounded, color: AppColors.primary),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.photo_camera_outlined),
                selectedIcon:
                    Icon(Icons.photo_camera_rounded, color: AppColors.primary),
                label: 'Check crop',
              ),
              NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon:
                    Icon(Icons.storefront_rounded, color: AppColors.primary),
                label: 'Prices',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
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

// ───────────────────────── Coming soon items ─────────────────────────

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

// ───────────────────────── Home tab ─────────────────────────

class _HomeTab extends StatefulWidget {
  final ValueChanged<int> onNavigate;

  const _HomeTab({Key? key, required this.onNavigate}) : super(key: key);

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  // Location + weather
  FarmLocation? _location;
  FieldWeather? _weather;
  LocationException? _locationError;
  bool _locationLoading = true;

  // Market prices preview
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

    _loadPrices(); // start right away
    _loadLocation(); // refines prices to the person's state when ready
  }

  // ───────────────────────── Data ─────────────────────────

  Future<void> _loadLocation() async {
    setState(() {
      _locationLoading = true;
      _locationError = null;
    });

    try {
      final loc = await LocationService.getCurrentLocation();
      if (!mounted) return;
      setState(() => _location = loc);

      if (loc.state != null) _loadPrices(state: loc.state);

      final w = await WeatherService.fetch(loc.latitude, loc.longitude);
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
      );

      // No data for this state: fall back to all-India prices.
      if (prices.isEmpty && state != null) {
        prices = await MarketPriceService.getMarketPrices(
          state: null,
          searchQuery: null,
        );
      }

      if (!mounted || id != _priceRequestId) return; // a newer request won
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

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refreshAll,
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _buildHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDiagnoseHero(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _ShortcutCard(
                        icon: Icons.storefront_rounded,
                        color: AppColors.gold,
                        title: 'Market prices',
                        subtitle: "Today's mandi rates",
                        onTap: () => widget.onNavigate(2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ShortcutCard(
                        icon: Icons.menu_book_rounded,
                        color: const Color(0xFF1565C0),
                        title: 'Farming tips',
                        subtitle: 'Guides for every season',
                        onTap: () => widget.onNavigate(3),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                SectionHeader(
                  title: _location?.state != null
                      ? 'Prices in ${_location!.state}'
                      : 'Market prices',
                  actionLabel: 'See all',
                  onAction: () => widget.onNavigate(2),
                ),
                const SizedBox(height: 10),
                _buildPricesPreview(),
                if (_tips.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  SectionHeader(
                    title: 'Tips for you',
                    actionLabel: 'See all',
                    onAction: () => widget.onNavigate(3),
                  ),
                  const SizedBox(height: 10),
                  _buildTipsRow(),
                ],
                const SizedBox(height: 26),
                _buildComingSoon(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Header: greeting, location, weather, spray advice ──

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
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
                    child: const Icon(
                      Icons.agriculture_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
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

  Widget _buildLocationLine() {
    if (_locationLoading && _location == null) {
      return Text(
        'Finding your field…',
        style: TextStyle(
          color: Colors.white.withOpacity(0.75),
          fontSize: 15,
        ),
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
              style: TextStyle(
                color: Colors.white.withOpacity(0.85),
                fontSize: 15,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      'Location is off',
      style: TextStyle(
        color: Colors.white.withOpacity(0.75),
        fontSize: 15,
      ),
    );
  }

  Widget _buildWeatherPanel() {
    final panelDecoration = BoxDecoration(
      color: Colors.white.withOpacity(0.09),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withOpacity(0.14)),
    );

    if (_locationError != null && _weather == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: panelDecoration,
        child: Row(
          children: [
            const Icon(Icons.location_off_rounded, color: AppColors.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _locationError!.message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _fixLocation,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.ink,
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
        height: 96,
        alignment: Alignment.center,
        decoration: panelDecoration,
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: AppColors.gold,
          ),
        ),
      );
    }

    final advices = WeatherService.buildAdvisories(w, fungal: false);
    if (advices.isEmpty) return const SizedBox.shrink();
    final advice = advices.first;

    Color adviceColor = const Color(0xFF7CD67F);
    IconData adviceIcon = Icons.check_circle_rounded;
    switch (advice.level) {
      case AdvisoryLevel.good:
        adviceColor = const Color(0xFF7CD67F);
        adviceIcon = Icons.check_circle_rounded;
        break;
      case AdvisoryLevel.caution:
        adviceColor = AppColors.gold;
        adviceIcon = Icons.error_outline_rounded;
        break;
      case AdvisoryLevel.bad:
        adviceColor = const Color(0xFFFF8A80);
        adviceIcon = Icons.block_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: panelDecoration,
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '${w.temperatureC.round()}°',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _stat(Icons.water_drop_outlined, '${w.humidity}%',
                        'Humidity'),
                    _stat(Icons.umbrella_outlined, '${w.rainChance}%',
                        'Rain today'),
                    _stat(Icons.air_rounded, '${w.windKmh.round()}',
                        'km/h wind'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: adviceColor.withOpacity(0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(adviceIcon, color: adviceColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    advice.title,
                    style: TextStyle(
                      color: adviceColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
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

  // ── Main call to action ──

  Widget _buildDiagnoseHero() {
    return Material(
      color: AppColors.tint,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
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

  // ── Market prices preview (real data) ──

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
              alignment: Alignment.center,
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

  // ── Tips row ──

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
              onTap: () => showFarmingTipDetail(context, tip),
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

  // ── Features that are not built yet ──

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
}

// ───────────────────────── Shortcut card ─────────────────────────

class _ShortcutCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ShortcutCard({
    Key? key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}