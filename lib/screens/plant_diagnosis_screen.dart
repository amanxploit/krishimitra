import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/gemini_plant_service.dart';

class PlantDiagnosisScreen extends StatefulWidget {
  const PlantDiagnosisScreen({Key? key}) : super(key: key);

  @override
  State<PlantDiagnosisScreen> createState() => _PlantDiagnosisScreenState();
}

class _PlantDiagnosisScreenState extends State<PlantDiagnosisScreen>
    with AutomaticKeepAliveClientMixin {
  File? _imageFile;
  DiagnosisResult? _diagnosisResult;
  bool _isDiagnosing = false;
  late final ImagePicker _picker;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _picker = ImagePicker();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.green[50],
      appBar: AppBar(
        title: const Text(
          'Plant Disease Diagnosis',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: _viewHistory,
            tooltip: 'Diagnosis History',
          ),
        ],
      ),
      body: Column(
        children: [
          // Image Section - takes remaining space
          Expanded(
            flex: 3,
            child: _imageFile == null
                ? _buildUploadSection()
                : _buildImageSection(),
          ),
          
          // Action Buttons - Fixed at bottom, always visible
          _buildActionButtons(),
          
          // Diagnosis Result - appears below buttons when available
          if (_diagnosisResult != null)
            Expanded(
              flex: 2,
              child: _buildDiagnosisResult(),
            ),
        ],
      ),
    );
  }

  Widget _buildUploadSection() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: Colors.green[100],
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.camera_alt,
              size: 50,
              color: Colors.green[700],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Take Photo of Plant',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.green[900],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Capture leaf or plant image for disease diagnosis',
            style: TextStyle(
              fontSize: 14,
              color: Colors.green[600],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Text(
            '📷 Tap camera button below to start',
            style: TextStyle(
              fontSize: 16,
              color: Colors.green[700],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageSection() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            margin: const EdgeInsets.all(16),
            width: double.infinity,
            height: 280,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green[300]!),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(_imageFile!, fit: BoxFit.cover),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info, size: 16, color: Colors.green[700]),
                const SizedBox(width: 8),
                Text(
                  'Ready for diagnosis',
                  style: TextStyle(
                    color: Colors.green[700],
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Fixed action buttons - always visible at bottom
  Widget _buildActionButtons() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: _imageFile == null
          ? _buildTakePhotoButton()
          : Row(
              children: [
                Expanded(
                  child: _buildDiagnoseButton(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildRetakeButton(),
                ),
              ],
            ),
    );
  }

  Widget _buildTakePhotoButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _takePhoto,
        icon: const Icon(Icons.camera_alt, size: 20),
        label: const Text(
          'Take Photo',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green[700],
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 4,
        ),
      ),
    );
  }

  Widget _buildDiagnoseButton() {
    return SizedBox(
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _isDiagnosing ? null : _diagnosePlant,
        icon: _isDiagnosing
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.analytics, size: 20),
        label: Text(
          _isDiagnosing ? 'Diagnosing...' : 'Diagnose Plant',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green[700],
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 4,
        ),
      ),
    );
  }

  Widget _buildRetakeButton() {
    return SizedBox(
      height: 56,
      child: OutlinedButton.icon(
        onPressed: _retakePhoto,
        icon: const Icon(Icons.camera_alt, size: 20),
        label: const Text(
          'Retake',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.green[700],
          side: BorderSide(color: Colors.green[700]!, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildDiagnosisResult() {
    final result = _diagnosisResult!;
    final disease = result.detectedDisease;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Result Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.green[600]!, Colors.green[800]!],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      result.isRealData ? Icons.check_circle : Icons.info,
                      color: Colors.green[100],
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      result.isRealData ? 'AI Analysis (Real)' : 'Demo Mode',
                      style: TextStyle(
                        color: Colors.green[100],
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  result.commonName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  result.plantName,
                  style: TextStyle(
                    color: Colors.green[100],
                    fontSize: 16,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.thumb_up, size: 16, color: Colors.green[100]),
                    const SizedBox(width: 4),
                    Text(
                      '${result.confidence.toStringAsFixed(0)}% Confidence',
                      style: TextStyle(
                        color: Colors.green[100],
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(Icons.local_florist, size: 16, color: Colors.green[100]),
                    const SizedBox(width: 4),
                    Text(
                      result.source,
                      style: TextStyle(
                        color: Colors.green[100],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          if (disease != null) ...[
            // Disease Details Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _getSeverityColor(disease.severity).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.warning,
                            color: _getSeverityColor(disease.severity),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                disease.name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${disease.scientificName} • ${disease.crop}',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.green[600],
                                ),
                              ),
                              Text(
                                'Severity: ${disease.severity}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _getSeverityColor(disease.severity),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildSection('Symptoms', disease.symptoms, Icons.bug_report),
                    const SizedBox(height: 12),
                    _buildSection('Causes', [disease.causes], Icons.info_outline),
                    const SizedBox(height: 12),
                    _buildSection('Treatment', disease.treatment, Icons.medication),
                    const SizedBox(height: 12),
                    _buildSection('Prevention', disease.prevention, Icons.shield),
                    const SizedBox(height: 12),
                    _buildSection('Organic Treatment', disease.organicTreatment, Icons.eco),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Save Button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _saveDiagnosis,
                icon: const Icon(Icons.save, size: 20),
                label: const Text(
                  'Save Diagnosis',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[700],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 4,
                ),
              ),
            ),
          ],
          
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSection(String title, List<String> items, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: Colors.green[700]),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.green[900],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...items.map((item) => Padding(
          padding: const EdgeInsets.only(left: 24, bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '• ',
                style: TextStyle(color: Colors.green[600]),
              ),
              Expanded(
                child: Text(
                  item,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.green[800],
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        )).toList(),
      ],
    );
  }

  Color _getSeverityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return Colors.red[700]!;
      case 'medium':
        return Colors.amber[700]!;
      default:
        return Colors.green[700]!;
    }
  }

  Future<void> _takePhoto() async {
    try {
      // Request camera permission first
      final cameraStatus = await Permission.camera.request();
      
      if (cameraStatus == PermissionStatus.denied) {
        // Try requesting again
        final status = await Permission.camera.request();
        if (status == PermissionStatus.denied) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Camera permission is required to take photos'),
              backgroundColor: Colors.red[700],
            ),
          );
          return;
        }
      } else if (cameraStatus == PermissionStatus.permanentlyDenied) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Camera permission permanently denied. Please enable in app settings.'),
            backgroundColor: Colors.red[700],
          ),
        );
        return;
      } else if (cameraStatus == PermissionStatus.restricted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Camera is restricted on this device'),
            backgroundColor: Colors.red[700],
          ),
        );
        return;
      }

      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 70,
      );
      
      if (photo != null) {
        setState(() {
          _imageFile = File(photo.path);
          _diagnosisResult = null;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Camera error: $e'),
          backgroundColor: Colors.red[700],
        ),
      );
    }
  }

  Future<void> _retakePhoto() async {
    setState(() {
      _imageFile = null;
      _diagnosisResult = null;
    });
  }

  Future<void> _diagnosePlant() async {
    if (_imageFile == null) return;
    
    setState(() => _isDiagnosing = true);
    
    try {
      final result = await GeminiPlantService.diagnosePlant(_imageFile!);
      setState(() {
        _diagnosisResult = result;
        _isDiagnosing = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Diagnosis complete: ${result.commonName}'),
          backgroundColor: Colors.green[700],
        ),
      );
    } catch (e) {
      setState(() => _isDiagnosing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Diagnosis failed: $e'),
          backgroundColor: Colors.red[700],
        ),
      );
    }
  }

  Future<void> _saveDiagnosis() async {
    if (_imageFile == null || _diagnosisResult == null) return;
    
    try {
      final id = await GeminiPlantService.saveDiagnosis(
        _diagnosisResult!,
        _imageFile!,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Diagnosis saved (ID: $id)'),
          backgroundColor: Colors.green[700],
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Save failed: $e'),
          backgroundColor: Colors.red[700],
        ),
      );
    }
  }

  Future<void> _viewHistory() async {
    final history = await GeminiPlantService.getDiagnosisHistory();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.6,
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Diagnosis History',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: history.isEmpty
                  ? const Center(child: Text('No diagnosis history'))
                  : ListView.builder(
                      itemCount: history.length,
                      itemBuilder: (context, index) {
                        final item = history[index];
                        return ListTile(
                          leading: const Icon(Icons.local_florist, color: Colors.green),
                          title: Text(item['commonName'] ?? 'Unknown'),
                          subtitle: Text(
                            '${item['plantName'] ?? ''} • ${item['source'] ?? ''}',
                            style: TextStyle(fontSize: 12, color: Colors.green[600]),
                          ),
                          trailing: Text(
                            item['isRealData'] == true ? 'Live' : 'Demo',
                            style: TextStyle(
                              color: item['isRealData'] == true ? Colors.green : Colors.orange,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}