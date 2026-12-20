import 'package:flutter/material.dart';

class AppFeedback {
  AppFeedback._();

  static final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  static const pilakRewardSnackBarKey = ValueKey<String>(
    'pilak-reward-snackbar',
  );

  static void show(String message) {
    ScaffoldMessengerState? messenger;
    try {
      messenger = scaffoldMessengerKey.currentState;
    } on FlutterError {
      return;
    }
    if (messenger == null || message.trim().isEmpty) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  static void showPilakReward(String message) {
    final messenger = scaffoldMessengerKey.currentState;
    if (messenger == null || message.trim().isEmpty) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(message, key: pilakRewardSnackBarKey),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  static void showBadges(Iterable<String> titles) {
    for (final title in titles) {
      final messenger = scaffoldMessengerKey.currentState;
      if (messenger == null) return;
      final displayTitle = _badgeTitle(title);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          padding: EdgeInsets.zero,
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFE9A6), Color(0xFFFFC94A)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFF3C4), width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x550F172A),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFF4E342E),
                  child: Icon(Icons.emoji_events_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Nakuha ang sagisag',
                        style: TextStyle(
                          color: Color(0xFF4E342E),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        displayTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  static String _badgeTitle(String title) => switch (title) {
    'Three-day Streak' => 'Tatlong Araw na Tuluy-tuloy',
    'Weekly Scholar' => 'Iskolar ng Sanlinggo',
    'Adarna Scholar' => 'Iskolar ng Adarna',
    'Activity Explorer' => 'Masigasig sa mga Gawain',
    'Dedicated Learner' => 'Masikap na Mag-aaral',
    _ => title,
  };
}
