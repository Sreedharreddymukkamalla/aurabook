import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/api_service.dart';

class PlayerScreen extends StatefulWidget {
  final Map<String, dynamic> chapter;

  const PlayerScreen({super.key, required this.chapter});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AudioPlayer _musicPlayer = AudioPlayer();
  
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  List<String> _sentences = [];
  int _currentSentenceIndex = 0;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final String content = widget.chapter['content'] ?? '';
    final RegExp sentenceSplitter = RegExp(r'(?<=[.!?])\s+');
    _sentences = content.split(sentenceSplitter).where((s) => s.trim().isNotEmpty).toList();
    _setupAudio();
  }

  Future<void> _setupAudio() async {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
        });
      }
    });

    _audioPlayer.onDurationChanged.listen((newDuration) {
      if (mounted) {
        setState(() {
          _duration = newDuration;
        });
      }
    });

    _audioPlayer.onPositionChanged.listen((newPosition) {
      if (mounted) {
        setState(() {
          _position = newPosition;
          if (_duration.inMilliseconds > 0 && _sentences.isNotEmpty) {
            double progress = _position.inMilliseconds / _duration.inMilliseconds;
            int newIndex = (progress * _sentences.length).floor().clamp(0, _sentences.length - 1);
            if (newIndex != _currentSentenceIndex) {
              _currentSentenceIndex = newIndex;
              
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scrollController.hasClients) {
                  final maxScroll = _scrollController.position.maxScrollExtent;
                  final targetScroll = progress * maxScroll;
                  _scrollController.animateTo(
                    targetScroll.clamp(0.0, maxScroll), 
                    duration: const Duration(milliseconds: 300), 
                    curve: Curves.easeOut,
                  );
                }
              });
            }
          }
        });
      }
    });

    try {
      if (widget.chapter['audio_url'] != null) {
        await _audioPlayer.setSourceUrl(widget.chapter['audio_url']);
      }
      if (widget.chapter['music_url'] != null) {
        await _musicPlayer.setSourceUrl(widget.chapter['music_url']);
        await _musicPlayer.setVolume(0.3);
        await _musicPlayer.setReleaseMode(ReleaseMode.loop);
      }
    } catch (e) {
      debugPrint('Error loading audio sources: $e');
    }
  }

  Future<void> _playPause() async {
    if (_isPlaying) {
      await _audioPlayer.pause();
      await _musicPlayer.pause();
    } else {
      await _audioPlayer.resume();
      await _musicPlayer.resume();
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _musicPlayer.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _formatTime(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  Future<void> _askQuestion() async {
    final controller = TextEditingController();
    final question = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2E2E5D),
        title: const Text('Ask a question', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'e.g. What is the main theme?',
            hintStyle: TextStyle(color: Colors.white38),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFFBBB1FA))),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF4838D1)),
            child: const Text('Ask'),
          ),
        ],
      ),
    );

    if (question != null && question.trim().isNotEmpty) {
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(child: CircularProgressIndicator()),
        );
      }

      try {
        final answer = await ApiService.instance.askQuestion(widget.chapter['story_id'], question.trim());
        if (mounted) {
          Navigator.pop(context);
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF2E2E5D),
              title: const Text('AI Narrator', style: TextStyle(color: Colors.white)),
              content: SingleChildScrollView(
                child: Text(answer, style: const TextStyle(color: Colors.white70)),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close', style: TextStyle(color: Color(0xFFBBB1FA))),
                ),
              ],
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to ask question: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E29),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.chapter['title'] ?? 'Chapter',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Cover Image with Blur Effect
              SizedBox(
                width: 320,
                height: 320,
                child: Stack(
                  children: [
                    if (widget.chapter['image_url'] != null)
                      Container(
                        decoration: ShapeDecoration(
                          image: DecorationImage(
                            image: NetworkImage(widget.chapter['image_url']),
                            fit: BoxFit.cover,
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
                          child: Container(color: Colors.black.withValues(alpha: 0.1)),
                        ),
                      ),
                    Center(
                      child: Container(
                        width: 300,
                        height: 300,
                        decoration: ShapeDecoration(
                          image: DecorationImage(
                            image: widget.chapter['image_url'] != null 
                                ? NetworkImage(widget.chapter['image_url']) 
                                : const AssetImage("assets/images/Paper.png") as ImageProvider,
                            fit: BoxFit.cover,
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              Text(
                widget.chapter['title'] ?? 'Untitled Chapter',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              const Opacity(
                opacity: 0.5,
                child: Text(
                  'AI Narrator',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              
              // Live Transcript Area
              if (_sentences.isNotEmpty)
                Container(
                  height: 120,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    child: RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        children: List.generate(_sentences.length, (index) {
                          final isCurrent = index == _currentSentenceIndex;
                          final isPassed = index < _currentSentenceIndex;
                          return TextSpan(
                            text: '${_sentences[index]} ',
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.5,
                              fontFamily: 'Poppins',
                              color: isCurrent 
                                ? Colors.white 
                                : (isPassed ? Colors.white70 : Colors.white24),
                              fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              
              const SizedBox(height: 10),
              
              // Custom Slider
              Slider(
                min: 0,
                max: _duration.inSeconds.toDouble() > 0 ? _duration.inSeconds.toDouble() : 100,
                value: _position.inSeconds.toDouble().clamp(0, _duration.inSeconds.toDouble() > 0 ? _duration.inSeconds.toDouble() : 100),
                activeColor: const Color(0xFF4838D1),
                inactiveColor: const Color(0xFF2E2E5D),
                onChanged: (value) async {
                  final position = Duration(seconds: value.toInt());
                  await _audioPlayer.seek(position);
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatTime(_position),
                      style: const TextStyle(color: Color(0xFF9292A2), fontSize: 12),
                    ),
                    Text(
                      _formatTime(_duration - _position),
                      style: const TextStyle(color: Color(0xFF9292A2), fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              
              // Asset-based Controls
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: Image.asset("assets/images/Volume Up.png", width: 24),
                    onPressed: () {},
                  ),
                  GestureDetector(
                    onTap: () {
                      final newPos = _position - const Duration(seconds: 10);
                      _audioPlayer.seek(newPos < Duration.zero ? Duration.zero : newPos);
                    },
                    child: Image.asset("assets/images/Arrow - Left Circle.png", width: 48),
                  ),
                  GestureDetector(
                    onTap: _playPause,
                    child: Image.asset(
                      _isPlaying ? "assets/images/pause.png" : "assets/images/Play2.png",
                      width: 80,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      final newPos = _position + const Duration(seconds: 10);
                      _audioPlayer.seek(newPos > _duration ? _duration : newPos);
                    },
                    child: Image.asset("assets/images/Arrow - Right Circle.png", width: 48),
                  ),
                  IconButton(
                    icon: Image.asset("assets/images/Upload.png", width: 24),
                    onPressed: _askQuestion,
                  ),
                ],
              ),
              const SizedBox(height: 60),
            ],
          ),
        ),
      ),
    );
  }
}
