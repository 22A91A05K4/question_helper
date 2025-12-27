import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class GeminiService {
  static Future<String> sendToGemini(String prompt) async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString('gemini_key');
    if (key == null || key.isEmpty) return '❌ No Gemini API Key found.';

    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=$key',
    );

    try {
      final res = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "contents": [
            {
              "parts": [
                {"text": prompt},
              ],
            },
          ],
        }),
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return data['candidates']?[0]?['content']?['parts']?[0]?['text']
                ?.toString()
                .trim() ??
            '❌ Empty response from Gemini.';
      } else {
        return '❌ Gemini API Error: ${res.statusCode}\n${res.body}';
      }
    } catch (e) {
      return '❌ Exception: $e';
    }
  }
}
