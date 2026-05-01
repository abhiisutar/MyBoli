import 'package:flutter/material.dart';
import '../services/lesson_service.dart';
import '../services/progress_service.dart';
import 'level_player_screen.dart';
import '../../l10n/app_localizations.dart';

class LevelSelectorScreen extends StatefulWidget {
  final String lessonId;
  final String lessonTitle;
  final String languageCode;
  final String learningLanguage;
  final String appLanguage;

  const LevelSelectorScreen({
    super.key,
    required this.lessonId,
    required this.lessonTitle,
    required this.languageCode,
    required this.learningLanguage,
    required this.appLanguage,
  });

  @override
  State<LevelSelectorScreen> createState() => _LevelSelectorScreenState();
}

class _LevelSelectorScreenState extends State<LevelSelectorScreen> {
  final LessonService _service = LessonService();
  final ProgressService _progressService = ProgressService();
  List<Map<String, dynamic>> _levels = [];
  Map<String, int> _levelStars = {};
  bool _loading = true;
  String? _error;

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final levels = await _service.getLevels(widget.lessonId);

      // Load stars for each level
      Map<String, int> starsMap = {};
      for (var level in levels) {
        final stars = await _progressService.getLevelStars(widget.languageCode, widget.lessonId, level['id']);
        starsMap[level['id']] = stars;
      }

      setState(() {
        _levels = levels;
        _levelStars = starsMap;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = "Failed to load levels: ${e.toString().split(']').last}";
        _loading = false;
      });
    }
  }

  bool _isLevelUnlocked(int index) {
    if (index == 0) return true; // First level is always unlocked
    final previousLevel = _levels[index - 1];
    final previousStars = _levelStars[previousLevel['id']] ?? 0;
    return previousStars > 0;
  }

  bool _isLevelCompleted(String levelId) {
    return (_levelStars[levelId] ?? 0) > 0;
  }

  int _getLevelStars(String levelId) {
    return _levelStars[levelId] ?? 0;
  }

  void _openLevel(Map<String, dynamic> level, int index) async {
    if (!_isLevelUnlocked(index)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            '🔒 Complete the previous level first!',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.orange.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LevelPlayerScreen(
          lessonId: widget.lessonId,
          levelId: level['id'],
          levelTitle: level['title'] ?? 'Level ${level['order']}',
          languageCode: widget.languageCode,
          learningLanguage: widget.learningLanguage,
          appLanguage: widget.appLanguage,
          onLevelComplete: (int stars) async {
            await _progressService.saveLevelStars(
                widget.languageCode,
                widget.lessonId,
                level['id'],
                stars
            );
            _loadData();
          },
        ),
      ),
    );
  }

  Widget _buildStarRating(int stars) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.amber.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (index) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(
              index < stars ? Icons.star_rounded : Icons.star_border_rounded,
              color: Colors.amber.shade600,
              size: 16,
            ),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    // --- LOADING SCREEN ---
    if (_loading) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: Text(widget.lessonTitle, style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          backgroundColor: _surfaceColor,
          elevation: 0,
          iconTheme: IconThemeData(color: _textColor),
          centerTitle: true,
        ),
        body: Center(child: CircularProgressIndicator(color: _primaryColor)),
      );
    }

    // --- ERROR SCREEN ---
    if (_error != null) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: Text(widget.lessonTitle, style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          backgroundColor: _surfaceColor,
          elevation: 0,
          iconTheme: IconThemeData(color: _textColor),
          centerTitle: true,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline_rounded, size: 72, color: Colors.red.shade400),
                const SizedBox(height: 16),
                Text(
                  _error!,
                  style: TextStyle(color: _textColor, fontSize: 16, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: _loadData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  ),
                  child: const Text('Retry', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // --- EMPTY SCREEN ---
    if (_levels.isEmpty) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: Text(widget.lessonTitle, style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          backgroundColor: _surfaceColor,
          elevation: 0,
          iconTheme: IconThemeData(color: _textColor),
          centerTitle: true,
        ),
        body: Center(
          child: Text(
            t?.noLevelsFound ?? 'No levels found',
            style: TextStyle(color: _textMutedColor, fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    // --- MAIN SCREEN ---
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: Text(
            widget.lessonTitle,
            style: TextStyle(color: _textColor, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.5)
        ),
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        iconTheme: IconThemeData(color: _textColor),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Progress Header
          Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_primaryColor, const Color(0xFF047857)],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  )
                ]
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.flag_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.lessonTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${_levels.where((l) => _isLevelCompleted(l['id'])).length} of ${_levels.length} completed',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Levels List
          Expanded(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              itemCount: _levels.length,
              itemBuilder: (context, index) {
                final level = _levels[index];
                final isUnlocked = _isLevelUnlocked(index);
                final isCompleted = _isLevelCompleted(level['id']);
                final stars = _getLevelStars(level['id']);

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: isUnlocked ? _surfaceColor : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isUnlocked && !isCompleted ? _primaryColor : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: isUnlocked && !isCompleted ? [
                      BoxShadow(color: _primaryColor.withOpacity(0.15), blurRadius: 12, offset: const Offset(0, 4))
                    ] : [
                      if (isCompleted)
                        BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 4))
                    ],
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _openLevel(level, index),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          // Level Number/Icon
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: isUnlocked
                                  ? (isCompleted ? Colors.green.shade50 : _primaryColor.withOpacity(0.1))
                                  : Colors.grey.shade200,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: isCompleted
                                  ? const Icon(Icons.check_rounded, color: Colors.green, size: 32)
                                  : Text(
                                '${level['order']}',
                                style: TextStyle(
                                  color: isUnlocked ? _primaryColor : Colors.grey.shade400,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),

                          // Level Info
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  level['title'] ?? 'Level ${level['order']}',
                                  style: TextStyle(
                                    color: isUnlocked ? _textColor : _textMutedColor,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                // Stars or Status
                                if (isCompleted)
                                  _buildStarRating(stars)
                                else
                                  Text(
                                    isUnlocked ? '🎯 Ready to start' : '🔒 Locked',
                                    style: TextStyle(
                                      color: isUnlocked ? _primaryColor : Colors.grey.shade500,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          // Action Button
                          if (isUnlocked && !isCompleted)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: _primaryColor,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(color: _primaryColor.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))
                                  ]
                              ),
                              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                            ),
                          if (isCompleted)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.replay_rounded, color: Colors.green.shade600, size: 20),
                            ),
                          if (!isUnlocked)
                            Icon(Icons.lock_rounded, color: Colors.grey.shade400, size: 24),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}