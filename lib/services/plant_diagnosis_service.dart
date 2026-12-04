import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'dart:io';

/// Plant Disease Diagnosis Service
/// Uses free PlantNet API for plant identification
/// Falls back to simulated diagnosis if API unavailable
class PlantDiagnosisService {
  static const String _plantnetBaseUrl = 'https://my-api.plantnet.org/v2/identify/all';
  
  // Get free API key from: https://my.plantnet.org/
  static const String _apiKey = 'demo'; // Replace with your PlantNet API key
  
  // Common plant diseases database for simulated diagnosis
  static final Map<String, PlantDisease> _diseaseDatabase = {
    'rice_blast': PlantDisease(
      name: 'Rice Blast',
      scientificName: 'Magnaporthe oryzae',
      crop: 'Rice',
      severity: 'High',
      symptoms: [
        'Diamond-shaped lesions on leaves',
        'Gray center with brown margin',
        'White heads (unfilled grains)',
        'Node blackening',
      ],
      causes: 'Fungal infection, favorable in humid conditions (25-30°C)',
      treatment: [
        'Spray Tricyclazole 75% WP @ 0.6g/liter',
        'Apply carbendazim 50% WP @ 1g/liter',
        'Use resistant varieties (IR 64, Swarna Sub1)',
        'Avoid excess nitrogen fertilizer',
      ],
      prevention: [
        'Proper spacing for air circulation',
        'Balanced fertilization',
        'Field sanitation',
        'Water management',
      ],
      organicTreatment: [
        'Spray neem oil 3% @ 5ml/liter',
        'Apply Pseudomonas fluorescens @ 10g/liter',
        'Use trichoderma-based biofungicide',
      ],
      imageDescription: 'Lesions on rice leaves',
    ),
    'cotton_bollworm': PlantDisease(
      name: 'Cotton Bollworm',
      scientificName: 'Helicoverpa armigera',
      crop: 'Cotton',
      severity: 'High',
      symptoms: [
        'Holes in bolls and squares',
        'Larvae inside bolls',
        'Frass (insect droppings) visible',
        'Boll drop',
      ],
      causes: 'Insect pest, active during flowering stage',
      treatment: [
        'Spray Emamectin benzoate 5% SG @ 200g/ha',
        'Apply Spinetoram 11.7% SC @ 170ml/ha',
        'Use pheromone traps for monitoring',
        'Release Trichogramma egg parasitoids',
      ],
      prevention: [
        'Early sowing',
        'Crop rotation',
        'Destroy crop residues',
        'Refugia with non-Bt cotton',
      ],
      organicTreatment: [
        'Spray neem oil 3% @ 5ml/liter',
        'Apply Bacillus thuringiensis @ 1kg/ha',
        'Use NPV (nucleopolyhedrovirus)',
      ],
      imageDescription: 'Damaged cotton bolls',
    ),
    'tomato_leaf_curl': PlantDisease(
      name: 'Tomato Leaf Curl Virus',
      scientificName: 'Begomovirus',
      crop: 'Tomato',
      severity: 'Medium',
      symptoms: [
        'Upward leaf curling',
        'Yellowing of leaves',
        'Stunted growth',
        'Reduced fruit size',
      ],
      causes: 'Transmitted by whitefly (Bemisia tabaci)',
      treatment: [
        'Control whitefly vector',
        'Remove infected plants',
        'Spray imidacloprid @ 0.3ml/liter',
        'Use yellow sticky traps',
      ],
      prevention: [
        'Use resistant varieties',
        'Seed treatment with imidacloprid',
        'Reflective mulch',
        'Destroy weed hosts',
      ],
      organicTreatment: [
        'Spray neem oil 3%',
        'Apply NSKE 5%',
        'Use yellow sticky traps',
      ],
      imageDescription: 'Curled tomato leaves',
    ),
    'wheat_rust': PlantDisease(
      name: 'Wheat Rust',
      scientificName: 'Puccinia triticina',
      crop: 'Wheat',
      severity: 'Medium',
      symptoms: [
        'Orange-brown pustules on leaves',
        'Yellow pustules (stripe rust)',
        'Black pustules (stem rust)',
        'Premature leaf drying',
      ],
      causes: 'Fungal infection, favorable in cool humid weather',
      treatment: [
        'Spray propiconazole 25% EC @ 1ml/liter',
        'Apply tebuconazole 25% WP @ 0.5g/liter',
        'Use resistant varieties (HD 3086, DBW 187)',
        'Timely sowing (Nov 1-15)',
      ],
      prevention: [
        'Resistant varieties',
        'Balanced fertilization',
        'Field sanitation',
        'Avoid excess nitrogen',
      ],
      organicTreatment: [
        'Spray neem oil 3%',
        'Apply Trichoderma harzianum',
        'Use bio-fungicides',
      ],
      imageDescription: 'Rust pustules on wheat leaves',
    ),
    'potato_blight': PlantDisease(
      name: 'Potato Late Blight',
      scientificName: 'Phytophthora infestans',
      crop: 'Potato',
      severity: 'High',
      symptoms: [
        'Dark brown/black leaf lesions',
        'White fungal growth on leaf underside',
        'Tuber rot',
        'Rapid plant collapse',
      ],
      causes: 'Oomycete pathogen, cool wet weather',
      treatment: [
        'Spray mancozeb 75% WP @ 2g/liter',
        'Apply chlorothalonil @ 2ml/liter',
        'Use resistant varieties (Kufri Jyoti, Kufri Sindhuri)',
        'Remove infected plants',
      ],
      prevention: [
        'Certified seed tubers',
        'Proper spacing',
        'Avoid overhead irrigation',
        'Field sanitation',
      ],
      organicTreatment: [
        'Spray Bordeaux mixture 1%',
        'Apply copper oxychloride',
        'Use bio-fungicides',
      ],
      imageDescription: 'Dark lesions on potato leaves',
    ),
  };

