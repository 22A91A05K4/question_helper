import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final chatgptController = TextEditingController();
  final geminiController = TextEditingController();
  String selectedLanguage = 'Python'; // Default value

  final List<String> languages = [
    'Python',
    'Java',
    'JavaScript',
    'C++',
    'Dart',
  ];

  @override
  void initState() {
    super.initState();
    loadKeys();
    loadLanguage();
  }

  Future<void> loadKeys() async {
    final prefs = await SharedPreferences.getInstance();
    chatgptController.text = prefs.getString('chatgpt_key') ?? '';
    geminiController.text = prefs.getString('gemini_key') ?? '';
  }

  Future<void> loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    String? lang = prefs.getString('preferred_language');
    if (lang != null && lang.isNotEmpty) {
      setState(() {
        selectedLanguage = lang;
      });
    }
  }

  Future<void> saveKeys() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('chatgpt_key', chatgptController.text.trim());
    await prefs.setString('gemini_key', geminiController.text.trim());
    await prefs.setString('preferred_language', selectedLanguage.toLowerCase());
    Navigator.pop(context);
  }

  @override
  void dispose() {
    chatgptController.dispose();
    geminiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("API Key Settings")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: chatgptController,
              decoration: InputDecoration(labelText: 'ChatGPT API Key'),
            ),
            TextField(
              controller: geminiController,
              decoration: InputDecoration(labelText: 'Gemini API Key'),
            ),
            SizedBox(height: 20),
            Text(
              'Preferred Language:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            DropdownButton<String>(
              value: selectedLanguage,
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() {
                    selectedLanguage = newValue;
                  });
                }
              },
              items: languages.map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
            ),
            SizedBox(height: 20),
            ElevatedButton(onPressed: saveKeys, child: Text("Save")),
          ],
        ),
      ),
    );
  }
}
