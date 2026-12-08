import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/field_context_service.dart';
import '../services/gemini_plant_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'voice_call_screen.dart';

// Field-green palette. High contrast on purpose: farmers use this outdoors
// in bright sun, so text is dark on light and buttons are large.
class _C {
  static const primary = Color(0xFF2E7D32);
  static const dark = Color(0xFF1B5E20);
  static const tint = Color(0xFFE6F2E3);
  static const bg = Color(0xFFF2F6EF);
  static const ink = Color(0xFF1B261D);
  static const muted = Color(0xFF58675A);
  static const line = Color(0xFFD9E4D5);
  static const danger = Color(0xFFC62828);
  static const warn = Color(0xFFE65100);
  static const amber = Color(0xFFF2A900);
}

class PlantDiagnosisScreen extends StatefulWidget {
  const PlantDiagnosisScreen({Key? key}) : super(key: key);

  @override
  State<PlantDiagnosisScreen> createState() => _PlantDiagnosisScreenState();
}

class _PlantDiagnosisScreenState extends State<PlantDiagnosisScreen>
    with AutomaticKeepAliveClientMixin {
  final ImagePicker _picker = ImagePicker();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _resultKey = GlobalKey();

  File? _imageFile;
  DiagnosisResult? _result;
  bool _isDiagnosing = false;
  bool _saved = false;
  int _treatmentTab = 0; // 0 = standard, 1 = organic

  // Location + weather
  FarmLocation? _location;
  FieldWeather? _weather;
  LocationException? _locationError;
  bool _locationLoading = false;

  // Progress text while diagnosing
  static const _steps = [
    'Checking the photo…',
    'Looking at leaf spots and colour…',
    'Matching with known crop problems…',
    'Preparing treatment advice…',
  ];
  int _stepIndex = 0;
  Timer? _stepTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    GeminiPlantService.warmUp();
    _loadLocation();
    _recoverLostPhoto();
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  // ───────────────────────── Build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Theme(
      data: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _C.primary),
        scaffoldBackgroundColor: _C.bg,
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: _C.bg,
          foregroundColor: _C.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'Crop Doctor',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.support_agent_rounded),
              tooltip: 'Talk to expert',
              onPressed: _askExpert,
            ),
            IconButton(
              icon: const Icon(Icons.history_rounded),
              tooltip: 'Past diagnoses',
              onPressed: _viewHistory,
            ),
          ],
        ),
        body: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _buildLocationCard(),
            const SizedBox(height: 16),
            if (_imageFile == null) ...[
              _buildCaptureCard(),
              const SizedBox(height: 16),
              _buildTipsCard(),
            ] else
              _buildImageCard(),
            if (_result != null) ...[
              const SizedBox(height: 16),
              KeyedSubtree(key: _resultKey, child: _buildResult(_result!)),
            ],
          ],
        ),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  // ───────────────────── Location + weather ─────────────────────

  Widget _buildLocationCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_locationLoading)
            Row(
              children: const [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                SizedBox(width: 12),
                Text('Finding your field location…',
                    style: TextStyle(color: _C.muted, fontSize: 15)),
              ],
            )
          else if (_locationError != null)
            Row(
              children: [
                const Icon(Icons.location_off_rounded, color: _C.warn),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _locationError!.message,
                    style: const TextStyle(color: _C.ink, fontSize: 14, height: 1.35),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _fixLocation,
                  child: Text(_locationError!.actionLabel),
                ),
              ],
            )
          else if (_location != null)
            Row(
              children: [
                const Icon(Icons.location_on_rounded, color: _C.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _location!.shortLabel,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _C.ink,
                        ),
                      ),
                      if (_location!.state != null || _location!.country != null)
                        Text(
                          [
                            if (_location!.state != null) _location!.state!,
                            if (_location!.country != null) _location!.country!,
                          ].join(', '),
                          style: const TextStyle(color: _C.muted, fontSize: 13),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Update location',
                  icon: const Icon(Icons.my_location_rounded, color: _C.primary),
                  onPressed: _loadLocation,
                ),
              ],
            ),
          if (_weather != null && _location != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _weatherChip(Icons.thermostat_rounded, '${_weather!.temperatureC.round()}°C'),
                _weatherChip(Icons.water_drop_outlined, '${_weather!.humidity}% humidity'),
                _weatherChip(Icons.umbrella_outlined, '${_weather!.rainChance}% rain today'),
                _weatherChip(Icons.air_rounded, '${_weather!.windKmh.round()} km/h wind'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _weatherChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _C.tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _C.dark),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: _C.dark)),
        ],
      ),
    );
  }

  Future<void> _loadLocation() async {
    if (_locationLoading) return;
    setState(() {
      _locationLoading = true;
      _locationError = null;
    });

    try {
      final loc = await LocationService.getCurrentLocation();
      if (!mounted) return;
      setState(() => _location = loc);

      final weather = await WeatherService.fetch(loc.latitude, loc.longitude);
      if (!mounted) return;
      setState(() => _weather = weather);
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

  Future<void> _fixLocation() async {
    final err = _locationError;
    if (err == null) return;
    if (err.opensSettings) {
      await LocationService.openFixSettings(err.issue);
      // The person is now in system settings. Reload when they return.
      await Future.delayed(const Duration(seconds: 1));
    }
    _loadLocation();
  }

  // ───────────────────── Capture / image ─────────────────────

  Widget _buildCaptureCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_C.dark, _C.primary],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.eco_rounded, size: 44, color: Colors.white),
          ),
          const SizedBox(height: 18),
          const Text(
            'Is your crop sick?',
            style: TextStyle(
                color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Take a clear photo of the affected leaf and get treatment advice for your field.',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.white.withOpacity(0.88), fontSize: 15, height: 1.4),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 58,
            child: FilledButton.icon(
              onPressed: () => _pickImage(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_rounded),
              label: const Text('Take photo',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _C.dark,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: () => _pickImage(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Choose from gallery',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withOpacity(0.6), width: 1.5),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTipsCard() {
    const tips = <MapEntry<IconData, String>>[
      MapEntry(Icons.wb_sunny_outlined, 'Take the photo in daylight, not in shade'),
      MapEntry(Icons.center_focus_strong_outlined, 'Fill the frame with one affected leaf'),
      MapEntry(Icons.back_hand_outlined, 'Hold steady and keep the camera 15 to 20 cm away'),
      MapEntry(Icons.compare_outlined, 'Pick a leaf that shows both healthy and sick parts'),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('For a better result',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: _C.ink)),
          const SizedBox(height: 12),
          for (final t in tips)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(t.key, size: 22, color: _C.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(t.value,
                        style: const TextStyle(
                            fontSize: 14.5, color: _C.ink, height: 1.3)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildImageCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Image.file(
            _imageFile!,
            height: 280,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
          if (_isDiagnosing)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.62),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 44,
                      height: 44,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 4),
                    ),
                    const SizedBox(height: 20),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        _steps[_stepIndex],
                        key: ValueKey(_stepIndex),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Positioned(
              top: 10,
              right: 10,
              child: Material(
                color: Colors.black.withOpacity(0.55),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Remove photo',
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: _clearImage,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget? _buildBottomBar() {
    if (_imageFile == null) return null;

    final hasResult = _result != null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: _C.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: _isDiagnosing ? null : _clearImage,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(hasResult ? 'New photo' : 'Retake'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _C.primary,
                      side: const BorderSide(color: _C.primary, width: 1.6),
                      textStyle: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 6,
                child: SizedBox(
                  height: 54,
                  child: hasResult
                      ? FilledButton.icon(
                          onPressed: _saved ? null : _saveDiagnosis,
                          icon: Icon(_saved
                              ? Icons.check_circle_rounded
                              : Icons.bookmark_add_outlined),
                          label: Text(_saved ? 'Saved' : 'Save result'),
                          style: _filledStyle(),
                        )
                      : FilledButton.icon(
                          onPressed: _isDiagnosing ? null : _diagnosePlant,
                          icon: const Icon(Icons.search_rounded),
                          label: Text(_isDiagnosing ? 'Checking…' : 'Check my crop'),
                          style: _filledStyle(),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  ButtonStyle _filledStyle() => FilledButton.styleFrom(
        backgroundColor: _C.primary,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );

  // ───────────────────────── Result ─────────────────────────

  Widget _buildResult(DiagnosisResult r) {
    final d = r.detectedDisease;
    final healthy = d == null && r.commonName.toLowerCase().contains('healthy');
    final lowConfidence = r.confidence < 60;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!r.isRealData) ...[
          _notice(
            icon: Icons.science_outlined,
            color: _C.warn,
            title: 'Demo result, not a real diagnosis',
            message:
                'The online check could not be reached, so this is a sample. Do not spray anything based on it. Check your internet and try again.',
          ),
          const SizedBox(height: 12),
        ],
        _buildVerdictCard(r),
        if (lowConfidence && r.isRealData) ...[
          const SizedBox(height: 12),
          _notice(
            icon: Icons.help_outline_rounded,
            color: _C.amber,
            title: 'Not sure about this one',
            message:
                'Take another photo in daylight, closer to the affected leaf. If it still looks different, show the plant to your local agriculture officer.',
          ),
        ],
        if (d == null) ...[
          const SizedBox(height: 12),
          _notice(
            icon: healthy ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded,
            color: _C.primary,
            title: healthy ? 'Your plant looks healthy' : 'No specific disease found',
            message: healthy
                ? 'No disease or pest was seen in this photo. Keep checking the leaves every few days, especially after rain.'
                : 'We could identify the plant but not a disease. Take a close-up of the damaged part, or ask an expert before treating.',
          ),
        ] else ...[
          ..._buildAdvisorySection(d.name, d.causes),
          const SizedBox(height: 12),
          _buildTreatmentCard(d.treatment, d.organicTreatment),
          const SizedBox(height: 12),
          _expandCard(
            title: 'Check these signs on your plants',
            icon: Icons.fact_check_outlined,
            items: d.symptoms,
            initiallyExpanded: true,
          ),
          const SizedBox(height: 12),
          _expandCard(
            title: 'Why it happens',
            icon: Icons.help_center_outlined,
            items: [d.causes],
          ),
          const SizedBox(height: 12),
          _expandCard(
            title: 'How to stop it coming back',
            icon: Icons.shield_outlined,
            items: d.prevention,
          ),
          const SizedBox(height: 12),
          _buildSafetyCard(),
        ],
        const SizedBox(height: 12),
        _buildExpertCard(),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildVerdictCard(DiagnosisResult r) {
    final d = r.detectedDisease;
    final color = d != null ? _severityColor(d.severity) : _C.primary;
    final title = _clean(d?.name ?? r.commonName);
    final subtitle = _clean(d != null ? '${d.scientificName}  •  ${d.crop}' : r.plantName);
    final conf = r.confidence.clamp(0, 100).toDouble();
    final confLabel = conf >= 80
        ? 'High confidence'
        : conf >= 60
            ? 'Medium confidence'
            : 'Low confidence';

    return Container(
      decoration: _cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: color.withOpacity(0.12),
            child: Row(
              children: [
                Icon(
                  d != null ? Icons.warning_amber_rounded : Icons.eco_rounded,
                  color: color,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  d != null ? 'Likely problem found' : (r.commonName.toLowerCase().contains('healthy') ? 'Looks healthy' : 'Plant identified'),
                  style: TextStyle(
                      color: color, fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 26,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: _C.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                      fontSize: 14,
                      color: _C.muted,
                      fontStyle: FontStyle.italic),
                ),
                if (d != null) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _pill(
                        '${_severityText(d.severity)} risk',
                        color,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(confLabel,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _C.ink,
                            fontSize: 14)),
                    const Spacer(),
                    Text('${conf.toStringAsFixed(0)}%',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _C.ink,
                            fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: conf / 100,
                    minHeight: 8,
                    backgroundColor: _C.tint,
                    valueColor: AlwaysStoppedAnimation(
                      conf >= 80
                          ? _C.primary
                          : conf >= 60
                              ? _C.amber
                              : _C.warn,
                    ),
                  ),
                ),
                if (_location != null) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 16, color: _C.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('Checked for ${_location!.shortLabel}',
                            style: const TextStyle(
                                fontSize: 13, color: _C.muted)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAdvisorySection(String name, String causes) {
    final w = _weather;
    if (w == null) return const [];

    final text = '$name $causes'.toLowerCase();
    final fungal = ['fung', 'blight', 'rust', 'blast', 'oomycete', 'mildew']
        .any(text.contains);
    final advisories = WeatherService.buildAdvisories(w, fungal: fungal);

    return [
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.cloud_outlined, color: _C.primary),
                SizedBox(width: 8),
                Text('Today in your field',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _C.ink)),
              ],
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < advisories.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _advisoryTile(advisories[i]),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _advisoryTile(FieldAdvisory a) {
    late final Color c;
    late final IconData icon;
    switch (a.level) {
      case AdvisoryLevel.good:
        c = _C.primary;
        icon = Icons.check_circle_rounded;
        break;
      case AdvisoryLevel.caution:
        c = _C.warn;
        icon = Icons.error_outline_rounded;
        break;
      case AdvisoryLevel.bad:
        c = _C.danger;
        icon = Icons.block_rounded;
        break;
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.withOpacity(0.09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: c, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title,
                    style: TextStyle(
                        color: c, fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text(a.message,
                    style: const TextStyle(
                        color: _C.ink, fontSize: 14, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTreatmentCard(List<String> standard, List<String> organic) {
    final items = _treatmentTab == 0 ? standard : organic;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.healing_rounded, color: _C.primary),
              SizedBox(width: 8),
              Text('What to do',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800, color: _C.ink)),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                    value: 0,
                    label: Text('Standard'),
                    icon: Icon(Icons.science_outlined)),
                ButtonSegment(
                    value: 1,
                    label: Text('Organic'),
                    icon: Icon(Icons.eco_outlined)),
              ],
              selected: {_treatmentTab},
              onSelectionChanged: (s) => setState(() => _treatmentTab = s.first),
            ),
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < items.length; i++)
            _treatmentStep(i + 1, items[i], highlight: i == 0),
          const SizedBox(height: 4),
          Text(
            'Always read the product label for dose and waiting time before harvest.',
            style: const TextStyle(fontSize: 12.5, color: _C.muted, height: 1.35),
          ),
        ],
      ),
    );
  }

  /// Splits "Spray Tricyclazole 75% WP @ 0.6g/liter" into a name and a dose.
  Widget _treatmentStep(int n, String text, {bool highlight = false}) {
    final clean = _clean(text);
    final at = clean.indexOf('@');
    final name = at > 0 ? clean.substring(0, at).trim() : clean;
    final dose = at > 0 ? clean.substring(at + 1).trim() : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlight ? _C.tint : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: highlight ? _C.primary : _C.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlight ? _C.primary : _C.line,
              shape: BoxShape.circle,
            ),
            child: Text('$n',
                style: TextStyle(
                    color: highlight ? Colors.white : _C.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (highlight)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 2),
                    child: Text('Start with this',
                        style: TextStyle(
                            color: _C.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ),
                Text(name,
                    style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: _C.ink,
                        height: 1.3)),
                if (dose != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _C.dark,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('Dose: $dose',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _expandCard({
    required String title,
    required IconData icon,
    required List<String> items,
    bool initiallyExpanded = false,
  }) {
    return Container(
      decoration: _cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: ThemeData(
          useMaterial3: true,
          dividerColor: Colors.transparent,
          colorScheme: ColorScheme.fromSeed(seedColor: _C.primary),
        ),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          leading: Icon(icon, color: _C.primary),
          title: Text(title,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: _C.ink)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in items.map(_clean).where((e) => e.isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Icon(Icons.circle, size: 7, color: _C.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(item,
                          style: const TextStyle(
                              fontSize: 15, color: _C.ink, height: 1.4)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSafetyCard() {
    return _notice(
      icon: Icons.health_and_safety_outlined,
      color: _C.warn,
      title: 'Stay safe when spraying',
      message:
          'Wear gloves, a mask and full sleeves. Do not spray against the wind. Keep children and animals away, and wash hands well after.',
    );
  }

    Widget _buildExpertCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _C.dark,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.support_agent_rounded,
                  color: Colors.white, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Want to be sure?',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      'Talk to our crop expert. It has seen this result and can explain the medicine, dose and what to do next. You can also call the Kisan Call Centre on 1800-180-1551 (toll free).',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: _askExpert,
              icon: const Icon(Icons.call_rounded),
              label: const Text('Talk to expert about this',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _C.dark,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: _C.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(message,
                    style: const TextStyle(
                        color: _C.ink, fontSize: 14, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _C.line),
      );

  /// AI text often contains Markdown (**bold**, bullets, #). Remove it so
  /// farmers never see stray asterisks.
  String _clean(String? text) {
    if (text == null) return '';
    return text
        .replaceAll(RegExp(r'\*{1,3}|_{2,}|`+'), '')
        .replaceAll(RegExp(r'^\s*#{1,6}\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-•]\s+', multiLine: true), '')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .trim();
  }

  Color _severityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return _C.danger;
      case 'medium':
        return _C.warn;
      default:
        return _C.primary;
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

  // ───────────────────────── Actions ─────────────────────────

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? _C.danger : _C.dark,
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

      // Save flag before opening camera - helps recover if app gets killed
      if (source == ImageSource.camera) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('pending_camera', true);
      }

      final XFile? photo = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 70,
      );
      
      // Clear the pending flag since we successfully got back from camera
      if (source == ImageSource.camera) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('pending_camera', false);
      }
      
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

  /// Android may kill the app while the camera is open. When the app comes
  /// back, the photo is waiting here.
  Future<void> _recoverLostPhoto() async {
    if (!mounted) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getBool('pending_camera') ?? false;
      if (!pending) return;

      final LostDataResponse response = await _picker.retrieveLostData();
      final XFile? photo = response.file;
      if (photo == null || !mounted) return;

      setState(() {
        _imageFile = File(photo.path!);
        _result = null;
        _saved = false;
        _treatmentTab = 0;
      });

      // Clear the pending flag since we recovered
      await prefs.setBool('pending_camera', false);

      if (mounted) {
        _snack('Your photo is back. Tap Check my crop.');
      }
    } catch (_) {}
  }

  void _snackWithSettings(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _C.danger,
          action: SnackBarAction(
            label: 'Settings',
            textColor: Colors.white,
            onPressed: openAppSettings,
          ),
        ),
      );
  }

  void _clearImage() {
    setState(() {
      _imageFile = null;
      _result = null;
      _saved = false;
    });
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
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
      final result = await GeminiPlantService.diagnosePlant(
        _imageFile!,
        locationHint: _locationHint(),
      ).timeout(const Duration(seconds: 45));
      if (!mounted) return;
      setState(() {
        _result = result;
        _saved = false;
        _treatmentTab = 0;
      });

      // Scroll so the answer is on screen without hunting for it.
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
    } on DiagnosisException catch (e) {
      _snack(e.message, error: true);
    } on TimeoutException {
      _snack('This is taking too long. Check your internet and try again.',
          error: true);
    } catch (e) {
      _snack('Could not check the plant. Check your internet and try again.',
          error: true);
    } finally {
      _stepTimer?.cancel();
      if (mounted) setState(() => _isDiagnosing = false);
    }
  }

  String? _locationHint() {
    final l = _location;
    if (l == null) return null;
    final w = _weather;
    final weather = w == null
        ? ''
        : '; ${w.temperatureC.round()}°C, humidity ${w.humidity}%, rain chance ${w.rainChance}%';
    return '${l.fullLabel}$weather';
  }

  
    /// Everything the voice expert needs to know about this plant.
  Map<String, dynamic> _callContext() {
    final ctx = <String, dynamic>{};

    final l = _location;
    if (l != null) {
      ctx['location'] = l.fullLabel;
      if (l.state != null) ctx['state'] = l.state;
    }

    final w = _weather;
    if (w != null) {
      ctx['temperature_c'] = w.temperatureC.round();
      ctx['humidity_percent'] = w.humidity;
      ctx['rain_chance_percent'] = w.rainChance;
      ctx['wind_kmh'] = w.windKmh.round();
    }

    final r = _result;
    if (r == null) {
      ctx['diagnosis_status'] = 'The farmer has not checked a plant photo yet.';
      return ctx;
    }

    final d = r.detectedDisease;
    ctx['diagnosis'] = <String, dynamic>{
      'is_real_result': r.isRealData,
      'plant': _clean(r.plantName),
      'common_name': _clean(r.commonName),
      'confidence_percent': r.confidence.round(),
      if (d != null) ...{
        'disease': _clean(d.name),
        'scientific_name': _clean(d.scientificName),
        'crop': _clean(d.crop),
        'severity': d.severity,
        'causes': _clean(d.causes),
        'symptoms': d.symptoms.map(_clean).toList(),
        'standard_treatment': d.treatment.map(_clean).toList(),
        'organic_treatment': d.organicTreatment.map(_clean).toList(),
        'prevention': d.prevention.map(_clean).toList(),
      } else
        'disease': 'none detected',
    };
    return ctx;
  }

  void _askExpert() {
    final r = _result;
    final topic = r == null
        ? null
        : _clean(r.detectedDisease?.name ?? r.commonName);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VoiceCallScreen(
          farmContext: _callContext(),
          topic: topic,
        ),
      ),
    );
  }

  Future<void> _saveDiagnosis() async {
    if (_imageFile == null || _result == null) return;
    try {
      await GeminiPlantService.saveDiagnosis(
        _result!,
        _imageFile!,
        location: _location?.toJson(),
      );
      if (!mounted) return;
      setState(() => _saved = true);
      _snack('Diagnosis saved! Tap History icon to view past results.');
    } catch (e) {
      _snack('Could not save. Please try again.', error: true);
    }
  }

  // ───────────────────────── History ─────────────────────────

  Future<void> _viewHistory() async {
    try {
      final history = await GeminiPlantService.getDiagnosisHistory();
      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: _C.bg,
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
                  color: _C.line,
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
                              color: _C.ink)),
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
  } catch (e) {
    if (!mounted) return;
    _snack('Could not load history: $e', error: true);
  }
}

  Widget _emptyHistory() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.history_rounded, size: 48, color: _C.muted),
            SizedBox(height: 12),
            Text('Nothing saved yet',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: _C.ink)),
            SizedBox(height: 6),
            Text(
              'After a check, tap Save result and it will show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _C.muted, fontSize: 14, height: 1.4),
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
                    color: _C.tint,
                    child: const Icon(Icons.eco_rounded, color: _C.primary),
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
                        color: _C.ink)),
                const SizedBox(height: 2),
                Text(
                  [
                    if (crop != null) crop,
                    if (confidence != null) '$confidence% sure',
                  ].join('  •  '),
                  style: const TextStyle(fontSize: 13, color: _C.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    _formatDate(item['date']?.toString()),
                    if (location.isNotEmpty) location,
                  ].join('  •  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: _C.muted),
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
                        color: _C.warn,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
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
}