  /// Diagnose plant from image using PlantNet API
  static Future<DiagnosisResult> diagnosePlant(File imageFile) async {
    try {
      // Try PlantNet API first
      final result = await _diagnoseWithPlantNet(imageFile);
      if (result != null) {
        return result;
      }
    } catch (e) {
      print('PlantNet API error: $e');
    }

    // Fallback to simulated diagnosis
    return _simulateDiagnosis(imageFile);
  }

  /// Call PlantNet API for plant identification
  static Future<DiagnosisResult?> _diagnoseWithPlantNet(File imageFile) async {
    try {
      final uri = Uri.parse('$_plantnetBaseUrl?api-key=$_apiKey');
      
      final request = http.MultipartRequest('POST', uri);
      request.files.add(await http.MultipartFile.fromPath(
        'images',
        imageFile.path,
      ));
      request.fields['organs'] = 'leaf';

      final response = await request.send().timeout(const Duration(seconds: 30));
      
      if (response.statusCode == 200) {
        final responseBody = await response.stream.bytesToString();
        final data = json.decode(responseBody);
        
        if (data['results'] != null && data['results'].isNotEmpty) {
          final bestMatch = data['results'][0];
          final species = bestMatch['species'] ?? {};
          
          return DiagnosisResult(
            plantName: species['scientificNameWithoutAuthor'] ?? 'Unknown Plant',
            commonName: species['commonNames']?.first?.toString() ?? 'Unknown',
            confidence: (bestMatch['score'] ?? 0) * 100,
            family: species['family'] ?? 'Unknown',
            genus: species['genus'] ?? 'Unknown',
            isRealData: true,
            source: 'PlantNet API',
          );
        }
      }
    } catch (e) {
      print('PlantNet API call failed: $e');
    }
    return null;
  }

  /// Simulated diagnosis for demo purposes
  static DiagnosisResult _simulateDiagnosis(File imageFile) {
    // In a real app, this would analyze image features
    // For demo, we return a simulated result
    final diseases = _diseaseDatabase.values.toList();
    final disease = diseases[DateTime.now().millisecond % diseases.length];
    
    return DiagnosisResult(
      plantName: disease.scientificName,
      commonName: disease.name,
      confidence: 75.5,
      family: 'Simulated',
      genus: 'Demo',
      isRealData: false,
      source: 'Demo Diagnosis',
      detectedDisease: disease,
    );
  }

  /// Get disease information by name
  static PlantDisease? getDiseaseInfo(String diseaseName) {
    return _diseaseDatabase.values.firstWhere(
      (d) => d.name.toLowerCase() == diseaseName.toLowerCase(),
      orElse: () => _diseaseDatabase.values.first,
    );
  }

  /// Get all available diseases for reference
  static List<PlantDisease> getAllDiseases() {
    return _diseaseDatabase.values.toList();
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