import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class ApiService {
  // Use 10.0.2.2 for Android emulator to reach localhost, otherwise localhost
  static final String baseUrl = Platform.isAndroid ? 'http://10.0.2.2:8000' : 'http://localhost:8000';

  // Private constructor
  ApiService._privateConstructor();

  // Singleton instance
  static final ApiService instance = ApiService._privateConstructor();

  /// Uploads a PDF to the backend and returns the story ID and chapter count.
  /// Used the path /upload-pdf
  Future<Map<String, dynamic>> uploadPdf(File file) async {
    final uri = Uri.parse('$baseUrl/upload-pdf');
    final request = http.MultipartRequest('POST', uri);
    
    request.files.add(await http.MultipartFile.fromPath(
      'file', 
      file.path,
    ));

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to upload PDF: ${response.body}');
    }
  }

  /// Uploads an EPUB to the backend and returns the story ID and chapter count.
  /// Used the path /upload-epub
  Future<Map<String, dynamic>> uploadEpub(File file) async {
    final uri = Uri.parse('$baseUrl/upload-epub');
    final request = http.MultipartRequest('POST', uri);
    
    request.files.add(await http.MultipartFile.fromPath(
      'file', 
      file.path,
    ));

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to upload EPUB: ${response.body}');
    }
  }

  /// Triggers audio generation for a specific chapter
  Future<Map<String, dynamic>> generateChapterAudio(String storyId, int chapterIndex) async {
    final uri = Uri.parse('$baseUrl/generate-audio/$storyId/$chapterIndex');
    final response = await http.post(uri);

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to generate audio: ${response.body}');
    }
  }

  /// Asks a question about a story
  Future<String> askQuestion(String storyId, String question) async {
    final uri = Uri.parse('$baseUrl/ask-question/$storyId');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'question': question}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['answer'] as String;
    } else {
      throw Exception('Failed to ask question: ${response.body}');
    }
  }
}
