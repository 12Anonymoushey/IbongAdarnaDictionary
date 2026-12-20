import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../../services/app_feedback.dart';
import '../../services/sound_effects_service.dart';
import '../../widgets/frosted_glass.dart';

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late Future<bool> _speakSetting;
  late Future<void> _soundSettings;

  @override
  void initState() {
    super.initState();
    _speakSetting = DatabaseHelper.instance.getSpeakWordOfDaySetting();
    _soundSettings = SoundEffectsService.instance.initialize();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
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
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                                      () => _speakSetting = DatabaseHelper
                                          .instance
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
                        const Divider(height: 24),
                        Text(
                          'Tunog at musika',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.midnight,
                          ),
                        ),
                        FutureBuilder<void>(
                          future: _soundSettings,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return Text(
                                'Hindi mabuksan ang mga sound setting: ${snapshot.error}',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.midnight,
                                ),
                              );
                            }
                            if (snapshot.connectionState !=
                                ConnectionState.done) {
                              return const SizedBox(
                                height: 56,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.gold,
                                  ),
                                ),
                              );
                            }
                            return ListenableBuilder(
                              listenable: SoundEffectsService.instance,
                              builder: (context, _) => Column(
                                children: [
                                  _soundSetting(
                                    SoundChannel.logoAnimation,
                                    'Tunog ng animation ng logo',
                                    'Patugtugin habang lumalabas ang logo.',
                                  ),
                                  _soundSetting(
                                    SoundChannel.tap,
                                    'Mga tap',
                                    'Tunog para sa mga button, card, at ibang kontrol.',
                                  ),
                                  _soundSetting(
                                    SoundChannel.scrolling,
                                    'Pag-scroll',
                                    'Tunog habang nag-i-scroll sa mga pahina.',
                                  ),
                                  _soundSetting(
                                    SoundChannel.pilakNotification,
                                    'Pagtanggap ng Pilak',
                                    'Natatanging tunog kapag may nakuhang Pilak.',
                                  ),
                                  _soundSetting(
                                    SoundChannel.notification,
                                    'Iba pang abiso',
                                    'Tunog para sa lahat ng iba pang snack bar.',
                                  ),
                                  _soundSetting(
                                    SoundChannel.backgroundMusic,
                                    'Musika sa likuran',
                                    'Patuloy na patugtugin ang musika habang ginagamit ang app.',
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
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

  Widget _soundSetting(SoundChannel channel, String title, String description) {
    final service = SoundEffectsService.instance;
    final volume = service.volumeFor(channel);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: AppColors.midnight),
          ),
          subtitle: Text(
            description,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.mutedText),
          ),
          value: service.isEnabled(channel),
          onChanged: (enabled) => _setSoundEnabled(channel, enabled),
        ),
        Row(
          children: [
            Text(
              'Lakas',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.midnight),
            ),
            Expanded(
              child: Slider(
                value: volume,
                min: 0,
                max: 1,
                activeColor: AppColors.sapphire,
                onChanged: (value) => service.updateVolume(channel, value),
                onChangeEnd: (_) => _saveSoundVolume(channel),
              ),
            ),
            SizedBox(
              width: 42,
              child: Text(
                '${(volume * 100).round()}%',
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.mutedText),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _setSoundEnabled(SoundChannel channel, bool enabled) async {
    try {
      await SoundEffectsService.instance.setEnabled(channel, enabled);
    } catch (error) {
      if (mounted) AppFeedback.show('Hindi mabago ang sound setting: $error');
    }
  }

  Future<void> _saveSoundVolume(SoundChannel channel) async {
    try {
      await SoundEffectsService.instance.saveVolume(channel);
    } catch (error) {
      if (mounted) AppFeedback.show('Hindi na-save ang lakas ng tunog: $error');
    }
  }
}
