import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class ChatGPTService {
  static Future<String> sendToChatGPT(String prompt) async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString('chatgpt_key');
    if (key == null || key.isEmpty) return '❌ No ChatGPT API Key found.';

    final url = Uri.parse('https://api.openai.com/v1/chat/completions');

    try {
      final res = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $key',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'gpt-4o-mini', // ✅ updated model
          'messages': [
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.7, // optional: controls randomness
        }),
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return data['choices']?[0]?['message']?['content']?.toString().trim() ??
            '❌ Empty response from ChatGPT.';
      } else {
        return '❌ ChatGPT API Error: ${res.statusCode}\n${res.body}';
      }
    } catch (e) {
      return '❌ Exception: $e';
    }
  }
}
