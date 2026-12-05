import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/farming_tips_service.dart';
import '../services/gemini_plant_service.dart';
import '../services/field_context_service.dart';

class FarmingTipsScreen extends StatefulWidget {
  const FarmingTipsScreen({Key? key}) : super(key: key);

  @override
  State<FarmingTipsScreen> createState() => _FarmingTipsScreenState();
}

class _FarmingTipsScreenState extends State<FarmingTipsScreen> {
  final ImagePicker _picker = ImagePicker();

  File? _imageFile;
  DiagnosisResult? _result;
  bool _isDiagnosing = false;
  bool _saved = false;
  int _treatmentTab = 0;

  FarmLocation? _location;
  FieldWeather? _weather;
  LocationException? _locationError;
  bool _isLoading = true;

  List<FarmingTip> _allTips = [];
  List<FarmingTip> _filteredTips = [];

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  String _selectedCategory = 'All';
  String _selectedDifficulty = 'All';
  String _selectedSeason = 'All';

  List<String> _categories = ['All'];
  final List<String> _difficulties = ['All', 'Very Easy', 'Easy', 'Medium', 'Hard'];
  List<String> _seasons = ['All'];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadTips();
    _loadLocation();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _loadTips() {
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
        _errorMessage = 'Could not load tips. Please try again.';
        _isLoading = false;
      });
    }
  }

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
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c),
                      selected: c == _selectedCategory,
                      onSelected: (_) {
                        setState(() {
                          _selectedCategory = c;
                          _applyFilters();
                        });
                      },
                      backgroundColor: Colors.green[50],
                      selectedColor: Colors.green[100],
                      labelStyle: TextStyle(
                        color: c == _selectedCategory ? Colors.green[800] : Colors.green[600],
                        fontWeight: c == _selectedCategory ? FontWeight.bold : FontWeight.normal,
                      ),
                      side: BorderSide(color: c == _selectedCategory ? Colors.green[700]! : Colors.green[300]!),
                    ),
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
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.green));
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
              onPressed: _loadTips,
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
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green[700]),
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
      onRefresh: () async => _loadTips(),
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
            ],
          ),
        ),
      ),
    );
  }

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
            ],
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
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.green[900])),
          const SizedBox(height: 12),
          _GuideText(text: tip.detailedContent),
          if (tip.tags.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text('Related topics',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.green[900])),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in tip.tags) _MetaPill(text: tag, color: Colors.green[600]),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _GuideText({required String text}) {
    final _numbered = RegExp(r'^(\d+)[.)]\s+(.*)$');
    final _bullet = RegExp(r'^[-•*]\s+(.*)$');

    String _clean(String s) {
      return s
          .replaceAll(RegExp(r'\*{1,3}|_{2,}|`+'), '')
          .replaceAll(RegExp(r'^\s*#{1,6}\s*', multiLine: true), '')
          .replaceAll(RegExp(r'^\s*[-•]\s+', multiLine: true), '')
          .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
          .trim();
    }

    final lines = text.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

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
            color: Colors.green[800],
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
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
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.green[900]),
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
          },
        ).toList(),
      ],
    );
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? Colors.red[700] : Colors.green[700],
        ),
      );
  }

  void _snackWithSettings(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red[700],
          action: SnackBarAction(
            label: 'Settings',
            textColor: Colors.white,
            onPressed: openAppSettings,
          ),
        ),
      );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      if (source == ImageSource.camera) {
        final status = await Permission.camera.request();
        if (status.isPermanentlyDenied) {
          _snackWithSettings('Camera is blocked. Allow it in app settings to take photos.');
          return;
        }
        if (!status.isGranted) {
          _snack('Camera permission is needed to take a photo.', error: true);
          return;
        }
      }

      final XFile? photo = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (photo == null || !mounted) return;

      setState(() {
        _imageFile = File(photo.path);
        _result = null;
        _saved = false;
        _treatmentTab = 0;
      });
    } catch (e) {
      _snack('Could not open the photo. Please try again.', error: true);
    }
  }

  void _clearImage() {
    setState(() {
      _imageFile = null;
      _result = null;
      _saved = false;
    });
  }

  Future<void> _diagnosePlant() async {
    if (_imageFile == null || _isDiagnosing) return;

    setState(() {
      _isDiagnosing = true;
      _stepIndex = 0;
    });
    _stepTimer?.cancel();
    _stepTimer = Timer.periodic(const Duration(milliseconds: 1800), (_) {
      if (!mounted) return;
      setState(() => _stepIndex = (_stepIndex + 1) % _steps.length);
    });

    try {
      final result = await GeminiPlantService.diagnosePlant(_imageFile!);
      if (!mounted) return;
      setState(() {
        _result = result;
        _saved = false;
        _treatmentTab = 0;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _resultKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            alignment: 0.0,
          );
        }
      });
    } catch (e) {
      _snack('Could not check the plant. Check your internet and try again.',
          error: true);
    } finally {
      _stepTimer?.cancel();
      if (mounted) setState(() => _isDiagnosing = false);
    }
  }

  Future<void> _saveDiagnosis() async {
    if (_imageFile == null || _result == null) return;
    try {
      await GeminiPlantService.saveDiagnosis(_result!, _imageFile!);
      if (!mounted) return;
      setState(() => _saved = true);
      _snack('Saved. You can find it under past diagnoses.');
    } catch (e) {
      _snack('Could not save. Please try again.', error: true);
    }
  }

  Future<void> _viewHistory() async {
    final history = await GeminiPlantService.getDiagnosisHistory();
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, controller) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.green[200],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Past diagnoses',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.green[900],
                        )),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: history.isEmpty
                  ? _emptyHistory()
                  : ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: history.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _historyTile(history[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyHistory() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.history_rounded, size: 64, color: Colors.green),
            SizedBox(height: 12),
            Text('Nothing saved yet',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.green[900],
                )),
            SizedBox(height: 6),
            Text(
              'After a check, tap Save result and it will show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.green[600], fontSize: 14, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historyTile(Map<String, dynamic> item) {
    final disease = item['disease'] as Map<String, dynamic>?;
    final title = _clean((disease?['name'] ?? item['commonName'] ?? 'Unknown').toString());
    final crop = disease?['crop']?.toString();
    final severity = disease?['severity']?.toString();
    final imagePath = item['imagePath']?.toString();
    final location = (item['location'] is Map)
        ? (item['location']['label'] ?? '').toString()
        : '';
    final isReal = item['isRealData'] == true;
    final confidence = (item['confidence'] as num?)?.round();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: (imagePath != null && File(imagePath).existsSync())
                ? Image.file(File(imagePath),
                    width: 72, height: 72, fit: BoxFit.cover)
                : Container(
                    width: 72,
                    height: 72,
                    color: Colors.green[50],
                    child: const Icon(Icons.eco_rounded, color: Colors.green),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.green[900],
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (crop != null) crop,
                    if (confidence != null) '$confidence% sure',
                  ].join('  •  '),
                  style: const TextStyle(fontSize: 13, color: Colors.green[700]),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    _formatDate(item['date']?.toString()),
                    if (location.isNotEmpty) location,
                  ].join('  •  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: Colors.green[700]),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (severity != null)
                _pill(_severityText(severity), _severityColor(severity)),
              if (!isReal) ...[
                const SizedBox(height: 6),
                const Text('Demo',
                    style: TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.w800,
                        fontSize: 12),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final mm = d.minute.toString().padLeft(2, '0');
    final ampm = d.hour >= 12 ? 'PM' : 'AM';
    return '${d.day} ${months[d.month - 1]}, $h12:$mm $ampm';
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green[100]!),
      );

  Color _severityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return Colors.red[700]!;
      case 'medium':
        return Colors.amber[700]!;
      default:
        return Colors.green[700]!;
    }
  }

  String _severityText(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return 'High';
      case 'medium':
        return 'Medium';
      default:
        return 'Low';
    }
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
