import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Google Gemini AI Plant Diagnosis Service
/// Uses Gemini models with automatic fallback for rate limits and errors
class GeminiPlantService {
  /// Show a labelled demo result when no AI model can be reached.
  /// Set to false for a real release.
  static bool allowDemoFallback = true;

  // Models tried in order. `gemini-4-hydrogen` is on the free tier; the
  // others are used automatically when it is busy or its limit is reached.
  static const List<String> _modelNames = [
    'gemini-4-hydrogen',
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-2.5-flash-lite',
  ];

  static const Duration _perModelTimeout = Duration(seconds: 20);
  static const Duration _hedgeAfter = Duration(seconds: 7);
  static const Duration _totalBudget = Duration(seconds: 35);

  static String? _apiKey;
  static String? _lastGoodModel;
  static final Map<String, _ModelState> _states = {};
  static final Map<String, DiagnosisResult> _cache = {};

  // ───────────────────────── API key ─────────────────────────

  /// Call once when the screen opens so the first check is not delayed.
  static Future<void> warmUp() async {
    try {
      await _key();
    } catch (_) {}
  }

  static Future<String> _key() async {
    if (_apiKey != null) return _apiKey!;

    String env;
    try {
      env = await rootBundle.loadString('.env');
    } catch (_) {
      throw const DiagnosisException(
        '.env file not found. Add it to pubspec assets and put GEMINI_API_KEY=your_key inside.',
      );
    }

    for (final raw in env.split(RegExp(r'\r?\n'))) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final i = line.indexOf('=');
      if (i <= 0 || line.substring(0, i).trim() != 'GEMINI_API_KEY') continue;

      var v = line.substring(i + 1).trim();
      if (v.length >= 2 &&
          ((v.startsWith('"') && v.endsWith('"')) ||
              (v.startsWith("'") && v.endsWith("'")))) {
        v = v.substring(1, v.length - 1);
      }
      if (v.isNotEmpty && v != 'YOUR_GEMINI_API_KEY_HERE') {
        _apiKey = v;
        return v;
      }
    }
    throw const DiagnosisException(
      'GEMINI_API_KEY is missing in the .env file.',
    );
  }

  // ───────────────────────── Diagnose ─────────────────────────

  /// [locationHint] is optional text like
  /// "Pune, Maharashtra, India; 31°C, humidity 82%". It helps the AI pick
  /// products and advice that suit the place and season.
  static Future<DiagnosisResult> diagnosePlant(
    File imageFile, {
    String? locationHint,
  }) async {
    final bytes = await imageFile.readAsBytes();
    final cacheKey = _hash(bytes);

    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    try {
      final apiKey = await _key();
      final answer = await _raceModels(apiKey, bytes, locationHint)
          .timeout(_totalBudget);
      final result = _buildResult(answer.data, answer.model);
      _cache[cacheKey] = result;
      return result;
    } on DiagnosisException {
      // Wrong key, not a plant photo, etc. The person needs to see this.
      rethrow;
    } catch (e) {
      debugPrint('Gemini diagnosis failed: $e');
      if (allowDemoFallback) return _demoResult();
      throw DiagnosisException(_friendly(e));
    }
  }

  static String _friendly(Object e) {
    final t = e.toString();
    if (t.contains('No internet')) {
      return 'No internet connection. Connect and try again.';
    }
    return 'The AI is busy right now. Wait a minute and try again.';
  }

  // ───────────────────── Model racing / fallback ─────────────────────

  static List<String> _pickCandidates() {
    final now = DateTime.now();

    var list = _modelNames.where((m) {
      final s = _stateOf(m);
      return !s.disabled &&
          (s.blockedUntil == null || s.blockedUntil!.isBefore(now));
    }).toList();

    // Everything is on a break: try the ones that are not permanently off.
    if (list.isEmpty) {
      list = _modelNames.where((m) => !_stateOf(m).disabled).toList();
    }
    if (list.isEmpty) {
      for (final s in _states.values) {
        s.disabled = false;
      }
      list = List.of(_modelNames);
    }

    final last = _lastGoodModel;
    if (last != null && list.contains(last)) {
      list.remove(last);
      list.insert(0, last);
    }
    return list;
  }

  static Future<_Answer> _raceModels(
    String apiKey,
    Uint8List bytes,
    String? hint,
  ) {
    final candidates = _pickCandidates();
    final b64 = base64Encode(bytes);
    final done = Completer<_Answer>();
    final timers = <Timer>[];
    int started = 0;
    int failed = 0;

    void startNext() {
      if (done.isCompleted || started >= candidates.length) return;
      final model = candidates[started++];

      _callModel(model, apiKey, b64, hint).then((answer) {
        if (!done.isCompleted) done.complete(answer);
      }).catchError((Object e) {
        if (done.isCompleted) return;
        debugPrint('Model $model failed: $e');

        if (e is _ModelFailure && e.fatal) {
          done.completeError(DiagnosisException(e.message));
          return;
        }
        failed++;
        if (failed >= candidates.length) {
          done.completeError(e);
        } else {
          startNext(); // move on to the next model straight away
        }
      });

      // If this model is slow, start the next one in parallel.
      if (started < candidates.length) {
        timers.add(Timer(_hedgeAfter, startNext));
      }
    }

    startNext();
    return done.future.whenComplete(() {
      for (final t in timers) {
        t.cancel();
      }
    });
  }

  static Future<_Answer> _callModel(
    String model,
    String apiKey,
    String b64Image,
    String? hint,
  ) async {
    final st = _stateOf(model);
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );

    final body = {
      'systemInstruction': {
        'parts': [
          {'text': _systemPrompt}
        ]
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'inlineData': {'mimeType': 'image/jpeg', 'data': b64Image}
            },
            {'text': _userPrompt(hint)},
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'maxOutputTokens': 2048,
        // Low thinking = much faster. Dropped automatically if a model
        // does not accept it.
        if (!st.noThinking) 'thinkingConfig': {'thinkingLevel': 'low'},
      },
    };

    http.Response res;
    try {
      res = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: json.encode(body),
          )
          .timeout(_perModelTimeout);
    } on TimeoutException {
      st.blockFor(const Duration(seconds: 15));
      throw _ModelFailure('$model timed out');
    } on SocketException {
      throw _ModelFailure('No internet connection');
    } catch (e) {
      throw _ModelFailure('$model request failed: $e');
    }

    if (res.statusCode == 200) {
      final answer = _readAnswer(res.body, model);
      _lastGoodModel = model;
      return answer;
    }

    final code = res.statusCode;
    final lower = res.body.toLowerCase();

    // The key itself is wrong: no model will work, so stop right away.
    if ((code == 400 &&
            (lower.contains('api key not valid') ||
                lower.contains('api_key_invalid'))) ||
        code == 401 ||
        (code == 403 && lower.contains('api key'))) {
      throw _ModelFailure(
        'Your Gemini API key is not valid. Check GEMINI_API_KEY in the .env file.',
        fatal: true,
      );
    }

    // This model does not accept the thinking setting: retry without it.
    if (code == 400 && lower.contains('thinking') && !st.noThinking) {
      st.noThinking = true;
      return _callModel(model, apiKey, b64Image, hint);
    }

    if (code == 404 || code == 403) {
      st.disabled = true; // model not available for this key
    } else if (code == 429) {
      final perDay = lower.contains('perday') || lower.contains('per day');
      st.blockFor(perDay ? const Duration(minutes: 30) : const Duration(seconds: 45));
    } else if (code >= 500) {
      st.blockFor(const Duration(seconds: 20));
    }

    throw _ModelFailure('$model returned HTTP $code');
  }

  static _Answer _readAnswer(String responseBody, String model) {
    final data = json.decode(responseBody);
    final candidates = data is Map ? data['candidates'] : null;
    if (candidates is! List || candidates.isEmpty) {
      throw _ModelFailure('$model gave no answer');
    }

    final parts = candidates.first['content']?['parts'];
    final text = (parts is List)
        ? parts
            .where((p) => p is Map && p['thought'] != true && p['text'] != null)
            .map((p) => p['text'].toString())
            .join()
        : '';

    final map = _parseJson(text);
    if (map == null) throw _ModelFailure('$model gave an unreadable answer');
    return _Answer(map, model);
  }

  static Map<String, dynamic>? _parseJson(String raw) {
    var t = raw.trim();
    t = t.replaceFirst(RegExp(r'^```(?:json)?'), '').replaceFirst(RegExp(r'```$'), '').trim();

    try {
      final d = json.decode(t);
      if (d is Map<String, dynamic>) return d;
      if (d is List && d.isNotEmpty && d.first is Map) {
        return Map<String, dynamic>.from(d.first as Map);
      }
    } catch (_) {}

    final s = t.indexOf('{');
    final e = t.lastIndexOf('}');
    if (s >= 0 && e > s) {
      try {
        final d = json.decode(t.substring(s, e + 1));
        if (d is Map<String, dynamic>) return d;
      } catch (_) {}
    }
    return null;
  }

  static _ModelState _stateOf(String model) =>
      _states.putIfAbsent(model, () => _ModelState());

  // ───────────────────────── Prompt ─────────────────────────

  static const String _systemPrompt = '''
You are an expert plant pathologist helping small farmers in India.
Look at the photo and reply with ONE JSON object only. No markdown, no asterisks, no extra text.

Keys (use exactly these):
{
  "is_plant": true or false,
  "plant": "common crop name",
  "scientific_name": "scientific name of the plant",
  "problem": "name of the disease, pest or deficiency, or Healthy",
  "is_healthy": true or false,
  "severity": "Low" or "Medium" or "High",
  "confidence": integer 0 to 100,
  "symptoms": ["what is visible on the plant"],
  "cause": "one short sentence",
  "treatment": ["chemical treatment steps"],
  "organic_treatment": ["organic or natural treatment steps"],
  "prevention": ["how to stop it coming back"]
}

Rules:
- Use very simple words a farmer understands.
- Each list has at most 4 items. Each item is under 15 words.
- Write every treatment item as: "Product and strength @ dose per litre or hectare", for example "Spray Mancozeb 75% WP @ 2 g/litre". Use products sold in India.
- If you are not sure, lower the confidence. Never invent a disease for a healthy plant.
- If the photo is not a plant, set is_plant to false.
''';

  static String _userPrompt(String? hint) {
    final h = (hint ?? '').trim();
    return h.isEmpty
        ? 'Diagnose this plant.'
        : 'Diagnose this plant. Field location and weather today: $h. '
            'Prefer advice that suits this place and season.';
  }

  // ───────────────────────── Result building ─────────────────────────

  static DiagnosisResult _buildResult(Map<String, dynamic> j, String model) {
    if (j['is_plant'] == false) {
      throw const DiagnosisException(
        'This photo does not look like a plant. Take a close photo of a leaf or the affected part.',
      );
    }

    final plant = _text(j['plant'], 'Plant');
    final sci = _text(j['scientific_name'], plant);
    final problem = _text(j['problem'], 'Unknown problem');
    final healthy =
        j['is_healthy'] == true || problem.toLowerCase().contains('healthy');

    double conf = (j['confidence'] is num)
        ? (j['confidence'] as num).toDouble()
        : double.tryParse(
                '${j['confidence']}'.replaceAll('%', '').trim()) ??
            70;
    if (conf > 0 && conf <= 1) conf *= 100;
    if (conf < 0) conf = 0;
    if (conf > 100) conf = 100;

    PlantDisease? disease;
    if (!healthy) {
      final symptoms = _list(j['symptoms']);
      final treatment = _list(j['treatment']);
      final organic = _list(j['organic_treatment']);
      final prevention = _list(j['prevention']);

      disease = PlantDisease(
        name: problem,
        scientificName: sci,
        crop: plant,
        severity: _severity(_text(j['severity'], 'Medium')),
        symptoms: symptoms.isNotEmpty ? symptoms : ['Not clearly visible in the photo'],
        causes: _text(j['cause'], 'Not specified'),
        treatment: treatment.isNotEmpty
            ? treatment
            : ['Show the plant to your local agriculture officer before spraying'],
        prevention: prevention.isNotEmpty ? prevention : ['Keep the field clean and avoid water stress'],
        organicTreatment: organic.isNotEmpty ? organic : ['Spray neem oil 3% @ 5 ml/litre'],
        imageDescription: 'Analysed by Gemini AI',
      );
    }

    return DiagnosisResult(
      plantName: healthy ? sci : plant,
      commonName: healthy ? 'Healthy $plant' : problem,
      confidence: conf,
      family: 'AI Analysis',
      genus: 'Gemini',
      isRealData: true,
      source: 'Google Gemini ($model)',
      detectedDisease: disease,
    );
  }

  /// Removes Markdown (**bold**, bullets, headings) from AI text.
  static String _clean(String? s) {
    if (s == null) return '';
    return s
        .replaceAll(RegExp(r'\*{1,3}|_{2,}|`+'), '')
        .replaceAll(RegExp(r'^\s*#{1,6}\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-•]\s+', multiLine: true), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  static String _text(dynamic v, String fallback) {
    final s = _clean(v?.toString());
    return s.isEmpty ? fallback : s;
  }

  static List<String> _list(dynamic v, {int max = 5}) {
    final out = <String>[];
    final items = v is List
        ? v.map((e) => e?.toString() ?? '')
        : (v is String ? v.split(RegExp(r'\n|;')) : const <String>[]);
    for (final e in items) {
      final s = _clean(e);
      if (s.length > 2) out.add(s);
    }
    return out.take(max).toList();
  }

  static String _severity(String s) {
    final t = s.toLowerCase();
    if (t.contains('high') || t.contains('severe')) return 'High';
    if (t.contains('low') || t.contains('mild')) return 'Low';
    return 'Medium';
  }

  static String _hash(Uint8List b) {
    var h = 0x811c9dc5;
    for (var i = 0; i < b.length; i += 7) {
      h ^= b[i];
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return '${b.length}-$h';
  }

  // ───────────────────────── Offline demo ─────────────────────────

  /// Used only when no AI model can be reached and [allowDemoFallback] is on.
  /// It is NOT a real diagnosis and is marked with isRealData = false, so the
  /// screen shows a warning.
  static DiagnosisResult _demoResult() {
    final disease = PlantDisease(
      name: 'Tomato Leaf Curl Virus',
      scientificName: 'Solanum lycopersicum',
      crop: 'Tomato',
      severity: 'Medium',
      symptoms: [
        'Leaves curl upwards',
        'Yellowing of leaf edges',
        'Plant growth is stunted',
        'Fruits are small',
      ],
      causes: 'Spread by whitefly insects',
      treatment: [
        'Spray Imidacloprid 17.8% SL @ 0.3 ml/litre',
        'Remove and burn badly infected plants',
        'Put yellow sticky traps in the field',
      ],
      prevention: [
        'Use virus resistant varieties',
        'Cover nursery beds with nylon net',
        'Remove weeds around the field',
      ],
      organicTreatment: [
        'Spray neem seed kernel extract 5%',
        'Spray neem oil 3% @ 5 ml/litre',
      ],
      imageDescription: 'Offline demo',
    );

    return DiagnosisResult(
      plantName: 'Tomato',
      commonName: disease.name,
      confidence: 80,
      family: 'Demo',
      genus: 'Demo',
      isRealData: false,
      source: 'Offline demo (AI not reachable)',
      detectedDisease: disease,
    );
  }

  // ───────────────────────── Save / history ─────────────────────────

  /// Save diagnosis to local storage. [location] is optional and shows up in
  /// the history list.
  static Future<String> saveDiagnosis(
    DiagnosisResult result,
    File imageFile, {
    Map<String, dynamic>? location,
  }) async {
    final directory = await getApplicationDocumentsDirectory();
    final diagnosisDir = Directory('${directory.path}/diagnoses');
    if (!await diagnosisDir.exists()) {
      await diagnosisDir.create(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final imageCopy =
        await imageFile.copy('${diagnosisDir.path}/diagnosis_$timestamp.jpg');

    final diagnosisData = {
      'id': timestamp,
      'plantName': result.plantName,
      'commonName': result.commonName,
      'confidence': result.confidence,
      'source': result.source,
      'isRealData': result.isRealData,
      'date': DateTime.now().toIso8601String(),
      'imagePath': imageCopy.path,
      'disease': result.detectedDisease?.toJson(),
      'location': location,
    };

    final jsonFile = File('${diagnosisDir.path}/diagnosis_$timestamp.json');
    await jsonFile.writeAsString(json.encode(diagnosisData));

    return diagnosisData['id'].toString();
  }

  /// Get saved diagnosis history (newest first).
  static Future<List<Map<String, dynamic>>> getDiagnosisHistory() async {
    final directory = await getApplicationDocumentsDirectory();
    final diagnosisDir = Directory('${directory.path}/diagnoses');

    if (!await diagnosisDir.exists()) return [];

    final files = diagnosisDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    final history = <Map<String, dynamic>>[];

    for (final file in files) {
      try {
        final content = await file.readAsString();
        history.add(json.decode(content) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Error reading diagnosis file: $e');
      }
    }

    history.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    return history;
  }
}

// ───────────────────────── Helpers ─────────────────────────

/// Error with a message that is safe to show to the person.
class DiagnosisException implements Exception {
  final String message;
  const DiagnosisException(this.message);

  @override
  String toString() => message;
}

class _ModelFailure implements Exception {
  final String message;
  final bool fatal;
  _ModelFailure(this.message, {this.fatal = false});

  @override
  String toString() => message;
}

class _ModelState {
  DateTime? blockedUntil;
  bool disabled = false;
  bool noThinking = false;

  void blockFor(Duration d) => blockedUntil = DateTime.now().add(d);
}

class _Answer {
  final Map<String, dynamic> data;
  final String model;
  _Answer(this.data, this.model);
}

// ───────────────────────── Models ─────────────────────────

class DiagnosisResult {
  final String plantName;
  final String commonName;
  final double confidence;
  final String family;
  final String genus;
  final bool isRealData;
  final String source;
  final PlantDisease? detectedDisease;

  DiagnosisResult({
    required this.plantName,
    required this.commonName,
    required this.confidence,
    required this.family,
    required this.genus,
    required this.isRealData,
    required this.source,
    this.detectedDisease,
  });
}

class PlantDisease {
  final String name;
  final String scientificName;
  final String crop;
  final String severity;
  final List<String> symptoms;
  final String causes;
  final List<String> treatment;
  final List<String> prevention;
  final List<String> organicTreatment;
  final String imageDescription;

  PlantDisease({
    required this.name,
    required this.scientificName,
    required this.crop,
    required this.severity,
    required this.symptoms,
    required this.causes,
    required this.treatment,
    required this.prevention,
    required this.organicTreatment,
    required this.imageDescription,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'scientificName': scientificName,
      'crop': crop,
      'severity': severity,
      'symptoms': symptoms,
      'causes': causes,
      'treatment': treatment,
      'prevention': prevention,
      'organicTreatment': organicTreatment,
      'imageDescription': imageDescription,
    };
  }
}
