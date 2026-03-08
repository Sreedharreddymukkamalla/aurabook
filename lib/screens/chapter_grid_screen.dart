import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../services/api_service.dart';
import 'player_screen.dart';

class ChapterGridScreen extends StatefulWidget {
  final String storyId;
  final String title;

  const ChapterGridScreen({super.key, required this.storyId, required this.title});

  @override
  State<ChapterGridScreen> createState() => _ChapterGridScreenState();
}

class _ChapterGridScreenState extends State<ChapterGridScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _chapters = [];

  @override
  void initState() {
    super.initState();
    _loadChapters();
  }

  Future<void> _loadChapters() async {
    setState(() => _isLoading = true);
    try {
      final chapters = await SupabaseService.instance.fetchChapters(widget.storyId);
      setState(() => _chapters = chapters);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading chapters: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadChapters,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _chapters.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.hourglass_empty, size: 80, color: Colors.grey[700]),
                      const SizedBox(height: 16),
                      Text(
                        'Processing...',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color: Colors.grey[400],
                            ),
                      ),
                      const SizedBox(height: 8),
                      const Text('Please wait while Gemini generates chapters.'),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.7,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: _chapters.length,
                  itemBuilder: (context, index) {
                    final chapter = _chapters[index];
                    return GestureDetector(
                      onTap: () {
                        if (chapter['audio_url'] != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PlayerScreen(chapter: chapter),
                            ),
                          );
                        }
                      },
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (chapter['image_url'] != null)
                              Image.network(
                                chapter['image_url'],
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
                                loadingBuilder: (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return const Center(child: CircularProgressIndicator());
                                },
                              )
                            else
                              _buildPlaceholder(),
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Colors.transparent, Colors.black.withValues(alpha: 0.8)],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 16,
                              left: 16,
                              right: 16,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Chapter ${index + 1}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    chapter['title'] ?? 'Untitled',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (chapter['audio_url'] == null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8.0),
                                      child: SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton.icon(
                                          onPressed: () async {
                                            showDialog(
                                              context: context,
                                              barrierDismissible: false,
                                              builder: (context) => const Center(
                                                child: Card(
                                                  child: Padding(
                                                    padding: EdgeInsets.all(24.0),
                                                    child: Column(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        CircularProgressIndicator(),
                                                        SizedBox(height: 16),
                                                        Text('Generating audio and music...'),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            );
                                            
                                            try {
                                              await ApiService.instance.generateChapterAudio(widget.storyId, index);
                                              if (context.mounted) {
                                                Navigator.pop(context); // close dialog
                                                _loadChapters(); // reload chapters
                                              }
                                            } catch (e) {
                                              if (context.mounted) {
                                                Navigator.pop(context); // close dialog
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text('Generation failed: $e')),
                                                );
                                              }
                                            }
                                          },
                                          icon: const Icon(Icons.auto_awesome, size: 14),
                                          label: const Text('Generate Audio', style: TextStyle(fontSize: 10)),
                                          style: ElevatedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                                            minimumSize: const Size(0, 32),
                                            backgroundColor: Colors.indigoAccent,
                                            foregroundColor: Colors.white,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8.0),
                                      child: SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton.icon(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => PlayerScreen(chapter: chapter),
                                              ),
                                            );
                                          },
                                          icon: const Icon(Icons.play_arrow, size: 14),
                                          label: const Text('Play Chapter', style: TextStyle(fontSize: 10)),
                                          style: ElevatedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                                            minimumSize: const Size(0, 32),
                                            backgroundColor: Colors.green,
                                            foregroundColor: Colors.white,
                                          ),
                                        ),
                                      ),
                                    )
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: Colors.indigo.shade900,
      child: const Center(
        child: Icon(Icons.image, size: 50, color: Colors.white24),
      ),
    );
  }
}
