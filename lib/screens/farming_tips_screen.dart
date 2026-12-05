import 'dart:async';

import 'package:flutter/material.dart';
import '../services/farming_tips_service.dart';

/// Farming Tips Screen - Agriculture companion for farmers
/// Features: Search, Filter by Category/Difficulty/Season, Tips cards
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

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  String _selectedCategory = 'All';
  String _selectedDifficulty = 'All';
  String _selectedSeason = 'All';

  List<String> _categories = ['All'];
  final List<String> _difficulties = ['All', 'Very Easy', 'Easy', 'Medium', 'Hard'];
  List<String> _seasons = ['All'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // ───────────────────────── Data ─────────────────────────

  void _load() {
    try {
      final tips = FarmingTipsService.getAllTips();
      final seasons = tips.map((t) => t.season).toSet().toList()..sort();
      setState(() {
        _allTips = tips;
        _categories = ['All', ...FarmingTipsService.getCategories()];
        _seasons = ['All', ...seasons];
        _errorMessage = null;
        _isLoading = false;
      });
      _applyFilters();
    } catch (e) {
      setState(() {
        _errorMessage = 'Could not load the tips. Please try again.';
        _isLoading = false;
      });
    }
  }

  /// Filtering is instant and local: no spinner flicker while typing.
  void _applyFilters() {
    var list = _allTips;

    if (_selectedCategory != 'All') {
      list = list.where((t) => t.category == _selectedCategory).toList();
    }
    if (_selectedDifficulty != 'All') {
      list = list.where((t) => t.difficulty == _selectedDifficulty).toList();
    }
    if (_selectedSeason != 'All') {
      list = list.where((t) => t.season == _selectedSeason).toList();
    }

    final q = _searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((t) =>
              t.title.toLowerCase().contains(q) ||
              t.description.toLowerCase().contains(q) ||
              t.subcategory.toLowerCase().contains(q) ||
              t.tags.any((tag) => tag.toLowerCase().contains(q)))
          .toList();
    }

    setState(() => _filteredTips = list);
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _applyFilters);
  }

  int get _sheetFilterCount =>
      (_selectedDifficulty != 'All' ? 1 : 0) + (_selectedSeason != 'All' ? 1 : 0);

  bool get _hasAnyFilter =>
      _selectedCategory != 'All' ||
      _sheetFilterCount > 0 ||
      _searchController.text.isNotEmpty;

  void _clearAll() {
    _searchController.clear();
    _selectedCategory = 'All';
    _selectedDifficulty = 'All';
    _selectedSeason = 'All';
    _applyFilters();
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.green[50],
      appBar: AppBar(
        title: const Text(
          'Farming Tips',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search tips, crops, problems',
                hintStyle: TextStyle(color: Colors.green[600]),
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
                enabledBorder: OutlineInputBorder(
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
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final c in _categories)
                  _CategoryChip(
                    label: c,
                    selected: c == _selectedCategory,
                    onTap: () {
                      setState(() {
                        _selectedCategory = c;
                        _applyFilters();
                      });
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  Text(
                    '${_filteredTips.length} ${_filteredTips.length == 1 ? 'tip' : 'tips'}',
                    style: const TextStyle(
                      color: Colors.green[700],
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  const Spacer(),
                  if (_hasAnyFilter)
                    TextButton(
                      onPressed: _clearAll,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.green[700],
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Clear all'),
                    ),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.green),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'Tips did not load',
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
            ElevatedButton(
              onPressed: _load,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
                foregroundColor: Colors.white,
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }

    if (_filteredTips.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_off_rounded, size: 64, color: Colors.green),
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
              'Try a different word or remove some filters.',
              style: TextStyle(color: Colors.green[600]),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _clearAll,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
                foregroundColor: Colors.white,
              ),
              child: const Text('Clear filters'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: Colors.green[700],
      onRefresh: () async => _load(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _filteredTips.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) => _TipCard(
          tip: _filteredTips[i],
          onTap: () => _showTipDetail(context, _filteredTips[i]),
        ),
      ),
    );
  }

  // ───────────────────────── Filter Sheet ─────────────────────────

  void _showFilterSheet() {
    var difficulty = _selectedDifficulty;
    var season = _selectedSeason;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Filter tips',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.green[900],
                        )),
                  ),
                  TextButton(
                    onPressed: () => setSheet(() {
                      difficulty = 'All';
                      season = 'All';
                    }),
                    child: const Text('Reset'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: ScrollController(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  _FilterSection(
                    title: 'Difficulty',
                    options: _difficulties,
                    selected: difficulty,
                    onChanged: (v) => setSheet(() => difficulty = v),
                  ),
                  const SizedBox(height: 24),
                  _FilterSection(
                    title: 'Season',
                    options: _seasons,
                    selected: season,
                    onChanged: (v) => setSheet(() => season = v),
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
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _selectedDifficulty = difficulty;
                        _selectedSeason = season;
                      });
                      Navigator.pop(ctx);
                      _applyFilters();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Show tips',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Tip Card ─────────────────────────

  Widget _TipCard({required FarmingTip tip, required VoidCallback onTap}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: tip.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(tip.icon, color: tip.color, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tip.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16.5,
                            height: 1.25,
                            fontWeight: FontWeight.w800,
                            color: Colors.green[900],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tip.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.35,
                            color: Colors.green[700],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _MetaPill(text: tip.difficulty, color: Colors.orange),
                            _MetaPill(text: tip.season, color: Colors.blue),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Detail Sheet ─────────────────────────

  void _showTipDetail(BuildContext context, FarmingTip tip) {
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
                      style: const TextStyle(
                        fontSize: 21,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: Colors.green[900],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${tip.category}  •  ${tip.subcategory}',
                      style: const TextStyle(fontSize: 13.5, color: Colors.green[700]),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
              style: const TextStyle(
                fontSize: 15.5,
                height: 1.5,
                color: Colors.green[800],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('How to do it',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: Colors.green[900])),
          const SizedBox(height: 12),
          _GuideText(text: tip.detailedContent),
          if (tip.tags.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text('Related topics',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: Colors.green[900])),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in tip.tags)
                  _MetaPill(text: tag, color: Colors.green[600]),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Turns long guide text into readable blocks: steps, bullets, headings
  /// and paragraphs. Also removes any Markdown symbols.
  class _GuideText extends StatelessWidget {
    final String text;
    const _GuideText({Key? key, required this.text}) : super(key: key);

    static final _numbered = RegExp(r'^(\d+)[.)]\s+(.*)$');
    static final _bullet = RegExp(r'^[-•*]\s+(.*)$');

    String _clean(String s) {
      return s
          .replaceAll(RegExp(r'\*{1,3}|_{2,}|`+'), '')
          .replaceAll(RegExp(r'^\s*#{1,6}\s*', multiLine: true), '')
          .replaceAll(RegExp(r'^\s*[-•]\s+', multiLine: true), '')
          .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
          .trim();
    }

    @override
    Widget build(BuildContext context) {
      final lines = text
          .split(RegExp(r'\r?\n'))
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();

      final children = <Widget>[];
      for (final raw in lines) {
        final numbered = _numbered.firstMatch(raw);
        final bullet = _bullet.firstMatch(raw);

        if (numbered != null) {
          children.add(_row(
            leading: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
              ),
              child: Text(numbered.group(1)!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  )),
            ),
            text: _clean(numbered.group(2)!),
          ));
        } else if (bullet != null) {
          children.add(_row(
            leading: const Padding(
              padding: EdgeInsets.only(top: 7, left: 9, right: 9),
              child: Icon(Icons.circle, size: 8, color: Colors.green),
            ),
            text: _clean(bullet.group(1)!),
          ));
        } else {
          final clean = _clean(raw);
          final isHeading = clean.endsWith(':') && clean.length < 50;
          children.add(Padding(
            padding: EdgeInsets.only(top: isHeading ? 10 : 0, bottom: 10),
            child: Text(
              clean,
              style: TextStyle(
                fontSize: isHeading ? 16 : 15,
                height: 1.55,
                fontWeight: isHeading ? FontWeight.w800 : FontWeight.w400,
                color: Colors.green[800],
              ),
            ),
          ));
        }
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
                style: const TextStyle(fontSize: 15, height: 1.5, color: Colors.green[800]),
              ),
            ),
          ],
        ),
      );
    }
  }

  // ───────────────────────── Helpers ─────────────────────────

  Widget _MetaPill({required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Colors.green[800], fontWeight: FontWeight.w800, fontSize: 13)),
    );
  }

  Widget _CategoryChip({required String label, required bool selected, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: Colors.green[100],
        labelStyle: TextStyle(
          color: selected ? Colors.green[800] : Colors.green[600],
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        backgroundColor: Colors.green[50],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: selected ? Colors.green[700]! : Colors.green[300]!),
        ),
      ),
    );
  }

  Widget _FilterSection({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.green[900],
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((option) {
            final isSelected = option == selected;
            return FilterChip(
              label: Text(option),
              selected: isSelected,
              onSelected: (selected) => onChanged(option),
              backgroundColor: Colors.green[50],
              selectedColor: Colors.green[100],
              checkmarkColor: Colors.green[700],
              labelStyle: TextStyle(
                color: isSelected ? Colors.green[800] : Colors.green[700],
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
              side: BorderSide(color: isSelected ? Colors.green[700]! : Colors.green[300]!),
            ),
          ),
        }).toList(),
      ),
    );
  }
}
