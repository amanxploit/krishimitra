import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/field_context_service.dart';
import '../services/market_price_service.dart';
import '../theme/app_theme.dart';

class MarketPriceScreen extends StatefulWidget {
  const MarketPriceScreen({Key? key}) : super(key: key);

  @override
  State<MarketPriceScreen> createState() => _MarketPriceScreenState();
}

class _MarketPriceScreenState extends State<MarketPriceScreen> {
  List<CropPrice> _allPrices = [];
  List<CropPrice> _filteredPrices = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;
  DateTime? _loadedAt;

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  String _selectedState = 'All';
  String _selectedCommodity = 'All';
  String _selectedMarket = 'All';

  List<String> _states = ['All'];
  List<String> _commodities = ['All'];
  List<String> _markets = ['All'];

  /// The person's own state, if location is available.
  String? _myState;

  @override
  void initState() {
    super.initState();
    _loadMarketPrices();
    _loadFilterOptions();
    _findMyState();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // ───────────────────────── Data ─────────────────────────

  Future<void> _loadMarketPrices({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final text = _searchController.text.trim();
      final prices = await MarketPriceService.getMarketPrices(
        state: _selectedState == 'All' ? null : _selectedState,
        searchQuery: text.isEmpty ? null : text,
      );
      if (!mounted) return;

      setState(() {
        _allPrices = prices;
        _isLoading = false;
        _isRefreshing = false;
        _loadedAt = DateTime.now();
        _errorMessage = null;
      });
      _deriveOptionsIfNeeded();
      _applyFilters();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
        // Keep old prices on screen if a refresh fails.
        _errorMessage = _allPrices.isEmpty
            ? 'Could not load prices. Check your internet and try again.'
            : null;
      });
      if (_allPrices.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not refresh. Showing earlier prices.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _loadFilterOptions() async {
    try {
      final states = await MarketPriceService.getStates();
      final commodities = await MarketPriceService.getCommodities();
      final markets = await MarketPriceService.getMarkets();
      if (!mounted) return;
      setState(() {
        _states = ['All', ...states];
        _commodities = ['All', ...commodities];
        _markets = ['All', ...markets];
      });
    } catch (_) {
      // Options are rebuilt from the loaded prices instead.
    }
  }

  void _deriveOptionsIfNeeded() {
    if (_states.length <= 1) {
      _states = ['All', ...(_allPrices.map((p) => p.state).toSet().toList()..sort())];
    }
    if (_commodities.length <= 1) {
      _commodities = ['All', ...(_allPrices.map((p) => p.commodity).toSet().toList()..sort())];
    }
    if (_markets.length <= 1) {
      _markets = ['All', ...(_allPrices.map((p) => p.market).toSet().toList()..sort())];
    }
  }

  Future<void> _findMyState() async {
    try {
      final loc = await LocationService.getCurrentLocation();
      if (!mounted) return;
      if (loc.state != null) setState(() => _myState = loc.state);
    } catch (_) {}
  }

  /// The state name from the GPS may be spelled a bit differently from the
  /// price data, so match it loosely.
  String? get _myStateInData {
    final mine = _myState?.toLowerCase();
    if (mine == null) return null;
    for (final s in _states) {
      if (s != 'All' && s.toLowerCase() == mine) return s;
    }
    return null;
  }

  void _applyFilters() {
    var list = _allPrices;

    final q = _searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((p) =>
              p.commodity.toLowerCase().contains(q) ||
              p.variety.toLowerCase().contains(q) ||
              p.market.toLowerCase().contains(q) ||
              p.district.toLowerCase().contains(q))
          .toList();
    }
    if (_selectedState != 'All') {
      list = list.where((p) => p.state == _selectedState).toList();
    }
    if (_selectedCommodity != 'All') {
      list = list.where((p) => p.commodity == _selectedCommodity).toList();
    }
    if (_selectedMarket != 'All') {
      list = list.where((p) => p.market == _selectedMarket).toList();
    }
    setState(() => _filteredPrices = list);
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _applyFilters);
  }

  int get _sheetFilterCount =>
      (_selectedState != 'All' ? 1 : 0) +
      (_selectedCommodity != 'All' ? 1 : 0) +
      (_selectedMarket != 'All' ? 1 : 0);

  bool get _hasAnyFilter =>
      _sheetFilterCount > 0 || _searchController.text.isNotEmpty;

  void _clearAll() {
    final hadState = _selectedState != 'All';
    _searchController.clear();
    _selectedState = 'All';
    _selectedCommodity = 'All';
    _selectedMarket = 'All';
    if (hadState) {
      _loadMarketPrices();
    } else {
      _applyFilters();
    }
  }

  Future<void> _refresh() async {
    setState(() => _isRefreshing = true);
    await _loadMarketPrices(silent: true);
  }

