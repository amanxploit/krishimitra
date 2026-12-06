import 'dart:async';

import 'package:flutter/material.dart';

import '../services/farming_tips_service.dart';
import '../theme/app_theme.dart';

/// Used by the Home screen's tips row too.
void showFarmingTipDetail(BuildContext context, FarmingTip tip) {
  showAppSheet(
    context,
    initialSize: 0.9,
    builder: (ctx, controller) => _TipDetail(tip: tip, controller: controller),
  );
}

class FarmingTipsScreen extends StatefulWidget {
  const FarmingTipsScreen({super.key});

  @override
  State<FarmingTipsScreen> createState() => _FarmingTipsScreenState();
}

class _FarmingTipsScreenState extends State<FarmingTipsScreen>
    with AutomaticKeepAliveClientMixin {
  static const List<String> _difficulties = [
    'All',
    'Very Easy',
    'Easy',
    'Medium',
    'Hard',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  List<FarmingTip> _tips = [];
  List<String> _categories = [];
  bool _loading = true;
  String? _error;

  String _query = '';
  String _category = 'All';
  String _difficulty = 'All';
  String _season = 'All';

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
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tips = await FarmingTipsService.getAllTips();
      if (!mounted) return;
      final cats = tips
          .map((t) => t.category)
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      setState(() {
        _tips = tips;
        _categories = cats;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load tips. Please try again.';
        _loading = false;
      });
    }
  }

  List<String> get _seasons {
    final s = _tips
        .map((t) => t.season)
        .where((x) => x.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['All', ...s];
  }

  int get _activeFilters =>
      (_difficulty != 'All' ? 1 : 0) + (_season != 'All' ? 1 : 0);

  List<FarmingTip> _matching({String? difficulty, String? season}) {
    final d = difficulty ?? _difficulty;
    final s = season ?? _season;
    final q = _query.trim().toLowerCase();
    return _tips.where((t) {
      if (_category != 'All' && t.category != _category) return false;
      if (d != 'All' && t.difficulty != d) return false;
      if (s != 'All' && t.season != s) return false;
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.description.toLowerCase().contains(q) ||
          t.category.toLowerCase().contains(q) ||
          t.tags.any((x) => x.toLowerCase().contains(q));
    }).toList();
  }

  IconData _iconForCategory(String category) {
    for (final t in _tips) {
      if (t.category == category) return t.icon;
    }
    return Icons.eco;
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value);
    });
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _debounce?.cancel();
    setState(() => _query = '');
  }

  void _clearAll() {
    _searchCtrl.clear();
    _debounce?.cancel();
    setState(() {
      _query = '';
      _category = 'All';
      _difficulty = 'All';
      _season = 'All';
    });
  }

  void _openFilters() {
    String d = _difficulty;
    String s = _season;
    final seasons = _seasons;

    showAppSheet(
      context,
      initialSize: 0.6,
      builder: (ctx, controller) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final count = _matching(difficulty: d, season: s).length;
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Filters',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setSheet(() {
                        d = 'All';
                        s = 'All';
                      }),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _ChoiceGroup(
                  title: 'Difficulty',
                  options: _difficulties,
                  selected: d,
                  onSelected: (v) => setSheet(() => d = v),
                ),
                const SizedBox(height: 16),
                _ChoiceGroup(
                  title: 'Season',
                  options: seasons,
                  selected: s,
                  onSelected: (v) => setSheet(() => s = v),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: count == 0
                        ? null
                        : () {
                            setState(() {
                              _difficulty = d;
                              _season = s;
                            });
                            Navigator.pop(ctx);
                          },
                    child: Text('Show $count tips'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final results = _matching();

    return AppTheme.wrap(
      Scaffold(
        appBar: AppBar(title: const Text('Farming tips')),
        body: Column(
          children: [
            _buildSearchRow(),
            _buildChips(),
            _buildCountRow(results.length),
            Expanded(child: _buildBody(results)),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchRow() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppColors.line),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search tips, crops, topics',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: _clearSearch,
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: border,
                enabledBorder: border,
                focusedBorder: border,
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilterButton(
            activeCount: _activeFilters,
            onPressed: _openFilters,
          ),
        ],
      ),
    );
  }

  Widget _buildChips() {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: [
          QuickChip(
            label: 'All tips',
            icon: Icons.apps,
            selected: _category == 'All',
            onTap: () => setState(() => _category = 'All'),
          ),
          for (final c in _categories)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: QuickChip(
                label: c,
                icon: _iconForCategory(c),
                selected: _category == c,
                onTap: () =>
                    setState(() => _category = _category == c ? 'All' : c),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCountRow(int count) {
    final hasFilters =
        _activeFilters > 0 || _query.isNotEmpty || _category != 'All';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _loading ? 'Loading…' : '$count ${count == 1 ? 'tip' : 'tips'}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted,
                ),
              ),
              const Spacer(),
              if (hasFilters)
                TextButton(
                  onPressed: _clearAll,
                  child: const Text('Clear all'),
                ),
            ],
          ),
          if (_activeFilters > 0)
            Wrap(
              spacing: 8,
              children: [
                if (_difficulty != 'All')
                  InputChip(
                    label: Text(_difficulty),
                    onDeleted: () => setState(() => _difficulty = 'All'),
                  ),
                if (_season != 'All')
                  InputChip(
                    label: Text(_season),
                    onDeleted: () => setState(() => _season = 'All'),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildBody(List<FarmingTip> results) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return EmptyState(
        icon: Icons.wifi_off,
        isError: true,
        title: 'Something went wrong',
        message: _error!,
        actionLabel: 'Try again',
        onAction: _load,
      );
    }
    if (results.isEmpty) {
      return EmptyState(
        icon: Icons.search_off,
        isError: false,
        title: 'No tips found',
        message: 'Try a different word or clear the filters.',
        actionLabel: 'Clear filters',
        onAction: _clearAll,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: results.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final tip = results[i];
          return _TipCard(
            tip: tip,
            onTap: () => showFarmingTipDetail(context, tip),
          );
        },
      ),
    );
  }
}

