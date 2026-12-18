import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:share_plus/share_plus.dart';

import '../app/themes/app_colors.dart';
import '../features/pilak/pilak_service.dart';
import '../features/settings/settings_dialog.dart';
import '../services/app_feedback.dart';
import 'frosted_glass.dart';
import 'pilak_icon.dart';
import 'step_by_step_tutorial.dart';

enum DictionaryDrawerDestination { search, materials, themes }

class DictionaryDrawer extends StatefulWidget {
  const DictionaryDrawer({super.key, required this.onRouteSelected});

  final ValueChanged<DictionaryDrawerDestination> onRouteSelected;

  @override
  State<DictionaryDrawer> createState() => _DictionaryDrawerState();
}

class _DictionaryDrawerState extends State<DictionaryDrawer> {
  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.transparent,
      child: CustomPaint(
        foregroundPainter: _SidebarGoldBorderPainter(),
        child: ClipRRect(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.baconBeige.withValues(alpha: 0.92),
                  AppColors.baconBeige.withValues(alpha: 0.78),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.20),
                width: 1,
              ),
            ),
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                DrawerHeader(
                  decoration: const BoxDecoration(color: Colors.transparent),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: SvgPicture.asset(
                          'assets/images/logo1.svg',
                          width: 70,
                          height: 70,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Flexible(
                        child: Text(
                          'Rosaryo',
                          style: TextStyle(
                            color: AppColors.midnight,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.search),
                  title: const Text('Maghanap'),
                  onTap: () {
                    Navigator.pop(context);
                    widget.onRouteSelected(DictionaryDrawerDestination.search);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('Mga Materyales'),
                  onTap: () {
                    Navigator.pop(context);
                    widget.onRouteSelected(
                      DictionaryDrawerDestination.materials,
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.color_lens_outlined),
                  title: const Text('Mga Tema'),
                  onTap: () {
                    Navigator.pop(context);
                    widget.onRouteSelected(DictionaryDrawerDestination.themes);
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Mga Pagtatakda'),
                  onTap: () {
                    Navigator.pop(context);
                    showDialog<void>(
                      context: context,
                      builder: (context) => const SettingsDialog(),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.share_outlined),
                  title: const Text('Ibahagi ang TalaAdarna'),
                  onTap: () {
                    Navigator.pop(context);
                    _shareApp();
                  },
                ),
                const SizedBox(height: 20),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 16, 4),
                  child: Text(
                    'PAGSUBOK AT GABAY',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.mutedText,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                _buildSecondaryTile(
                  leading: const Icon(
                    Icons.favorite_outline,
                    size: 18,
                    color: AppColors.mutedText,
                  ),
                  title: 'Ibalik ang mga puso (pagsubok)',
                  onTap: () {
                    Navigator.pop(context);
                    PilakService.instance
                        .restoreAdarnaHeartsForTesting()
                        .catchError((Object error) {
                          AppFeedback.show(
                            'Hindi maibalik ang mga puso: $error',
                          );
                        });
                  },
                ),
                _buildSecondaryTile(
                  leading: const PilakIcon(size: 18),
                  title: 'Baguhin ang Pilak (pagsubok)',
                  onTap: () {
                    Navigator.pop(context);
                    _modifyPilak();
                  },
                ),
                _buildSecondaryTile(
                  leading: const Icon(
                    Icons.lightbulb_outline,
                    size: 18,
                    color: AppColors.mutedText,
                  ),
                  title: 'Gabay: Paraan ng Adarna',
                  onTap: () {
                    Navigator.pop(context);
                    _showAdarnaTutorial();
                  },
                ),
                _buildSecondaryTile(
                  leading: const Icon(
                    Icons.school_outlined,
                    size: 18,
                    color: AppColors.mutedText,
                  ),
                  title: 'Gabay: Pamilihan at Pilak',
                  onTap: () {
                    Navigator.pop(context);
                    _showPilakTutorial();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSecondaryTile({
    required Widget leading,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minLeadingWidth: 28,
      leading: leading,
      title: Text(
        title,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.mutedText),
      ),
      onTap: onTap,
    );
  }

  Future<void> _shareApp() async {
    try {
      await SharePlus.instance.share(
        ShareParams(text: 'Matuto ng mga salitang Filipino sa TalaAdarna.'),
      );
    } catch (error) {
      AppFeedback.show('Hindi maibahagi ang TalaAdarna: $error');
    }
  }

  Future<void> _modifyPilak() async {
    final service = PilakService.instance;
    try {
      await service.initialize();
      if (!mounted) return;
      final controller = TextEditingController(text: '${service.balance}');
      String? errorText;
      final balance = await showDialog<int>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 40,
              vertical: 24,
            ),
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
                        'Baguhin ang Pilak (pagsubok ng tagasubok)',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: AppColors.midnight),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: controller,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: AppColors.midnight),
                        decoration: InputDecoration(
                          labelText: 'Bagong balanse ng Pilak',
                          labelStyle: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.sapphire),
                          helperText:
                              'Maglagay ng buong bilang na sero o higit pa.',
                          helperStyle: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.mutedText),
                          errorText: errorText,
                          errorStyle: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.crimson),
                        ),
                        onSubmitted: (value) {
                          final parsed = int.tryParse(value.trim());
                          if (parsed == null || parsed < 0) {
                            setDialogState(
                              () => errorText = 'Maglagay ng wastong bilang na sero o higit pa.',
                            );
                          } else {
                            Navigator.of(dialogContext).pop(parsed);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.sapphire,
                            ),
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text('Kanselahin'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.sapphire,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              final parsed = int.tryParse(
                                controller.text.trim(),
                              );
                              if (parsed == null || parsed < 0) {
                                setDialogState(
                                  () => errorText = 'Maglagay ng wastong bilang na sero o higit pa.',
                                );
                              } else {
                                Navigator.of(dialogContext).pop(parsed);
                              }
                            },
                            child: const Text('Ilapat'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      controller.dispose();
      if (balance != null) await service.setBalanceForTesting(balance);
    } catch (error) {
      if (mounted) AppFeedback.show('Hindi mabago ang Pilak: $error');
    }
  }

  Future<void> _showAdarnaTutorial() => showStepByStepTutorial(
    context: context,
    title: 'Gabay sa Paraan ng Adarna',
    steps: const [
      TutorialStep(
        title: 'Buksan ang Paraan ng Adarna',
        description: 'Pindutin ang sagisag ng ibon sa gitna ng itaas na bahagi upang buksan ang mga kontrol ng Paraan ng Adarna.',
        icon: Icons.flutter_dash,
      ),
      TutorialStep(
        title: 'Paganahin ang paraan',
        description: 'Paganahin ang Paraan ng Adarna upang doblehin ang Pilak mula sa mga pagsusulit. Makikita sa iskrin ang bilang ng mga puso.',
        icon: Icons.toggle_on,
      ),
      TutorialStep(
        title: 'Paggamit ng mga puso',
        description: 'Libre ang paghahanap at pagbabago ng query. Gagamit ng isang puso sa pagbubukas ng salita. Kapag naubos ang puso, lilipat sa regular na pag-aaral at maaari ka pa ring magbasa.',
        icon: Icons.favorite,
      ),
      TutorialStep(
        title: 'Mabawi at makakuha ng puso',
        description: 'Bumabawi ng isang puso bawat 30 minuto, hanggang tatlo. Maaari ka ring makakuha ng puso sa unang pagsubok ng pagsusulit kapag umabot sa 75% ang iskor.',
        icon: Icons.quiz_outlined,
      ),
    ],
  );

  Future<void> _showPilakTutorial() => showStepByStepTutorial(
    context: context,
    title: 'Gabay sa Pamilihan at Pilak',
    steps: const [
      TutorialStep(
        title: 'Buksan ang Pamilihan',
        description: 'Piliin ang Gantimpala sa ibabang menu, saka pindutin ang Pamilihan upang pumili ng mga tema. Nasa gilid na menu ang Mga Materyales.',
        icon: Icons.storefront_outlined,
      ),
      TutorialStep(
        title: 'Tingnan muna ang halaga',
        description: 'Makikita ang halaga ng bawat produkto sa Pilak. Matagumpay lamang ang pagbili kung sapat ang iyong balanse; mamarkahan sa talaan ang mga pag-aari mo na.',
        icon: Icons.sell_outlined,
      ),
      TutorialStep(
        title: 'Kumita ng Pilak sa mga pagsusulit',
        description: 'Tapusin ang mga pagsusulit upang kumita ng Pilak batay sa iskor. Bumababa ang gantimpala sa mga ulit na pagsagot sa loob ng 24 oras; dinodoble ng Paraan ng Adarna ang Pilak sa unang pagsubok.',
        icon: Icons.quiz_outlined,
      ),
      TutorialStep(
        title: 'Panatilihin ang sunod-sunod na araw',
        description: 'Buksan ang aplikasyon araw-araw nang magkakasunod upang makuha ang gantimpala sa sunod-sunod na paggamit. May gantimpala rin sa pagbabasa kapag naitala ng aplikasyon ang mga minuto nito.',
        icon: Icons.local_fire_department_outlined,
      ),
      TutorialStep(
        title: 'Bumili at gumamit ng mga gantimpala',
        description: 'Bumili ng tema sa Pamilihan, saka piliin ito o ang default na tema sa Mga Tema. Magagamit ang mga nabuksang tampok sa kaugnay na bahagi ng aplikasyon.',
        icon: Icons.redeem_outlined,
      ),
    ],
  );
}

class _SidebarGoldBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color(0xFF8C6223),
          Color(0xFFFFF3B0),
          Color(0xFFC59B38),
          Color(0xFFFFE680),
          Color(0xFF7A5218),
        ],
        stops: [0, 0.24, 0.5, 0.76, 1],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(
      Rect.fromLTWH(0.75, 0.75, size.width - 1.5, size.height - 1.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _SidebarGoldBorderPainter oldDelegate) => false;
}
