import 'dart:async';
import 'package:flutter/material.dart';
import '../services/farming_tips_service.dart';
import '../theme/app_theme.dart';
import 'video_call_screen.dart';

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
    setState(() {}); // refresh the clear icon right away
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

  void _askExpert() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const VideoCallScreen()),
    );
  }

  IconData _categoryIcon(String c) {
    final s = c.toLowerCase();
    if (c == 'All') return Icons.apps_rounded;
    if (s.contains('soil')) return Icons.landscape_rounded;
    if (s.contains('water') || s.contains('irrig')) return Icons.water_drop_rounded;
    if (s.contains('pest') || s.contains('disease')) return Icons.bug_report_rounded;
    if (s.contains('seed') || s.contains('plant')) return Icons.grass_rounded;
    if (s.contains('fert') || s.contains('organic')) return Icons.compost_rounded;
    if (s.contains('harvest') || s.contains('storage')) return Icons.inventory_2_rounded;
    return Icons.eco_rounded;
  }

  void _openFilters() {
    var difficulty = _difficulty;
    var season = _season;

    showAppSheet(
      context,
      initialSize: 0.7,
      builder: (ctx, controller) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filter tips',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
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
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  _ChoiceGroup(
                    title: 'Difficulty',
                    options: _difficulties,
                    selected: difficulty,
                    onChanged: (v) => setSheet(() => difficulty = v),
                  ),
                  const SizedBox(height: 24),
                  _ChoiceGroup(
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
                      _difficulty = difficulty;
                      _season = season;
                      Navigator.pop(ctx);
                      _apply();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AppTheme.wrap(
      Scaffold(
        appBar: AppBar(
          title: const Text('Farming tips'),
          actions: [
            IconButton(
              icon: const Icon(Icons.support_agent_rounded),
              tooltip: 'Talk to expert',
              onPressed: _askExpert,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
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
                  const SizedBox(width: 10),
                  FilterButton(
                    activeCount: _activeFilters,
                    onPressed: _openFilters,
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
                  return QuickChip(
                    label: c,
                    icon: _categoryIcon(c),
                    selected: c == _category,
                    onTap: () {
                      _category = c;
                      _apply();
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: Row(
                children: [
                  Text(
                    '${_filtered.length} ${_filtered.length == 1 ? 'tip' : 'tips'}',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w700,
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
      return Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_error != null) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        isError: true,
        title: 'Tips did not load',
        message: _error!,
        actionLabel: 'Try again',
        onAction: _load,
      );
    }
    if (_filtered.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        isError: false,
        title: 'No tips found',
        message: 'Try a different word or remove some filters.',
        actionLabel: 'Clear filters',
        onAction: _clearAll,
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
        itemBuilder: (context, i) => _TipCard(
          tip: _filtered[i],
          onTap: () => showFarmingTipDetail(context, _filtered[i]),
        ),
      ),
    );
  }
}

// ───────────────────────── widgets ─────────────────────────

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

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const _Pill({required this.text, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    final fg = Color.lerp(color, Colors.black, 0.35) ?? color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  final FarmingTip tip;
  final VoidCallback onTap;
  const _TipCard({required this.tip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: tip.color.withAlpha(32),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(tip.icon, color: tip.color, size: 27),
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
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tip.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.muted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Pill(
                      text: tip.difficulty,
                      color: _difficultyColor(tip.difficulty),
                      icon: Icons.speed_rounded,
                    ),
                    _Pill(
                      text: tip.season,
                      color: Colors.blue,
                      icon: Icons.wb_sunny_outlined,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _ChoiceGroup extends StatelessWidget {
  final String title;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;
  const _ChoiceGroup({
    required this.title,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options)
              ChoiceChip(
                label: Text(o),
                selected: o == selected,
                onSelected: (_) => onChanged(o),
                selectedColor: AppColors.primary.withAlpha(40),
                labelStyle: TextStyle(
                  color: o == selected ? AppColors.deep : AppColors.ink,
                  fontWeight: o == selected ? FontWeight.w800 : FontWeight.w500,
                ),
                side: BorderSide(
                  color: o == selected ? AppColors.primary : AppColors.line,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _TipDetail extends StatelessWidget {
  final FarmingTip tip;
  final ScrollController controller;
  const _TipDetail({required this.tip, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: tip.color.withAlpha(32),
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
                      color: AppColors.ink,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${tip.category}  •  ${tip.subcategory}',
                    style: TextStyle(fontSize: 13.5, color: AppColors.muted),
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
            _Pill(
              text: tip.difficulty,
              color: _difficultyColor(tip.difficulty),
              icon: Icons.speed_rounded,
            ),
            _Pill(
              text: tip.season,
              color: Colors.blue,
              icon: Icons.wb_sunny_outlined,
            ),
            _Pill(
              text: tip.cost,
              color: Colors.amber,
              icon: Icons.currency_rupee_rounded,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.tint,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            tip.description,
            style: TextStyle(
              fontSize: 15.5,
              height: 1.5,
              color: AppColors.ink,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'How to do it',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        _GuideText(text: tip.detailedContent),
        if (tip.tags.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'Related topics',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in tip.tags)
                _Pill(text: tag, color: AppColors.primary),
            ],
          ),
        ],
      ],
    );
  }
}

/// Turns plain / lightly-markdown text into headings, numbered steps,
/// bullets and paragraphs.
class _GuideText extends StatelessWidget {
  final String text;
  const _GuideText({required this.text});

  static final RegExp _numbered = RegExp(r'^(\d+)[.)]\s+(.*)$');
  static final RegExp _bullet = RegExp(r'^[-•*]\s+(.*)$');

  static String _strip(String s) => s
      .replaceAll(RegExp(r'\*{1,3}|_{2,}|`+'), '')
      .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
      .trim();

  @override
  Widget build(BuildContext context) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final children = <Widget>[];

    for (final raw in lines) {
      if (raw.startsWith('#')) {
        final t = _strip(raw.replaceFirst(RegExp(r'^#{1,6}\s*'), ''));
        if (t.isNotEmpty) children.add(_heading(t));
        continue;
      }

      final num = _numbered.firstMatch(raw);
      if (num != null) {
        final t = _strip(num.group(2)!);
        if (t.isNotEmpty) children.add(_step(num.group(1)!, t));
        continue;
      }

      final bul = _bullet.firstMatch(raw);
      if (bul != null) {
        final t = _strip(bul.group(1)!);
        if (t.isNotEmpty) children.add(_bulletRow(t));
        continue;
      }

      final t = _strip(raw);
      if (t.isEmpty) continue;
      if (t.endsWith(':') && t.length <= 50) {
        children.add(_heading(t.substring(0, t.length - 1)));
      } else {
        children.add(_paragraph(t));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _heading(String t) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Text(
          t,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: AppColors.deep,
          ),
        ),
      );

  Widget _paragraph(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          t,
          style: TextStyle(fontSize: 14.5, height: 1.5, color: AppColors.ink),
        ),
      );

  Widget _step(String n, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                n,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  t,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.5,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _bulletRow(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                t,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.5,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      );
}