// ───────────────────────── widgets ─────────────────────────

class _ChoiceGroup extends StatelessWidget {
  const _ChoiceGroup({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options)
              ChoiceChip(
                label: Text(o),
                selected: selected == o,
                onSelected: (_) => onSelected(o),
              ),
          ],
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.deep),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.deep,
            ),
          ),
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({required this.tip, required this.onTap});

  final FarmingTip tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tip.color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(tip.icon, color: tip.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tip.category.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  tip.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tip.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.muted, height: 1.35),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Pill(icon: Icons.speed, text: tip.difficulty),
                    _Pill(icon: Icons.wb_sunny_outlined, text: tip.season),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: AppColors.muted),
        ],
      ),
    );
  }
}

class _TipDetail extends StatelessWidget {
  const _TipDetail({required this.tip, required this.controller});

  final FarmingTip tip;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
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
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tip.title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tip.subcategory.isEmpty
                        ? tip.category
                        : '${tip.category} • ${tip.subcategory}',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _InfoBox(icon: Icons.speed, label: 'Difficulty', value: tip.difficulty),
            const SizedBox(width: 8),
            _InfoBox(icon: Icons.wb_sunny_outlined, label: 'Season', value: tip.season),
            const SizedBox(width: 8),
            _InfoBox(icon: Icons.payments_outlined, label: 'Cost', value: tip.cost),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          tip.description,
          style: TextStyle(fontSize: 15, height: 1.5, color: AppColors.ink),
        ),
        const SizedBox(height: 20),
        Text(
          'Step-by-step guide',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        _GuideText(tip.detailedContent),
        if (tip.tags.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Related topics',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in tip.tags) _Pill(icon: Icons.tag, text: t),
            ],
          ),
        ],
      ],
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.tint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.deep),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders plain text with numbered steps, bullets and headings.
class _GuideText extends StatelessWidget {
  const _GuideText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final children = <Widget>[];
    for (final line in lines) {
      final numbered = RegExp(r'^(\d+)[.)]\s+(.*)$').firstMatch(line);
      final bullet = RegExp(r'^[-•*]\s+(.*)$').firstMatch(line);

      if (numbered != null) {
        children.add(_guideRow(
          leading: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Text(
              numbered.group(1)!,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          text: numbered.group(2)!,
        ));
      } else if (bullet != null) {
        children.add(_guideRow(
          leading: Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Icon(Icons.circle, size: 8, color: AppColors.primary),
          ),
          text: bullet.group(1)!,
        ));
      } else if (line.endsWith(':') ||
          (line == line.toUpperCase() && line.length < 40)) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(
            line,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.deep,
            ),
          ),
        ));
      } else {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            line,
            style: TextStyle(fontSize: 14.5, height: 1.5, color: AppColors.ink),
          ),
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _guideRow({required Widget leading, required String text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 26, child: leading),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14.5, height: 1.5, color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}