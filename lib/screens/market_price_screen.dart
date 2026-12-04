import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/market_price_service.dart';
import '../widgets/market_price_card.dart';

class MarketPriceScreen extends StatefulWidget {
  const MarketPriceScreen({Key? key}) : super(key: key);

  @override
  State<MarketPriceScreen> createState() => _MarketPriceScreenState();
}

class _MarketPriceScreenState extends State<MarketPriceScreen> {
  List<CropPrice> _allPrices = [];
  List<CropPrice> _filteredPrices = [];
  bool _isLoading = true;
  String? _errorMessage;
  
  // Search and filter state
  final TextEditingController _searchController = TextEditingController();
  String _selectedState = 'All';
  String _selectedCommodity = 'All';
  String _selectedMarket = 'All';
  
  // Filter options
  List<String> _states = ['All'];
  List<String> _commodities = ['All'];
  List<String> _markets = ['All'];
  
  // Scroll controller for pull-to-refresh
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadMarketPrices();
    _loadFilterOptions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMarketPrices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prices = await MarketPriceService.getMarketPrices(
        state: _selectedState == 'All' ? null : _selectedState,
        searchQuery: _searchController.text.isEmpty ? null : _searchController.text,
      );
      
      setState(() {
        _allPrices = prices;
        _applyFilters();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load market prices: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadFilterOptions() async {
    try {
      final states = await MarketPriceService.getStates();
      final commodities = await MarketPriceService.getCommodities();
      final markets = await MarketPriceService.getMarkets();
      
      setState(() {
        _states = ['All', ...states];
        _commodities = ['All', ...commodities];
        _markets = ['All', ...markets];
      });
    } catch (e) {
      print('Error loading filter options: $e');
    }
  }

  void _applyFilters() {
    var filtered = _allPrices;
    
    // Apply search filter
    if (_searchController.text.isNotEmpty) {
      final query = _searchController.text.toLowerCase();
      filtered = filtered.where((price) =>
        price.commodity.toLowerCase().contains(query) ||
        price.variety.toLowerCase().contains(query) ||
        price.market.toLowerCase().contains(query) ||
        price.district.toLowerCase().contains(query)
      ).toList();
    }
    
    // Apply state filter
    if (_selectedState != 'All') {
      filtered = filtered.where((price) => price.state == _selectedState).toList();
    }
    
    // Apply commodity filter
    if (_selectedCommodity != 'All') {
      filtered = filtered.where((price) => price.commodity == _selectedCommodity).toList();
    }
    
    // Apply market filter
    if (_selectedMarket != 'All') {
      filtered = filtered.where((price) => price.market == _selectedMarket).toList();
    }
    
    setState(() {
      _filteredPrices = filtered;
    });
  }

  void _onSearchChanged(String query) {
    _applyFilters();
  }

  void _onFilterChanged() {
    _loadMarketPrices();
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedState = 'All';
      _selectedCommodity = 'All';
      _selectedMarket = 'All';
    });
    _applyFilters();
  }

