import 'package:flutter/material.dart';

import '/app/themes/adarna_loading.dart';
//curved SHane
import '/app/themes/curved_bottom_shape.dart';
import '/features/pilak/pilak_service.dart';

import 'package:flutter_svg/flutter_svg.dart';

import '/app/themes/app_colors.dart';
import 'frosted_glass.dart';

class DictionaryBar extends StatefulWidget implements PreferredSizeWidget {
  const DictionaryBar({super.key});

  static const double preferredHeight = 80;

  @override
  Size get preferredSize => const Size.fromHeight(preferredHeight);

  @override
  State<DictionaryBar> createState() => _DictionaryBarState();
}

class _DictionaryBarState extends State<DictionaryBar> {
  @override
  void initState() {
    super.initState();
  }

  void _showNotificationPanel(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => FrostedGoldSurface(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Mga Abiso',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.midnight,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Isara ang mga abiso',
                    color: AppColors.sapphire,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Divider(color: AppColors.darkBrown.withValues(alpha: 0.22)),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1F1D3557),
                  foregroundColor: AppColors.sapphire,
                  child: Icon(Icons.notifications),
                ),
                title: Text(
                  'May bagong hamon ngayon!',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.midnight,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Kumpletuhin ang hamon sa salita ngayong araw.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.mutedText),
                ),
                onTap: () {},
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1F1D3557),
                  foregroundColor: AppColors.sapphire,
                  child: Icon(Icons.star),
                ),
                title: Text(
                  'May bago kang gantimpala!',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.midnight,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Tingnan ang pahina ng Pag-unlad.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.mutedText),
                ),
                onTap: () {},
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAdarnaMode() async {
    final service = PilakService.instance;
    try {
      await service.initialize();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hindi mabuksan ang Paraan ng Adarna: $error')),
      );
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => FrostedGoldSurface(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: ListenableBuilder(
          listenable: service,
          builder: (context, _) => LayoutBuilder(
            builder: (context, constraints) => SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: 0,
                    maxHeight: constraints.maxHeight,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 112,
                        height: 112,
                        child: AdarnaLoadingScreen(animate: false),
                      ),
                      Text(
                        'Paraan ng Adarna',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: AppColors.midnight,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.55),
                          ),
                        ),
                        child: const Text(
                          'Doble ang Pilak sa unang pagsubok. Gagamit ng isang puso sa pagbubukas ng salita; libre ang paghahanap at pagbabago ng query. Kapag naubos ang puso, lilipat sa regular na pag-aaral. Bumabawi ng isang puso bawat 30 minuto, hanggang tatlo.',
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            color: AppColors.sapphire,
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.38),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.48),
                          ),
                        ),
                        child: SwitchListTile.adaptive(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Paraan ng Adarna',
                            style: TextStyle(
                              color: AppColors.midnight,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: service.adarnaModeEnabled
                              ? Text(
                                  '${service.adarnaHearts} sa 3 natitirang puso',
                                  style: const TextStyle(
                                    color: AppColors.mutedText,
                                    fontSize: 14,
                                  ),
                                )
                              : null,
                          value: service.adarnaModeEnabled,
                          onChanged:
                              service.adarnaHearts == 0 &&
                                  !service.adarnaModeEnabled
                              ? null
                              : (enabled) async {
                                  try {
                                    await service.setAdarnaModeEnabled(enabled);
                                  } catch (error) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Hindi mabago ang Paraan ng Adarna: $error',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.38),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.48),
                          ),
                        ),
                        child: SwitchListTile.adaptive(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          title: const Text(
                            'Panginginig sa pagbabago ng puso',
                            style: TextStyle(
                              color: AppColors.midnight,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: const Text(
                            'Opsyonal na maikling feedback kapag may nagamit o nabawing puso.',
                            style: TextStyle(
                              color: AppColors.mutedText,
                              fontSize: 14,
                              height: 1.3,
                            ),
                          ),
                          value: service.adarnaHapticsEnabled,
                          onChanged: (enabled) async {
                            try {
                              await service.setAdarnaHapticsEnabled(enabled);
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Hindi mabago ang feedback ng puso: $error',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 65,
      backgroundColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: CurvedBottomShape(), // Applies your custom bezier curve
      flexibleSpace: FrostedAppBarBackground(
        curvedBottomBorder: true,
        child: SafeArea(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: const Offset(0, 10),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Semantics(
                    button: true,
                    label: 'Buksan ang Paraan ng Adarna',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _showAdarnaMode,
                      child: SvgPicture.asset(
                        'assets/images/logo1.svg',
                        width: 48,
                        height: 48,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),

      leading: Builder(
        builder: (context) => IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.notifications_none),
          onPressed: () => _showNotificationPanel(context),
        ),
      ],
    );
  }
}
