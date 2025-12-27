import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/monokai-sublime.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/camera_screen.dart';
import '../../../../services/ocr_service.dart';
import '../../../../services/chatgpt_service.dart';
import '../../../../services/gemini_service.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  String? extractedText;
  String? chatgptResponse;
  String? geminiResponse;
  bool isLoading = false;
  String? errorMessage;
  String selectedMode = 'Coding';
  File? selectedImage;
  int selectedResponseTab = 0;

  // Separate loading states for both responses
  bool isChatGPTLoading = false;
  bool isGeminiLoading = false;

  // Animation controllers
  late AnimationController _pulseController;
  late AnimationController _slideController;
  late AnimationController _rotateController;
  late Animation<double> _pulseAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _rotateAnimation;

  // Processing stats
  int totalProcessed = 0;
  double avgProcessingTime = 0;
  String lastProcessingTime = '';

  String preferredLanguage =
      'python'; // default language for syntax highlighting

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _loadPreferredLanguage();
  }

  Future<void> _loadPreferredLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    String? lang = prefs.getString(
      'preferred_language',
    ); // Retrieves the stored string

    if (lang != null && lang.trim().isNotEmpty) {
      setState(() {
        // Ensure consistency: convert to lowercase if your logic uses lowercase
        preferredLanguage = lang.trim().toLowerCase();
      });
    } else {
      // If nothing found, it retains the initial 'python' default,
      // or you could explicitly set it:
      setState(() {
        preferredLanguage = 'python'; // Ensure default is applied if not found
      });
    }
  }

  void _initAnimations() {
    _pulseController = AnimationController(
      duration: Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _slideController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );

    _rotateController = AnimationController(
      duration: Duration(seconds: 1),
      vsync: this,
    );

    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _slideAnimation = Tween<Offset>(begin: Offset(0, 1), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _slideController, curve: Curves.elasticOut),
        );

    _rotateAnimation = Tween<double>(begin: 0, end: 2 * pi).animate(
      CurvedAnimation(parent: _rotateController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _slideController.dispose();
    _rotateController.dispose();
    super.dispose();
  }

  String cleanLatexLikeText(String? input) {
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

  /// Extracts the correct option letter and explanation for aptitude answers.
  /// Looks for patterns like:
  /// "Answer: A" or "Correct answer: A"
  /// Then splits the response into the correct option letter and the explanation text.
  ///
  /// If no correct option found, returns null.
  Map<String, String>? extractAptitudeAnswerAndExplanation(String? response) {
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

  Future<void> _pickImage(ImageSource source) async {
    final stopwatch = Stopwatch()..start();
    final prefs = await SharedPreferences.getInstance();
    String? lang = prefs.getString('preferred_language');
    if (lang == null) {
      lang = 'python';
    }
    preferredLanguage = lang;

    if (source == ImageSource.camera) {
      // Navigate to the CameraScreen
      final imageFile = await Navigator.push<File?>(
        context,
        MaterialPageRoute(builder: (context) => CameraScreen()),
      );

      if (imageFile == null) return; // If no image is returned, exit the method

      setState(() {
        isLoading = true;
        selectedImage = imageFile; // Use the image returned from CameraScreen
        extractedText = null;
        chatgptResponse = null;
        geminiResponse = null;
        errorMessage = null;
        selectedResponseTab = 0;
        isChatGPTLoading = false;
        isGeminiLoading = false;
      });
    } else {
      // Use ImagePicker for gallery
      final picked = await ImagePicker().pickImage(source: source);
      if (picked == null) return;

      setState(() {
        isLoading = true;
        selectedImage = File(picked.path);
        extractedText = null;
        chatgptResponse = null;
        geminiResponse = null;
        errorMessage = null;
        selectedResponseTab = 0;
        isChatGPTLoading = false;
        isGeminiLoading = false;
      });
    }

    // Start animations
    _rotateController.repeat();
    _slideController.reset();

    try {
      final text = await OCRService.extractTextFromImage(selectedImage!);
      extractedText = text;

      // Copy extracted text to clipboard with haptic feedback
      HapticFeedback.mediumImpact();
      Clipboard.setData(ClipboardData(text: text));

      // Show confirmation message to user
      _showCustomSnackBar('Extracted text copied to clipboard!', Colors.green);

      // Create mode-specific system prompts
      String systemPrompt = '';
      if (selectedMode == 'Coding') {
        systemPrompt = '''You are a professional coding assistant.
Given the following code problem or snippet, only provide the complete code solution in the user's preferred programming language ($preferredLanguage). Do not add explanations or comments.''';
      } else if (selectedMode == 'Aptitude') {
        systemPrompt =
            '''You are a math expert helping students solve aptitude questions.
Provide a clear answer consisting of two parts separated by a newline:
Answer: <CorrectOption>
Explanation: <Detailed step-by-step solution>''';
      }

      final finalPrompt = "$systemPrompt\n\nUser Question:\n$text";

      // Set loading states for both responses
      setState(() {
        isChatGPTLoading = true;
        isGeminiLoading = true;
        errorMessage = null;
      });

      // Send to both models asynchronously, update state as each completes
      ChatGPTService.sendToChatGPT(finalPrompt)
          .then((response) {
            setState(() {
              chatgptResponse = cleanLatexLikeText(response);
              isChatGPTLoading = false;
              // Start slide animation when first response arrives
              if (_slideController.status != AnimationStatus.forward &&
                  _slideController.status != AnimationStatus.completed) {
                _slideController.forward();
              }
            });
          })
          .catchError((e) {
            setState(() {
              errorMessage = 'ChatGPT processing failed: $e';
              isChatGPTLoading = false;
              if (_slideController.status != AnimationStatus.forward &&
                  _slideController.status != AnimationStatus.completed) {
                _slideController.forward();
              }
            });
          });

      GeminiService.sendToGemini(finalPrompt)
          .then((response) {
            setState(() {
              geminiResponse = cleanLatexLikeText(response);
              isGeminiLoading = false;
              if (_slideController.status != AnimationStatus.forward &&
                  _slideController.status != AnimationStatus.completed) {
                _slideController.forward();
              }
            });
          })
          .catchError((e) {
            setState(() {
              errorMessage = 'Gemini processing failed: $e';
              isGeminiLoading = false;
              if (_slideController.status != AnimationStatus.forward &&
                  _slideController.status != AnimationStatus.completed) {
                _slideController.forward();
              }
            });
          });

      // Monitor when both finish to update overall loading and stats
      Future.wait([
        ChatGPTService.sendToChatGPT(finalPrompt),
        GeminiService.sendToGemini(finalPrompt),
      ]).whenComplete(() {
        stopwatch.stop();
        final processingTime = stopwatch.elapsedMilliseconds / 1000;
        setState(() {
          totalProcessed++;
          lastProcessingTime = '${processingTime.toStringAsFixed(1)}s';
          avgProcessingTime =
              (avgProcessingTime * (totalProcessed - 1) + processingTime) /
              totalProcessed;
          isLoading = false;
        });
        _rotateController.stop();
        _rotateController.reset();
      });
    } catch (e) {
      setState(() {
        errorMessage = 'Processing failed: $e';
        isLoading = false;
        isChatGPTLoading = false;
        isGeminiLoading = false;
      });
      _showCustomSnackBar('Processing failed', Colors.red);
      _rotateController.stop();
      _rotateController.reset();
    }
  }

  // New method to handle pasted question input and process it like the image text
  Future<void> _processPastedQuestion(String question) async {
    final stopwatch = Stopwatch()..start();
    final prefs = await SharedPreferences.getInstance();
    String? lang = prefs.getString('preferred_language');
    if (lang == null) {
      lang = 'python';
    }
    preferredLanguage = lang;

    if (question.trim().isEmpty) {
      _showCustomSnackBar('Please enter a question.', Colors.red);
      return;
    }

    setState(() {
      isLoading = true;
      extractedText = question;
      chatgptResponse = null;
      geminiResponse = null;
      errorMessage = null;
      selectedResponseTab = 0;
      isChatGPTLoading = true;
      isGeminiLoading = true;
      selectedImage = null;
    });

    // Start animations
    _rotateController.repeat();
    _slideController.reset();

    try {
      // Copy question to clipboard with haptic feedback
      HapticFeedback.mediumImpact();
      Clipboard.setData(ClipboardData(text: question));

      _showCustomSnackBar('Question copied to clipboard!', Colors.green);

      // Create mode-specific system prompts
      String systemPrompt = '';
      if (selectedMode == 'Coding') {
        // Include the preferredLanguage to instruct code output language
        systemPrompt = '''You are a professional coding assistant.
Given the following code problem or snippet, only provide the complete code solution in the user's preferred programming language ($lang). Do not add explanations or comments. User Question:\n$question''';
      } else if (selectedMode == 'Aptitude') {
        systemPrompt =
            '''You are a math expert helping students solve aptitude questions.
Provide a clear answer consisting of two parts separated by a newline:
Answer: <CorrectOption>
Explanation: <Detailed step-by-step solution>
User  Question:\n$question''';
      }
      final finalPrompt = systemPrompt;

      // Send to both models asynchronously, update state as each completes
      ChatGPTService.sendToChatGPT(finalPrompt)
          .then((response) {
            setState(() {
              chatgptResponse = cleanLatexLikeText(response);
              isChatGPTLoading = false;
              // Start slide animation when first response arrives
              if (_slideController.status != AnimationStatus.forward &&
                  _slideController.status != AnimationStatus.completed) {
                _slideController.forward();
              }
            });
          })
          .catchError((e) {
            setState(() {
              errorMessage = 'ChatGPT processing failed: $e';
              isChatGPTLoading = false;
              if (_slideController.status != AnimationStatus.forward &&
                  _slideController.status != AnimationStatus.completed) {
                _slideController.forward();
              }
            });
          });

      GeminiService.sendToGemini(finalPrompt)
          .then((response) {
            setState(() {
              geminiResponse = cleanLatexLikeText(response);
              isGeminiLoading = false;
              if (_slideController.status != AnimationStatus.forward &&
                  _slideController.status != AnimationStatus.completed) {
                _slideController.forward();
              }
            });
          })
          .catchError((e) {
            setState(() {
              errorMessage = 'Gemini processing failed: $e';
              isGeminiLoading = false;
              if (_slideController.status != AnimationStatus.forward &&
                  _slideController.status != AnimationStatus.completed) {
                _slideController.forward();
              }
            });
          });

      // Monitor when both finish to update overall loading and stats
      Future.wait([
        ChatGPTService.sendToChatGPT(finalPrompt),
        GeminiService.sendToGemini(finalPrompt),
      ]).whenComplete(() {
        stopwatch.stop();
        final processingTime = stopwatch.elapsedMilliseconds / 1000;
        setState(() {
          totalProcessed++;
          lastProcessingTime = '${processingTime.toStringAsFixed(1)}s';
          avgProcessingTime =
              (avgProcessingTime * (totalProcessed - 1) + processingTime) /
              totalProcessed;
          isLoading = false;
        });
        _rotateController.stop();
        _rotateController.reset();
      });
    } catch (e) {
      setState(() {
        errorMessage = 'Processing failed: $e';
        isLoading = false;
        isChatGPTLoading = false;
        isGeminiLoading = false;
      });
      _showCustomSnackBar('Processing failed', Colors.red);
      _rotateController.stop();
      _rotateController.reset();
    }
  }

  // Show dialog to allow user to paste/type question
  Future<void> _showPasteQuestionDialog() async {
    final TextEditingController controller = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Paste Your Question'),
          content: TextField(
            controller: controller,
            maxLines: 8,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Enter your question or prompt here',
              border: OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.newline,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Cancel
              },
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                final question = controller.text.trim();
                _processPastedQuestion(question);
              },
              child: Text('Submit'),
            ),
          ],
        );
      },
    );
  }

  void _showCustomSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildModeChip('Coding', Icons.code, selectedMode == 'Coding'),
          SizedBox(width: 8),
          _buildModeChip(
            'Aptitude',
            Icons.calculate,
            selectedMode == 'Aptitude',
          ),
        ],
      ),
    );
  }

  Widget _buildModeChip(String label, IconData icon, bool selected) {
    return AnimatedContainer(
      duration: Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: selected ? Theme.of(context).primaryColor : Colors.transparent,
        boxShadow: selected
            ? [
                BoxShadow(
                  color: Theme.of(context).primaryColor.withOpacity(0.3),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => selectedMode = label);
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: selected
                  ? Colors.white
                  : Theme.of(context).textTheme.bodyLarge?.color,
              size: 18,
            ),
            SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected
                    ? Colors.white
                    : Theme.of(context).textTheme.bodyLarge?.color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsCard() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [Colors.blue.shade50, Colors.purple.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            'Processed',
            totalProcessed.toString(),
            Icons.image_search,
          ),
          _buildStatItem('Last Time', lastProcessingTime, Icons.timer),
          _buildStatItem(
            'Avg Time',
            '${avgProcessingTime.toStringAsFixed(1)}s',
            Icons.analytics,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Theme.of(context).primaryColor, size: 24),
        SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Theme.of(context).primaryColor,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildImagePreview() {
    if (selectedImage == null) return SizedBox.shrink();

    return Container(
      margin: EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.file(
          selectedImage!,
          height: 200,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  Widget _buildResponseTabs() {
    if (chatgptResponse == null &&
        geminiResponse == null &&
        !isChatGPTLoading &&
        !isGeminiLoading)
      return SizedBox.shrink();

    return SlideTransition(
      position: _slideAnimation,
      child: Column(
        children: [
          Container(
            margin: EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              color: Theme.of(context).cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildTabButton(
                    'ChatGPT',
                    Icons.smart_toy,
                    0,
                    chatgptResponse != null || isChatGPTLoading,
                  ),
                ),
                Expanded(
                  child: _buildTabButton(
                    'Gemini',
                    Icons.auto_awesome,
                    1,
                    geminiResponse != null || isGeminiLoading,
                  ),
                ),
              ],
            ),
          ),
          _buildResponseContent(),
        ],
      ),
    );
  }

  Widget _buildTabButton(
    String title,
    IconData icon,
    int index,
    bool hasContent,
  ) {
    final isSelected = selectedResponseTab == index;
    return GestureDetector(
      onTap: hasContent
          ? () {
              HapticFeedback.selectionClick();
              setState(() => selectedResponseTab = index);
            }
          : null,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 300),
        padding: EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: isSelected
              ? Theme.of(context).primaryColor
              : Colors.transparent,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? Colors.white
                  : hasContent
                  ? Theme.of(context).primaryColor
                  : Colors.grey,
              size: 18,
            ),
            SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: isSelected
                    ? Colors.white
                    : hasContent
                    ? Theme.of(context).primaryColor
                    : Colors.grey,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResponseContent() {
    String? content;
    String title;
    IconData icon;
    Color accentColor;

    if (selectedResponseTab == 0) {
      if (isChatGPTLoading) {
        return _loadingIndicator('ChatGPT');
      }
      content = chatgptResponse;
      title = 'ChatGPT Response';
      icon = Icons.smart_toy;
      accentColor = Colors.green;
    } else {
      if (isGeminiLoading) {
        return _loadingIndicator('Gemini');
      }
      content = geminiResponse;
      title = 'Gemini Response';
      icon = Icons.auto_awesome;
      accentColor = Colors.purple;
    }

    if (content == null) return SizedBox.shrink();

    if (selectedMode == 'Coding') {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Theme.of(context).cardColor,
          border: Border.all(color: accentColor.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: accentColor.withOpacity(0.1),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with icon and copy button
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: accentColor, size: 20),
                ),
                SizedBox(width: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: accentColor,
                  ),
                ),
                Spacer(),
                IconButton(
                  tooltip: 'Copy Code',
                  icon: Icon(Icons.copy, size: 20, color: accentColor),
                  onPressed: () {
                    if (content != null && content.isNotEmpty) {
                      Clipboard.setData(ClipboardData(text: content));
                      HapticFeedback.selectionClick();
                      _showCustomSnackBar(
                        'Code copied to clipboard!',
                        accentColor,
                      );
                    }
                  },
                ),
              ],
            ),
            SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: HighlightView(
                content,
                language: preferredLanguage,
                theme: monokaiSublimeTheme,
                padding: EdgeInsets.all(12),
                textStyle: TextStyle(fontFamily: 'Courier New', fontSize: 14),
              ),
            ),
          ],
        ),
      );
    } else if (selectedMode == 'Aptitude') {
      final answerMap = extractAptitudeAnswerAndExplanation(content);
      String answerOption = answerMap?['option'] ?? 'N/A';
      String explanation =
          answerMap?['explanation'] ?? 'No explanation available.';

      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Theme.of(context).cardColor,
          border: Border.all(color: accentColor.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: accentColor.withOpacity(0.1),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row with icon and title
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: accentColor, size: 20),
                ),
                SizedBox(width: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: accentColor,
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),

            // Display answer option
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: accentColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'Answer Option: ',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                        fontSize: 15,
                      ),
                    ),
                    TextSpan(
                      text: answerOption,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontSize: 17,
                        shadows: [
                          Shadow(
                            offset: Offset(0, 0),
                            blurRadius: 6,
                            color: accentColor,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16),

            // Display explanation
            Text(
              explanation.trim(),
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          ],
        ),
      );
    }

    // Default fallback: plain text
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Theme.of(context).cardColor,
        border: Border.all(color: accentColor.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Text(content, style: TextStyle(fontSize: 14, height: 1.6)),
    );
  }

  Widget _loadingIndicator(String model) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            CircularProgressIndicator(
              color: model == 'ChatGPT' ? Colors.green : Colors.purple,
            ),
            SizedBox(height: 12),
            Text(
              'Waiting for $model Response...',
              style: TextStyle(
                color: model == 'ChatGPT' ? Colors.green : Colors.purple,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingButtons() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: (isLoading || isChatGPTLoading || isGeminiLoading)
                  ? _pulseAnimation.value
                  : 1.0,
              child: FloatingActionButton(
                heroTag: 'camera',
                backgroundColor: Theme.of(context).primaryColor,
                child: AnimatedBuilder(
                  animation: _rotateAnimation,
                  builder: (context, child) {
                    return Transform.rotate(
                      angle: (isLoading || isChatGPTLoading || isGeminiLoading)
                          ? _rotateAnimation.value
                          : 0,
                      child: Icon(
                        (isLoading || isChatGPTLoading || isGeminiLoading)
                            ? Icons.sync
                            : Icons.camera_alt,
                        color: Colors.white,
                      ),
                    );
                  },
                ),
                onPressed: (isLoading || isChatGPTLoading || isGeminiLoading)
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        _pickImage(ImageSource.camera);
                      },
              ),
            );
          },
        ),
        SizedBox(height: 12),
        FloatingActionButton(
          heroTag: 'gallery',
          backgroundColor: Colors.purple,
          child: Icon(Icons.photo_library, color: Colors.white),
          onPressed: (isLoading || isChatGPTLoading || isGeminiLoading)
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  _pickImage(ImageSource.gallery);
                },
        ),
        SizedBox(height: 12),
        FloatingActionButton(
          heroTag: 'pasteQuestion',
          backgroundColor: Colors.teal,
          tooltip: 'Paste Question',
          child: Icon(Icons.edit_note, color: Colors.white),
          onPressed: (isLoading || isChatGPTLoading || isGeminiLoading)
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  _showPasteQuestionDialog();
                },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.psychology, color: Theme.of(context).primaryColor),
            SizedBox(width: 8),
            Text(
              "AI Vision Lab",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
          ],
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: Icon(Icons.settings_outlined),
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
      body: (isLoading && !isChatGPTLoading && !isGeminiLoading)
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _pulseAnimation.value,
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                Theme.of(context).primaryColor,
                                Colors.purple,
                              ],
                            ),
                          ),
                          child: Icon(
                            Icons.auto_awesome,
                            color: Colors.white,
                            size: 40,
                          ),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: 24),
                  Text(
                    "AI Processing...",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).primaryColor,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    "Extracting text and generating insights",
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: _buildModeSelector()),
                  SizedBox(height: 20),
                  if (totalProcessed > 0) ...[
                    _buildStatsCard(),
                    SizedBox(height: 20),
                  ],
                  _buildImagePreview(),
                  if (errorMessage != null) ...[
                    Container(
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.red.shade50,
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: Colors.red),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              errorMessage!,
                              style: TextStyle(color: Colors.red.shade700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 16),
                  ],
                  if (extractedText != null) ...[
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.blue.shade50,
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.text_snippet, color: Colors.blue),
                              SizedBox(width: 8),
                              Text(
                                "Extracted Text",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 12),
                          Text(
                            extractedText!,
                            style: TextStyle(fontSize: 14, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 20),
                  ],
                  _buildResponseTabs(),
                ],
              ),
            ),
      floatingActionButton: _buildFloatingButtons(),
    );
  }
}
