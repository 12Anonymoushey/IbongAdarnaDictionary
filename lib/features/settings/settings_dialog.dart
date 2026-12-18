import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../../services/app_feedback.dart';
import '../../widgets/frosted_glass.dart';

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late Future<bool> _speakSetting;

  @override
  void initState() {
    super.initState();
    _speakSetting = DatabaseHelper.instance.getSpeakWordOfDaySetting();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: FrostedGoldSurface(
          borderRadius: BorderRadius.circular(26),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Mga Pagtatakda',
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.midnight,
                  ),
                ),
                const SizedBox(height: 12),
                FutureBuilder<bool>(
                  future: _speakSetting,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Text(
                        'Hindi mabuksan ang mga pagtatakda: ${snapshot.error}',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.midnight,
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const SizedBox(
                        height: 56,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.gold,
                          ),
                        ),
                      );
                    }
                    return SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Bigkasin ang salita ng araw',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.midnight,
                        ),
                      ),
                      subtitle: Text(
                        'Basahin nang malakas ang salita kapag binuksan ang Tahanan.',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.mutedText,
                        ),
                      ),
                      value: snapshot.data!,
                      onChanged: (value) async {
                        try {
                          await DatabaseHelper.instance
                              .setSpeakWordOfDaySetting(value);
                          if (mounted) {
                            setState(
                              () => _speakSetting = DatabaseHelper.instance
                                  .getSpeakWordOfDaySetting(),
                            );
                            AppFeedback.show(
                              value
                                  ? 'Pinagana ang awtomatikong pagbasa ng salita ng araw.'
                                  : 'Hindi pinagana ang awtomatikong pagbasa ng salita ng araw.',
                            );
                          }
                        } catch (error) {
                          if (mounted) {
                            AppFeedback.show(
                              'Hindi mabago ang pagtatakda: $error',
                            );
                          }
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.sapphire,
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Tapos na'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