  Future<void> _onRefresh() async {
    await _loadMarketPrices();
    await _loadFilterOptions();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.green[50],
      appBar: AppBar(
        title: const Text(
          'Market Prices',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterBottomSheet,
            tooltip: 'Filters',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _onRefresh,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search crops, markets, districts...',
                prefixIcon: Icon(Icons.search, color: Colors.green[700]),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: Colors.green[700]),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.green[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.green[700]!, width: 2),
                ),
                filled: true,
                fillColor: Colors.green[50],
              ),
            ),
          ),
          
          // Active Filters Chips
          if (_hasActiveFilters())
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (_selectedState != 'All')
                      _buildFilterChip('State: $_selectedState', () => setState(() => _selectedState = 'All')),
                    if (_selectedCommodity != 'All')
                      _buildFilterChip('Crop: $_selectedCommodity', () => setState(() => _selectedCommodity = 'All')),
                    if (_selectedMarket != 'All')
                      _buildFilterChip('Market: $_selectedMarket', () => setState(() => _selectedMarket = 'All')),
                    if (_hasActiveFilters())
                      TextButton.icon(
                        onPressed: _clearFilters,
                        icon: const Icon(Icons.clear_all, size: 16),
                        label: const Text('Clear All'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.green[700],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          
          // Results Count
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.white,
            child: Text(
              '${_filteredPrices.length} prices found',
              style: TextStyle(
                color: Colors.green[700],
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
          
          // Divider
          Divider(height: 1, color: Colors.green[200]),
          
          // Price List
          Expanded(
            child: _buildPriceList(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _onRefresh,
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
        icon: const Icon(Icons.refresh),
        label: const Text('Refresh Prices'),
      ),
    );
  }

  bool _hasActiveFilters() {
    return _selectedState != 'All' || 
           _selectedCommodity != 'All' || 
           _selectedMarket != 'All' ||
           _searchController.text.isNotEmpty;
  }

  Widget _buildFilterChip(String label, VoidCallback onRemove) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      child: InputChip(
        label: Text(label, style: TextStyle(color: Colors.green[700], fontSize: 12)),
        onDeleted: onRemove,
        backgroundColor: Colors.green[50],
        deleteIconColor: Colors.green[700],
        side: BorderSide(color: Colors.green[300]!),
      ),
    );
  }

  Widget _buildPriceList() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.green[700]!),
            ),
            const SizedBox(height: 16),
            Text(
              'Loading market prices...',
              style: TextStyle(
                color: Colors.green[700],
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.red[400]),
              const SizedBox(height: 16),
              Text(
                'Unable to Load Prices',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.red[700],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: TextStyle(color: Colors.red[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[700],
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_filteredPrices.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: Colors.green[300]),
            const SizedBox(height: 16),
            Text(
              'No prices found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.green[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try adjusting your search or filters',
              style: TextStyle(color: Colors.green[600]),
            ),
            const SizedBox(height: 24),
            TextButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.clear_all),
              label: const Text('Clear All Filters'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.green[700],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: Colors.green[700],
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: _filteredPrices.length,
        itemBuilder: (context, index) {
          final price = _filteredPrices[index];
          return MarketPriceCard(
            price: price,
            onTap: () => _showPriceDetail(price),
          );
        },
      ),
    );
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildFilterBottomSheet(),
    );
  }

  Widget _buildFilterBottomSheet() {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.green[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Filters',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.green[900],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _clearFilters();
                    Navigator.pop(context);
                  },
                  child: Text(
                    'Clear All',
                    style: TextStyle(color: Colors.green[700], fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          
          Divider(height: 1, color: Colors.green[200]),
          
          // Filter Options
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFilterSection('State', _states, _selectedState, (value) {
                    setState(() => _selectedState = value);
                  }),
                  const SizedBox(height: 20),
                  _buildFilterSection('Commodity', _commodities, _selectedCommodity, (value) {
                    setState(() => _selectedCommodity = value);
                  }),
                  const SizedBox(height: 20),
                  _buildFilterSection('Market', _markets, _selectedMarket, (value) {
                    setState(() => _selectedMarket = value);
                  }),
                ],
              ),
            ),
          ),
          
          // Apply Button
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  _onFilterChanged();
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Apply Filters',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterSection(String title, List<String> options, String selected, ValueChanged<String> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.green[900],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((option) {
            final isSelected = option == selected;
            return FilterChip(
              label: Text(option, style: TextStyle(fontSize: 13)),
              selected: isSelected,
              onSelected: (selected) => onChanged(option),
              backgroundColor: Colors.green[50],
              selectedColor: Colors.green[100],
              checkmarkColor: Colors.green[700],
              labelStyle: TextStyle(
                color: isSelected ? Colors.green[700] : Colors.green[800],
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
              side: BorderSide(color: isSelected ? Colors.green[700]! : Colors.green[300]!),
            );
          }).toList(),
        ),
      ],
    );
  }

  void _showPriceDetail(CropPrice price) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildPriceDetailSheet(price),
    );
  }

  Widget _buildPriceDetailSheet(CropPrice price) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.6,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.green[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.agriculture, color: Colors.green[700], size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        price.commodity,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.green[900],
                        ),
                      ),
                      Text(
                        price.variety,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.green[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          Divider(height: 1, color: Colors.green[200]),
          
          // Details
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  _buildDetailRow('Market', price.market, Icons.store),
                  _buildDetailRow('District', price.district, Icons.location_city),
                  _buildDetailRow('State', price.state, Icons.map),
                  _buildDetailRow('Modal Price', price.formattedModalPrice, Icons.currency_rupee, isHighlight: true),
                  _buildDetailRow('Price Range', price.formattedPriceRange, Icons.attach_money),
                  _buildDetailRow('Unit', price.unit, Icons.straighten),
                  _buildDetailRow('Last Updated', DateFormat('dd MMM yyyy, HH:mm').format(price.date), Icons.access_time),
                  _buildDetailRow('Data Source', price.source, Icons.info_outline),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.green[700], size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.green[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: isHighlight ? 18 : 16,
                    fontWeight: isHighlight ? FontWeight.bold : FontWeight.w500,
                    color: isHighlight ? Colors.green[700] : Colors.green[900],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}