  /// The most common crops in the loaded data, for one-tap chips.
  List<String> _topCommodities() {
    final counts = <String, int>{};
    for (final p in _allPrices) {
      counts[p.commodity] = (counts[p.commodity] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(8).map((e) => e.key).toList();
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      Scaffold(
        appBar: AppBar(
          title: const Text('Market prices'),
          actions: [
            _isRefreshing
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Refresh prices',
                    onPressed: _refresh,
                  ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: SearchBox(
                      controller: _searchController,
                      hint: 'Search crop, market or district',
                      onChanged: _onSearchChanged,
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilterButton(
                    activeCount: _sheetFilterCount,
                    onPressed: _showFilterSheet,
                  ),
                ],
              ),
            ),
            _buildQuickChips(),
            _buildCountRow(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickChips() {
    final top = _topCommodities();
    final myState = _myStateInData;

    if (top.isEmpty && myState == null) return const SizedBox(height: 4);

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          if (myState != null)
            QuickChip(
              label: 'Near me · $myState',
              icon: Icons.near_me_rounded,
              selected: _selectedState == myState,
              onTap: () {
                _selectedState = _selectedState == myState ? 'All' : myState;
                _loadMarketPrices();
              },
            ),
          QuickChip(
            label: 'All crops',
            selected: _selectedCommodity == 'All',
            onTap: () {
              _selectedCommodity = 'All';
              _applyFilters();
            },
          ),
          for (final c in top)
            QuickChip(
              label: c,
              selected: _selectedCommodity == c,
              onTap: () {
                _selectedCommodity = _selectedCommodity == c ? 'All' : c;
                _applyFilters();
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCountRow() {
    final updated = _loadedAt == null
        ? ''
        : 'Updated ${DateFormat('h:mm a').format(_loadedAt!)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _isLoading
                  ? 'Loading prices…'
                  : '${_filteredPrices.length} prices${updated.isEmpty ? '' : '  •  $updated'}',
              style: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ),
          if (_hasAnyFilter)
            TextButton(
              onPressed: _clearAll,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Clear all'),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const SkeletonList(itemHeight: 96);

    if (_errorMessage != null) {
      return EmptyState(
        icon: Icons.wifi_off_rounded,
        isError: true,
        title: 'Prices did not load',
        message: _errorMessage!,
        actionLabel: 'Try again',
        onAction: _loadMarketPrices,
      );
    }

    if (_filteredPrices.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No prices found',
        message: 'Try another crop or market, or clear the filters.',
        actionLabel: 'Clear filters',
        onAction: _clearAll,
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _filteredPrices.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) => _PriceCard(
          price: _filteredPrices[i],
          onTap: () => _showPriceDetail(_filteredPrices[i]),
        ),
      ),
    );
  }

  // ───────────────────────── Filter sheet ─────────────────────────

  void _showFilterSheet() {
    var state = _selectedState;
    var commodity = _selectedCommodity;
    var market = _selectedMarket;

    showAppSheet(
      context,
      initialSize: 0.8,
      builder: (ctx, controller) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Filter prices',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                  ),
                  TextButton(
                    onPressed: () => setSheet(() {
                      state = 'All';
                      commodity = 'All';
                      market = 'All';
                    }),
                    child: const Text('Reset'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  ChoiceSection(
                    title: 'State',
                    options: _states,
                    selected: state,
                    onChanged: (v) => setSheet(() => state = v),
                  ),
                  const SizedBox(height: 24),
                  ChoiceSection(
                    title: 'Crop',
                    options: _commodities,
                    selected: commodity,
                    onChanged: (v) => setSheet(() => commodity = v),
                  ),
                  const SizedBox(height: 24),
                  ChoiceSection(
                    title: 'Market',
                    options: _markets,
                    selected: market,
                    onChanged: (v) => setSheet(() => market = v),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: () {
                      final stateChanged = state != _selectedState;
                      _selectedState = state;
                      _selectedCommodity = commodity;
                      _selectedMarket = market;
                      Navigator.pop(ctx);
                      // Only a new state needs a fresh download.
                      if (stateChanged) {
                        _loadMarketPrices();
                      } else {
                        _applyFilters();
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Show prices',
                        style:
                            TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Detail sheet ─────────────────────────

  void _showPriceDetail(CropPrice price) {
    showAppSheet(
      context,
      initialSize: 0.62,
      builder: (ctx, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.grass_rounded,
                    color: AppColors.primary, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(price.commodity,
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink)),
                    if (price.variety.trim().isNotEmpty)
                      Text(price.variety,
                          style: const TextStyle(
                              fontSize: 14, color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.deep,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Modal price',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.75), fontSize: 13.5)),
                const SizedBox(height: 4),
                Text(price.formattedModalPrice,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(price.unit,
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.75), fontSize: 13.5)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.swap_vert_rounded,
                        size: 18, color: AppColors.gold),
                    const SizedBox(width: 6),
                    Text('Range  ${price.formattedPriceRange}',
                        style: const TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _detailRow(Icons.store_mall_directory_outlined, 'Market', price.market),
          _detailRow(Icons.location_city_outlined, 'District', price.district),
          _detailRow(Icons.map_outlined, 'State', price.state),
          _detailRow(Icons.schedule_rounded, 'Last updated',
              DateFormat('d MMM yyyy, h:mm a').format(price.date)),
          _detailRow(Icons.info_outline_rounded, 'Data source', price.source),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.gold.withOpacity(0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline_rounded,
                    color: AppColors.warn, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'These prices are a guide. Confirm the rate at your mandi before you sell.',
                    style: TextStyle(
                        fontSize: 14, height: 1.4, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppColors.primary),
          const SizedBox(width: 14),
          SizedBox(
            width: 104,
            child: Text(label,
                style: const TextStyle(fontSize: 14, color: AppColors.muted)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Card ─────────────────────────

class _PriceCard extends StatelessWidget {
  final CropPrice price;
  final VoidCallback onTap;

  const _PriceCard({Key? key, required this.price, required this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final place = [price.market, price.district]
        .where((s) => s.trim().isNotEmpty)
        .join(', ');

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.tint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              price.commodity.isEmpty ? '?' : price.commodity[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 20,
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
                  price.commodity,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                if (price.variety.trim().isNotEmpty)
                  Text(
                    price.variety,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 14, color: AppColors.muted),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                price.formattedModalPrice,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                price.unit,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}