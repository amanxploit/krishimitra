import 'package:flutter/material.dart';
import '../services/farming_tips_service.dart';
import '../widgets/farming_tip_card.dart';

class FarmingTipsScreen extends StatefulWidget {
  const FarmingTipsScreen({Key? key}) : super(key: key);

  @override
  State<FarmingTipsScreen> createState() => _FarmingTipsScreenState();
}

class _FarmingTipsScreenState extends State<FarmingTipsScreen> {
  List<FarmingTip> _allTips = [];
  List<FarmingTip> _filteredTips = [];
  bool _isLoading = true;
  String? _errorMessage;
  
  // Search and filter state
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _selectedDifficulty = 'All';
  String _selectedSeason = 'All';
  
  // Filter options
  List<String> _categories = ['All'];
  List<String> _difficulties = ['All', 'Very Easy', 'Easy', 'Medium', 'Hard'];
  List<String> _seasons = ['All'];
  
  // Scroll controller for pull-to-refresh
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadTips();
    _loadFilterOptions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadTips() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final tips = FarmingTipsService.getAllTips();
      
      // Apply filters
      var filtered = tips;
      
      if (_selectedCategory != 'All') {
        filtered = filtered.where((tip) => tip.category == _selectedCategory).toList();
      }
      
      if (_selectedDifficulty != 'All') {
        filtered = filtered.where((tip) => tip.difficulty == _selectedDifficulty).toList();
      }
      
      if (_selectedSeason != 'All') {
        filtered = filtered.where((tip) => tip.season == _selectedSeason).toList();
      }
      
      if (_searchController.text.isNotEmpty) {
        final query = _searchController.text.toLowerCase();
        filtered = filtered.where((tip) =>
          tip.title.toLowerCase().contains(query) ||
          tip.description.toLowerCase().contains(query) ||
          tip.subcategory.toLowerCase().contains(query) ||
          tip.tags.any((tag) => tag.toLowerCase().contains(query))
        ).toList();
      }
      
      setState(() {
        _allTips = tips;
        _filteredTips = filtered;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load farming tips: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadFilterOptions() async {
    try {
      final categories = FarmingTipsService.getCategories();
      final tips = FarmingTipsService.getAllTips();
      final seasons = tips.map((t) => t.season).toSet().toList()..sort();
      
      setState(() {
        _categories = ['All', ...categories];
        _seasons = ['All', ...seasons];
      });
    } catch (e) {
      print('Error loading filter options: $e');
    }
  }

  void _onSearchChanged(String query) {
    _loadTips();
  }

  void _onFilterChanged() {
    _loadTips();
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedCategory = 'All';
      _selectedDifficulty = 'All';
      _selectedSeason = 'All';
    });
    _loadTips();
  }

  Future<void> _onRefresh() async {
    await _loadTips();
    await _loadFilterOptions();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.green[50],
      appBar: AppBar(
        title: const Text(
          'Farming Tips',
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
                hintText: 'Search tips, crops, problems...',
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
                    if (_selectedCategory != 'All')
                      _buildFilterChip('Category: $_selectedCategory', () => setState(() => _selectedCategory = 'All')),
                    if (_selectedDifficulty != 'All')
                      _buildFilterChip('Difficulty: $_selectedDifficulty', () => setState(() => _selectedDifficulty = 'All')),
                    if (_selectedSeason != 'All')
                      _buildFilterChip('Season: $_selectedSeason', () => setState(() => _selectedSeason = 'All')),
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
              '${_filteredTips.length} tips found',
              style: TextStyle(
                color: Colors.green[700],
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
          
          // Divider
          Divider(height: 1, color: Colors.green[200]),
          
          // Tips List
          Expanded(
            child: _buildTipsList(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _onRefresh,
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
        icon: const Icon(Icons.refresh),
        label: const Text('Refresh Tips'),
      ),
    );
  }

  bool _hasActiveFilters() {
    return _selectedCategory != 'All' || 
           _selectedDifficulty != 'All' || 
           _selectedSeason != 'All' ||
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

  Widget _buildTipsList() {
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
              'Loading farming tips...',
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
                'Unable to Load Tips',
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

    if (_filteredTips.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: Colors.green[300]),
            const SizedBox(height: 16),
            Text(
              'No tips found',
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
        itemCount: _filteredTips.length,
        itemBuilder: (context, index) {
          final tip = _filteredTips[index];
          return FarmingTipCard(
            tip: tip,
            onTap: () => _showTipDetail(tip),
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
      height: MediaQuery.of(context).size.height * 0.75,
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
                  'Filter Tips',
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
                  _buildFilterSection('Category', _categories, _selectedCategory, (value) {
                    setState(() => _selectedCategory = value);
                  }),
                  const SizedBox(height: 20),
                  _buildFilterSection('Difficulty', _difficulties, _selectedDifficulty, (value) {
                    setState(() => _selectedDifficulty = value);
                  }),
                  const SizedBox(height: 20),
                  _buildFilterSection('Season', _seasons, _selectedSeason, (value) {
                    setState(() => _selectedSeason = value);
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

  void _showTipDetail(FarmingTip tip) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildTipDetailSheet(tip),
    );
  }

  Widget _buildTipDetailSheet(FarmingTip tip) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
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
                    color: tip.color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(tip.icon, color: tip.color, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tip.title,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.green[900],
                        ),
                      ),
                      Text(
                        '${tip.category} • ${tip.subcategory}',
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
          
          // Meta Info Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildMetaChip(Icons.star, tip.difficulty, Colors.amber[700]!),
                _buildMetaChip(Icons.calendar_today, tip.season, Colors.blue[700]!),
                _buildMetaChip(Icons.attach_money, tip.cost, Colors.green[700]!),
              ],
            ),
          ),
          
          Divider(height: 1, color: Colors.green[200]),
          
          // Detailed Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Overview',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.green[900],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tip.description,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.green[700],
                      height: 1.5,
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  Text(
                    'Detailed Guide',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.green[900],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tip.detailedContent,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.green[800],
                      height: 1.6,
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Tags
                  if (tip.tags.isNotEmpty) ...[
                    Text(
                      'Related Topics',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green[900],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: tip.tags.map((tag) {
                        return Chip(
                          label: Text(tag, style: const TextStyle(fontSize: 12)),
                          backgroundColor: Colors.green[50],
                          side: BorderSide(color: Colors.green[300]!),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}