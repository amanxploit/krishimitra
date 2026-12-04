import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:path_provider/path_provider.dart';

/// Google Gemini AI Plant Diagnosis Service
/// Uses Gemini models with automatic fallback for rate limits and errors
class GeminiPlantService {
  // API Key loaded from .env file (GEMINI_API_KEY)
  // Create .env file with: GEMINI_API_KEY=your_key_here
  static String? _apiKey;

  static Future<void> _initApiKey() async {
    if (_apiKey == null) {
      // Load .env from Flutter assets (works on Android)
      final envContent = await rootBundle.loadString('.env');
      final lines = envContent.split('\n');
      for (final line in lines) {
        if (line.contains('=') && !line.startsWith('#')) {
          final parts = line.split('=');
          if (parts[0].trim() == 'GEMINI_API_KEY') {
            _apiKey = parts.skip(1).join('=').trim();
            break;
          }
        }
      }
      if (_apiKey == null || _apiKey == 'YOUR_GEMINI_API_KEY_HERE') {
        throw Exception(
          'GEMINI_API_KEY not found in .env file. '
          'Please create .env file with: GEMINI_API_KEY=your_key_here',
        );
      }
    }
  }

  // List of Gemini models to try in order (fallback chain)
  // If one model returns 503 or rate limit, automatically tries next
  static final List<String> _modelNames = [
    'gemini-1.5-flash-latest',
    'gemini-1.5-flash',
    'gemini-1.5-pro-latest',
    'gemini-1.5-pro',
    'gemini-1.0-pro',
    'gemini-pro',
    'gemini-flash-latest',
    'gemini-flash-lite-latest',
  ];

  static int _currentModelIndex = 0;

  /// Get current model name
  static String get _currentModelName => _modelNames[_currentModelIndex];

  /// Create a GenerativeModel instance with current model
  static GenerativeModel _createModel() {
    return GenerativeModel(
      model: _currentModelName,
      apiKey: _apiKey!,
      generationConfig: GenerationConfig(
        temperature: 0.3,
        topP: 0.8,
        topK: 40,
        maxOutputTokens: 2048,
      ),
    );
  }

  /// Switch to next model in the list (cyclic)
  static void _switchToNextModel() {
    _currentModelIndex = (_currentModelIndex + 1) % _modelNames.length;
  }

  /// Reset to first model
  static void _resetModelIndex() {
    _currentModelIndex = 0;
  }

  /// Diagnose plant from image using Gemini AI with automatic model fallback
  static Future<DiagnosisResult> diagnosePlant(File imageFile) async {
    await _initApiKey();

    final imageBytes = await imageFile.readAsBytes();

    final content = [
      Content.multi([
        TextPart('''
You are an expert plant pathologist and agriculture expert. Analyze this plant image carefully and provide a comprehensive diagnosis.

Please provide the following information in a structured format:

1. PLANT NAME: Identify the plant species (common name and scientific name if possible)
2. DISEASE NAME: If disease detected, name the disease (or write "Healthy Plant" if no disease)
3. SEVERITY: Rate as Low / Medium / High
4. SYMPTOMS: List all visible symptoms
5. CAUSES: What causes this condition
6. TREATMENT: Chemical treatment options with specific dosages
7. ORGANIC TREATMENT: Natural/organic treatment options
8. PREVENTION: How to prevent this in future
9. CONFIDENCE: Your confidence percentage (0-100%)

Format your response clearly with bullet points. Be specific and practical for a farmer to understand and act upon.
'''),
        DataPart('image/jpeg', imageBytes),
      ]),
    ];

    // Try each model up to 2 times
    for (int attempt = 0; attempt < _modelNames.length * 2; attempt++) {
      try {
        final model = _createModel();
        final response = await model.generateContent(content);
        final text = response.text ?? 'No diagnosis available';

        return _parseGeminiResponse(text, imageFile);
      } catch (e) {
        final errorMsg = e.toString();

        // Check if it's a 503 or rate limit error
        if (errorMsg.contains('503') ||
            errorMsg.contains('Too much use') ||
            errorMsg.contains('rate limit') ||
            errorMsg.contains('quota') ||
            errorMsg.contains('429')) {
          // Switch to next model
          _switchToNextModel();

          // If we've tried all models, wait a bit and retry from first
          if (_currentModelIndex == 0) {
            await Future.delayed(const Duration(seconds: 3));
          }

          continue;
        } else {
          // Non-retryable error
          throw Exception('Gemini API error: $errorMsg');
        }
      }
    }

    throw Exception('All Gemini models are currently unavailable. Please try again later.');
  }

