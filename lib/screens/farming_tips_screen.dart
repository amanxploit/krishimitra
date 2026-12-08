import 'dart:async';
import 'package:flutter/material.dart';
import '../services/farming_tips_service.dart';
import '../theme/app_theme.dart';
import '../screens/video_call_screen.dart';

/// Opens the tip detail sheet. Also used by the Home screen.
void showFarmingTipDetail(BuildContext context, FarmingTip tip) {
  showAppSheet(
    context,
    initialSize: 0.9,
    builder: (ctx, controller) => _TipDetail(tip: tip, controller: controller),
  );
}

class FarmingTipsScreen extends StatefulWidget {
  const FarmingTipsScreen({Key? key}) : super(key: key);

  @override
  State<FarmingTipsScreen> createState() => _FarmingTipsScreenState();
}

class _FarmingTipsScreenState extends State<FarmingTipsScreen>
    with AutomaticKeepAliveClientMixin {
  List<FarmingTip> _allTips = [];
  List<FarmingTip> _filtered = [];
  bool _loading = true;
  String? _error;

  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  String _category = 'All';
  String _difficulty = 'All';
  String _season = 'All';

  List<String> _categories = ['All'];
  List<String> _seasons = ['All'];
  final List<String> _difficulties = [
    'All',
    'Very Easy',
    'Easy',
    'Medium',
    'Hard',
  ];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _load() {
    try {
      final tips = FarmingTipsService.getAllTips();
      final seasons = tips.map((t) => t.season).toSet().toList()..sort();
      _allTips = tips;
      _categories = ['All', ...FarmingTipsService.getCategories()];
      _seasons = ['All', ...seasons];
      _error = null;
      _loading = false;
      _apply();
    } catch (e) {
      setState(() {
        _error = 'Could not load tips. Please try again.';
        _loading = false;
      });
    }
  }

  void _apply() {
    var list = _allTips;
    if (_category != 'All') {
      list = list.where((t) => t.category == _category).toList();
    }
    if (_difficulty != 'All') {
      list = list.where((t) => t.difficulty == _difficulty).toList();
    }
    if (_season != 'All') {
      list = list.where((t) => t.season == _season).toList();
    }
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((t) =>
              t.title.toLowerCase().contains(q) ||
              t.description.toLowerCase().contains(q) ||
              t.subcategory.toLowerCase().contains(q) ||
              t.tags.any((tag) => tag.toLowerCase().contains(q)))
          .toList();
    }
    setState(() => _filtered = list);
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _apply);
  }

  int get _activeFilters =>
      (_difficulty != 'All' ? 1 : 0) + (_season != 'All' ? 1 : 0);

  bool get _hasAnyFilter =>
      _category != 'All' || _activeFilters > 0 || _search.text.isNotEmpty;

  void _clearAll() {
    _search.clear();
    _category = 'All';
    _difficulty = 'All';
    _season = 'All';
    _apply();
  }

  void _askAgent() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoCallScreen(
          farmContext: {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppTheme.wrap(
      Scaffold(
        appBar: AppBar(
          title: const Text('Farming Tips'),
          actions: [
            IconButton(
              icon: const Icon(Icons.person_rounded),
              onPressed: _askAgent,
              tooltip: 'Talk to Agent',
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Search tips, crops, problems',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _search.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _search.clear();
                                  _onSearchChanged('');
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilterButton(
                    activeCount: _activeFilters,
                    onPressed: _showFilterSheet,
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final c = _categories[i];
                  return ChoiceChip(
                    label: Text(c),
                    selected: c == _category,
                    onSelected: (_) {
                      setState(() {
                        _category = c;
                        _apply();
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
                    '${_filtered.length} ${_filtered.length == 1 ? 'tip' : 'tips'}',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  const Spacer(),
                  if (_hasAnyFilter)
                    TextButton(
                      onPressed: _clearAll,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Clear all'),
                    ),
                ],
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 64, color: AppColors.red),
            const SizedBox(height: 16),
            Text(
              'Tips did not load',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.red[700]),
            ),
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: AppColors.red[600]), textAlign: TextAlign.center),
            const SizedBox(height: 24),
            ElevatedButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    }
    if (_filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_off_rounded, size: 64, color: _C.primary),
            const SizedBox(height: 16),
            Text('No tips found', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _C.primary)),
            const SizedBox(height: 8),
            Text('Try a different word or remove some filters.', style: TextStyle(color: _C.muted)),
            const SizedBox(height: 24),
            ElevatedButton(onPressed: _clearAll, child: const Text('Clear filters')),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async => _load(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _filtered.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) => _TipCard(tip: _filtered[i], onTap: () => showFarmingTipDetail(context, _filtered[i])),
      ),
    );
  }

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
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tip.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5, color: AppColors.muted, height: 1.35),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _MetaPill(text: tip.difficulty, color: Colors.orange),
                            _Pill(text: tip.season, color: Colors.blue),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTipDetail(BuildContext context, FarmingTip tip) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => _TipDetail(tip: tip),
    );
  }

  Widget _MetaPill({required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color)),
    );
  }

  Color _difficultyColor(String d) {
    switch (d.toLowerCase()) {
      case 'very easy':
      case 'easy':
        return Colors.green;
      case 'medium':
        return Colors.orange;
      case 'hard':
        return Colors.red;
      default:
        return Colors.blueGrey;
    }
  }
}
