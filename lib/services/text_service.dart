import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class TextService {
  static String cleanLatexLikeText(String? input) {
    if (input == null) return '';
    String text = input;

    text = text.replaceAllMapped(
      RegExp(r'\\text\{(.*?)\}'),
      (m) => m.group(1)!,
    );
    text = text.replaceAllMapped(
      RegExp(r'\\frac\{([^{}]+)\}\{([^{}]+)\}'),
      (m) => '(${m.group(1)})/(${m.group(2)})',
    );

    text = text.replaceAll(r'\\', '\n');
    text = text.replaceAll(r'\n', '\n');
    text = text.replaceAll(r'\t', '    ');
    text = text.replaceAll(r'\$', r'$');
    text = text.replaceAll(r'\times', 'x');
    text = text.replaceAll(r'\div', '/');
    text = text.replaceAll(r'\sqrt', 'sqrt');
    text = text.replaceAll(r'\cdot', '*');
    text = text.replaceAll(r'\/', '/');
    text = text.replaceAll(r'\"', '"');
    text = text.replaceAll(RegExp(r'\\'), '');

    return text.trim();
  }

  static Map<String, String>? extractAptitudeAnswerAndExplanation(
    String? response,
  ) {
    if (response == null || response.isEmpty) return null;

    final regex = RegExp(
      r'(?i)(Answer|Correct (answer|option))\s*[:\-]?\s*([A-D])\s*(?:\n|\r\n?)([\s\S]*)',
      multiLine: true,
    );

    final match = regex.firstMatch(response);
    if (match != null && match.groupCount >= 4) {
      final optionLetter = match.group(3)!;
      String explanation = match.group(4) ?? '';

      return {'option': optionLetter, 'explanation': explanation.trim()};
    }

    return null;
  }
}
