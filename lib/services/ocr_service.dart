import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OCRService {
  static late final TextRecognizer _textRecognizer;
  static bool _initialized = false;

  static Future<void> init() async {
    if (!_initialized) {
      _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      _initialized = true;
    }
  }

  static Future<String> extractTextFromImage(File image) async {
    if (!_initialized) await init(); // safety check

    final inputImage = InputImage.fromFile(image);
    final RecognizedText recognizedText = await _textRecognizer.processImage(
      inputImage,
    );
    return recognizedText.text;
  }

  static void dispose() {
    _textRecognizer.close();
    _initialized = false;
  }
}