  /// Parse Gemini response into structured DiagnosisResult
  static DiagnosisResult _parseGeminiResponse(String text, File imageFile) {
    // Extract plant name
    String plantName = _extractField(text, ['PLANT NAME:', 'Plant Name:', 'plant name:']);
    if (plantName.isEmpty) plantName = 'Analyzed Plant';

    // Extract common name
    String commonName = _extractField(text, ['DISEASE NAME:', 'Disease Name:', 'disease name:']);
    if (commonName.isEmpty) commonName = 'Plant Diagnosis';

    // Extract severity
    String severity = _extractField(text, ['SEVERITY:', 'Severity:', 'severity:']);
    if (severity.isEmpty) severity = 'Medium';

    // Extract confidence
    double confidence = _extractConfidence(text);

    // Extract symptoms, causes, treatment, prevention, organic treatment
    List<String> symptoms = _extractList(text, ['SYMPTOMS:', 'Symptoms:']);
    List<String> causes = _extractList(text, ['CAUSES:', 'Causes:']);
    List<String> treatment = _extractList(text, ['TREATMENT:', 'Treatment:']);
    List<String> organicTreatment = _extractList(text, ['ORGANIC TREATMENT:', 'Organic Treatment:']);
    List<String> prevention = _extractList(text, ['PREVENTION:', 'Prevention:']);

    // Create disease object
    PlantDisease? disease;
    if (commonName.toLowerCase() != 'healthy plant' && commonName.toLowerCase() != 'plant diagnosis') {
      disease = PlantDisease(
        name: commonName,
        scientificName: plantName,
        crop: plantName,
        severity: severity,
        symptoms: symptoms,
        causes: causes.isNotEmpty ? causes.first : 'Not specified',
        treatment: treatment,
        prevention: prevention,
        organicTreatment: organicTreatment,
        imageDescription: 'Analyzed via Gemini AI',
      );
    }

    return DiagnosisResult(
      plantName: plantName,
      commonName: commonName,
      confidence: confidence,
      family: 'AI Analysis',
      genus: 'Gemini',
      isRealData: true,
      source: 'Google Gemini AI ($_currentModelName)',
      detectedDisease: disease,
    );
  }

  /// Extract a single field value from text
  static String _extractField(String text, List<String> keywords) {
    for (final keyword in keywords) {
      final index = text.indexOf(keyword);
      if (index != -1) {
        final after = text.substring(index + keyword.length);
        final nextNewline = after.indexOf('\n');
        if (nextNewline != -1) {
          return after.substring(0, nextNewline).trim();
        } else {
          return after.trim();
        }
      }
    }
    return '';
  }

  /// Extract confidence percentage from text
  static double _extractConfidence(String text) {
    final patterns = [
      RegExp(r'(\d+(?:\.\d+)?)%'),
      RegExp(r'confidence[:\s]*(\d+(?:\.\d+)?)', caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        return double.tryParse(match.group(1) ?? '85') ?? 85.0;
      }
    }
    return 85.0; // Default confidence
  }

  /// Extract a list of items from text section
  static List<String> _extractList(String text, List<String> keywords) {
    final items = <String>[];

    for (final keyword in keywords) {
      final index = text.indexOf(keyword);
      if (index != -1) {
        final after = text.substring(index + keyword.length);

        // Find end of this section (next keyword or end of text)
        final nextKeywords = [
          'SYMPTOMS:', 'CAUSES:', 'TREATMENT:', 'ORGANIC', 'PREVENTION:',
          'CONFIDENCE:', 'Symptoms:', 'Causes:', 'Treatment:', 'Organic',
          'Prevention:', 'Confidence:'
        ];
        int endIndex = after.length;

        for (final nextKey in nextKeywords) {
          final nextIdx = after.indexOf(nextKey);
          if (nextIdx != -1 && nextIdx < endIndex) {
            endIndex = nextIdx;
          }
        }

        final section = after.substring(0, endIndex);

        // Parse bullet points or lines
        final lines = section.split('\n');
        for (final line in lines) {
          final trimmed = line.trim();
          if (trimmed.isNotEmpty &&
              trimmed != keyword &&
              !trimmed.startsWith('-') &&
              trimmed.length > 3) {
            // Remove bullet markers
            final clean = trimmed.replaceAll(RegExp(r'^[-•*]\s*'), '');
            if (clean.isNotEmpty) {
              items.add(clean);
            }
          }
        }

        if (items.isNotEmpty) break;
      }
    }

    // If no items found, try to extract from sentences
    if (items.isEmpty) {
      for (final keyword in keywords) {
        final index = text.indexOf(keyword);
        if (index != -1) {
          final after = text.substring(index + keyword.length);
          final sentences = after.split(RegExp(r'[.!?]'));
          for (final sentence in sentences) {
            final trimmed = sentence.trim();
            if (trimmed.length > 10) {
              items.add(trimmed);
            }
          }
          break;
        }
      }
    }

    return items.isNotEmpty ? items : ['Not specified'];
  }

  /// Save diagnosis to local storage
  static Future<String> saveDiagnosis(DiagnosisResult result, File imageFile) async {
    final directory = await getApplicationDocumentsDirectory();
    final diagnosisDir = Directory('${directory.path}/diagnoses');
    if (!await diagnosisDir.exists()) {
      await diagnosisDir.create(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final imageCopy = await imageFile.copy('${diagnosisDir.path}/diagnosis_$timestamp.jpg');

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
    };

    final jsonFile = File('${diagnosisDir.path}/diagnosis_$timestamp.json');
    await jsonFile.writeAsString(json.encode(diagnosisData));

    return diagnosisData['id'].toString();
  }

  /// Get saved diagnosis history
  static Future<List<Map<String, dynamic>>> getDiagnosisHistory() async {
    final directory = await getApplicationDocumentsDirectory();
    final diagnosisDir = Directory('${directory.path}/diagnoses');

    if (!await diagnosisDir.exists()) {
      return [];
    }

    final files = diagnosisDir.listSync().whereType<File>().toList();
    final history = <Map<String, dynamic>>[];

    for (final file in files) {
      try {
        final content = await file.readAsString();
        history.add(json.decode(content));
      } catch (e) {
        print('Error reading diagnosis file: $e');
      }
    }

    // Sort by date descending
    history.sort((a, b) => (b['date'] ?? '').compareTo(a['date'] ?? ''));
    return history;
  }
}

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