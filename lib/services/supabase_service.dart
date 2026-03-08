import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static const String _supabaseUrl = 'https://mgsgygbtjrxvjwlmihyq.supabase.co';
  static const String _supabaseAnonKey = 'sb_publishable_G4qM04Z5k5iXkdPPm1Pxag_4fnM6zlA';

  // Private constructor
  SupabaseService._privateConstructor();

  // Singleton instance
  static final SupabaseService instance = SupabaseService._privateConstructor();

  // Initialize Supabase
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: _supabaseUrl,
      anonKey: _supabaseAnonKey,
    );
  }

  final _supabase = Supabase.instance.client;

  /// Uploads a PDF file to the 'pdfs' bucket and returns its public URL.
  Future<String> uploadPdf(File file, String fileName) async {
    final path = 'uploads/$fileName';
    await _supabase.storage.from('pdfs').upload(path, file);
    return _supabase.storage.from('pdfs').getPublicUrl(path);
  }

  /// Creates a new story record and returns the story ID.
  Future<String> createStoryRecord(String title, String pdfUrl) async {
    final response = await _supabase.from('stories').insert({
      'title': title,
      'pdf_url': pdfUrl,
    }).select('id').single();
    
    return response['id'] as String;
  }

  /// Triggers the process-book Edge Function.
  Future<void> triggerProcessBook(String storyId, String pdfUrl) async {
    await _supabase.functions.invoke(
      'process-book',
      body: {
        'storyId': storyId,
        'pdfUrl': pdfUrl,
      },
    );
  }

  /// Fetches all stories.
  Future<List<Map<String, dynamic>>> fetchStories() async {
    final response = await _supabase
        .from('stories')
        .select('*')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  /// Fetches chapters for a specific story, ordered by their order field.
  Future<List<Map<String, dynamic>>> fetchChapters(String storyId) async {
    final response = await _supabase
        .from('chapters')
        .select('*')
        .eq('story_id', storyId)
        .order('order', ascending: true);
    return List<Map<String, dynamic>>.from(response);
  }
}
