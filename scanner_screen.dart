import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'nutrition_screen.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> with WidgetsBindingObserver {
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _isCameraReady = false;
  bool _isAnalyzing = false;
  String _cameraErrorString = "";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  // Setup lenses dynamically
  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        setState(() {
          _cameraErrorString = "No camera hardware detected on device.";
        });
        return;
      }

      // Automatically select default back lens
      final backCamera = _cameras!.firstWhere(
            (cam) => cam.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras!.first,
      );

      _cameraController = CameraController(
        backCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      await _cameraController!.initialize();

      if (!mounted) return;

      setState(() {
        _isCameraReady = true;
      });
    } on CameraException catch (e) {
      setState(() {
        _cameraErrorString = "Camera Access Error: ${e.description ?? e.code}";
      });
    } catch (e) {
      setState(() {
        _cameraErrorString = "Failed to open back lens: $e";
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final CameraController? cameraController = _cameraController;

    if (cameraController == null || !cameraController.value.isInitialized) {
      return;
    }

    // Safely suspend hardware feed to reduce drain and prevent state crashes
    if (state == AppLifecycleState.inactive) {
      cameraController.dispose();
      setState(() {
        _isCameraReady = false;
      });
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  // Capture pixels, pass raw binary to Gemini 2.5 Flash for Multimodal analysis
  Future<void> _captureAndAnalyzeFood() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    if (_isAnalyzing) return;

    setState(() {
      _isAnalyzing = true;
    });

    try {
      // 1. Take a high-resolution snapshot
      final XFile imageFile = await _cameraController!.takePicture();

      // 2. Transcode file stream into raw byte array
      final Uint8List imageBytes = await imageFile.readAsBytes();

      // Read secret safely from your runtime variables
      const String apiKey = String.fromEnvironment('GEMINI_API_KEY', defaultValue: 'YOUR_SECRET_API_KEY_HERE');
      if (apiKey == 'YOUR_SECRET_API_KEY_HERE') {
        throw 'Gemini API Key is missing. Compile app with --dark-define or String.fromEnvironment configuration.';
      }

      // 3. Initiate Gemini Generative Model Client
      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: apiKey,
      );

      // 4. Draft clean, structured instruction specifying concrete JSON layout
      final prompt = '''
        You are an expert clinical dietitian scanner. Analyze the food item(s) in this snap.
        Provide a smart, precise estimation of caloric values and macronutrient parameters.
        
        You MUST respond strictly with a valid JSON block containing:
        {
          "foodName": "Identify food item clearly",
          "calories": 420.0,
          "protein": 18.0,
          "carbohydrates": 45.5,
          "fats": 12.5,
          "sugar": 5.0
        }

        Do NOT wrap JSON in markdown tags (like ```json). Return raw JSON bytes ONLY.
      ''';

      // 5. Query Multimodal Model
      final content = [
        Content.multi([
          TextPart(prompt),
          DataPart('image/jpeg', imageBytes),
        ])
      ];

      final response = await model.generateContent(content);
      final responseText = response.text;

      if (responseText == null || responseText.trim().isEmpty) {
        throw 'Failed to extract nutrition text from image.';
      }

      // 6. Clean strings & parse safely
      String cleanJson = responseText.replaceAll('```json', '').replaceAll('```', '').trim();
      final Map<String, dynamic> parsedNutrition = jsonDecode(cleanJson);

      if (!mounted) return;

      // 7. Route raw measurements forward and trigger presentation screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => NutritionScreen(
            nutritionData: parsedNutrition,
            scannedImageBytes: imageBytes,
          ),
        ),
      );
    } catch (e) {
      _showSnackbarError('AI Scanner failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  void _showSnackbarError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade800,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Food AI Scanner'),
        backgroundColor: Colors.teal.shade900,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          if (_isCameraReady && _cameraController != null)
            Center(
              child: AspectRatio(
                aspectRatio: _cameraController!.value.aspectRatio,
                child: CameraPreview(_cameraController!),
              ),
            )
          else if (_cameraErrorString.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 60, color: Colors.orangeAccent),
                    const SizedBox(height: 12),
                    Text(
                      _cameraErrorString,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            )
          else
            const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.tealAccent),
                  SizedBox(height: 16),
                  Text('Starting Live Camera Feed...', style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),

          if (_isCameraReady)
            Center(
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.tealAccent, width: 3),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Center(
                  child: Text(
                    'ALIGN NUTRITION PLATE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.tealAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ),
            ),

          if (_isAnalyzing)
            Container(
              color: Colors.black85,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.tealAccent),
                    SizedBox(height: 20),
                    Text(
                      'Analyzing nutritional macros with Gemini...',
                      style: TextStyle(color: Colors.tealAccent, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),

          if (_isCameraReady && !_isAnalyzing)
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: FloatingActionButton.large(
                  backgroundColor: Colors.tealAccent,
                  foregroundColor: Colors.teal.shade900,
                  onPressed: _captureAndAnalyzeFood,
                  child: const Icon(Icons.camera_alt, size: 36),
                ),
              ),
            )
        ],
      ),
    );
  }
}