import 'dart:ui';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/pilak_icon.dart';
import 'pilak_product.dart';
import 'pilak_service.dart';

class _ThemePreviewPalette {
  const _ThemePreviewPalette({
    required this.background,
    required this.surface,
    required this.primary,
    required this.accent,
  });

  final Color background;
  final Color surface;
  final Color primary;
  final Color accent;
}

_ThemePreviewPalette _themePreviewPalette(String? themeId) => switch (themeId) {
  'armenya_forest' => const _ThemePreviewPalette(
    background: Color(0xFF0B2E1D),
    surface: Color(0xFFF0E8D5),
    primary: Color(0xFF14532D),
    accent: Color(0xFFD8B863),
  ),
  'berbanya_crimson' => const _ThemePreviewPalette(
    background: Color(0xFF5E0A19),
    surface: Color(0xFFF8E8DA),
    primary: Color(0xFF8F1024),
    accent: Color(0xFFD8B863),
  ),
  'cave_ermitanyo' => const _ThemePreviewPalette(
    background: Color(0xFF050505),
    surface: Color(0xFF18181B),
    primary: Color(0xFF7C3AED),
    accent: Color(0xFFD8B863),
  ),
  'sepia_manuscript' => const _ThemePreviewPalette(
    background: Color(0xFF5B4636),
    surface: Color(0xFFF2E6CF),
    primary: Color(0xFF6F4E37),
    accent: Color(0xFFC49A5A),
  ),
  'typewriter_typography' => const _ThemePreviewPalette(
    background: Color(0xFF2D2D2D),
    surface: Color(0xFFE9E4DA),
    primary: Color(0xFF101B2F),
    accent: Color(0xFFD8B863),
  ),
  'piedras_platas_gold' => const _ThemePreviewPalette(
    background: Color(0xFF5C4300),
    surface: Color(0xFFF7E7B5),
    primary: Color(0xFF8A5A00),
    accent: Color(0xFFE0A800),
  ),
  'cristales_glass' => const _ThemePreviewPalette(
    background: Color(0xFF082F49),
    surface: Color(0xFFE0F2FE),
    primary: Color(0xFF075985),
    accent: Color(0xFF06B6D4),
  ),
  '8bit_retro' => const _ThemePreviewPalette(
    background: Color(0xFF1E293B),
    surface: Color(0xFFE2E8F0),
    primary: Color(0xFF0F766E),
    accent: Color(0xFFD946EF),
  ),
  'colonial_calligraphy' => const _ThemePreviewPalette(
    background: Color(0xFF4A3428),
    surface: Color(0xFFF1E5D1),
    primary: Color(0xFF5B3A29),
    accent: Color(0xFFB8894B),
  ),
  'baybayin_overlay' => const _ThemePreviewPalette(
    background: Color(0xFF2F3B26),
    surface: Color(0xFFE8DFC8),
    primary: Color(0xFF344E41),
    accent: Color(0xFFB98B45),
  ),
  _ => const _ThemePreviewPalette(
    background: Color(0xFF101B2F),
    surface: Color(0xFFF8F2E4),
    primary: Color(0xFF1E3A5F),
    accent: Color(0xFFD8B863),
  ),
};

class PilakMarketplaceScreen extends StatefulWidget {
  const PilakMarketplaceScreen({
    super.key,
    this.category = PilakProductCategory.theme,
  });

  final PilakProductCategory category;

  @override
  State<PilakMarketplaceScreen> createState() => _PilakMarketplaceScreenState();
}

class _ThemePreviewCard extends StatefulWidget {
  const _ThemePreviewCard({required this.product, required this.child});

  final PilakProduct product;
  final Widget child;

  @override
  State<_ThemePreviewCard> createState() => _ThemePreviewCardState();
}

class _ThemePreviewCardState extends State<_ThemePreviewCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  OverlayEntry? _overlay;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 170),
    );
  }

  @override
  void dispose() {
    _overlay?.remove();
    _overlay = null;
    _controller.dispose();
    super.dispose();
  }

  void _showPreview() {
    if (_overlay != null || _closing) return;
    final overlay = Overlay.of(context);
    final palette = _themePreviewPalette(widget.product.themeId);
    _overlay = OverlayEntry(
      builder: (overlayContext) => IgnorePointer(
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            fit: StackFit.expand,
            children: [
              FadeTransition(
                opacity: _controller,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                  child: Container(color: Colors.black.withValues(alpha: 0.42)),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) => Center(
                  child: ScaleTransition(
                    scale: CurvedAnimation(
                      parent: _controller,
                      curve: Curves.easeOutBack,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 250,
                        maxHeight: math.min(constraints.maxHeight - 48, 520),
                      ),
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: 250,
                          height: 520,
                          child: _ThemePreviewMockup(
                            product: widget.product,
                            palette: palette,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    overlay.insert(_overlay!);
    _controller.forward();
  }

  Future<void> _closePreview() async {
    if (_overlay == null || _closing) return;
    _closing = true;
    await _controller.reverse();
    _overlay?.remove();
    _overlay = null;
    _closing = false;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onLongPressStart: (_) => _showPreview(),
    onLongPressEnd: (_) => _closePreview(),
    onLongPressCancel: _closePreview,
    child: widget.child,
  );
}

class _ThemePreviewMockup extends StatelessWidget {
  const _ThemePreviewMockup({required this.product, required this.palette});

  final PilakProduct product;
  final _ThemePreviewPalette palette;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 250,
        height: 470,
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: palette.accent, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Column(
            children: [
              _buildTopBar(),
              _buildSearchBar(),
              _buildSectionBanner(),
              Expanded(child: _buildFeaturedCard()),
              _buildBottomNav(),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.accent),
        ),
        child: Text(
          '${product.name} · ${product.price} Pilak',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.primary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    ],
  );

  Widget _buildTopBar() => Container(
    height: 38,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: palette.primary,
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
    ),
    child: Row(
      children: [
        const SizedBox(
          width: 28,
          child: Icon(Icons.menu_rounded, size: 15, color: Colors.white),
        ),
        Expanded(
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.surface,
                border: Border.all(color: palette.accent, width: 1.5),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: palette.primary,
              ),
            ),
          ),
        ),
        const SizedBox(
          width: 28,
          child: Icon(
            Icons.notifications_none_rounded,
            size: 15,
            color: Colors.white,
          ),
        ),
      ],
    ),
  );

  Widget _buildSearchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 7, 10, 6),
    child: Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: palette.surface.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.accent, width: 1),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 13, color: palette.primary),
          const SizedBox(width: 6),
          Text(
            'Maghanap...',
            style: TextStyle(
              color: palette.primary,
              fontSize: 9,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildSectionBanner() => Container(
    height: 26,
    width: double.infinity,
    color: palette.accent,
    alignment: Alignment.center,
    child: Text(
      'Iminumungkahing pag-aaral',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: palette.primary,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        decoration: TextDecoration.none,
      ),
    ),
  );

  Widget _buildFeaturedCard() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
    child: Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.accent, width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              flex: 2,
              child: Container(
                width: double.infinity,
                color: palette.primary.withValues(alpha: 0.16),
                alignment: Alignment.center,
                child: Icon(
                  Icons.landscape_rounded,
                  size: 46,
                  color: palette.primary,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'KABANATA 37',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.accent,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ang Pagpili sa mga Prinsesa',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Isang masayang kwento tungkol sa pagpili at pagpapasya.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.primary.withValues(alpha: 0.72),
                      fontSize: 9,
                      height: 1.25,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'Simulan →',
                      style: TextStyle(
                        color: palette.primary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildBottomNav() => Container(
    height: 40,
    decoration: BoxDecoration(
      color: palette.surface,
      border: Border(top: BorderSide(color: palette.accent, width: 1)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        Icon(Icons.extension_rounded, size: 15, color: palette.primary),
        Icon(Icons.emoji_events_rounded, size: 15, color: palette.primary),
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.primary,
            border: Border.all(color: palette.accent, width: 1.5),
          ),
          child: Icon(Icons.home_rounded, size: 18, color: palette.accent),
        ),
        Icon(Icons.favorite_border_rounded, size: 15, color: palette.primary),
        Icon(Icons.trending_up_rounded, size: 15, color: palette.primary),
      ],
    ),
  );
}

class _PilakMarketplaceScreenState extends State<PilakMarketplaceScreen> {
  bool _isWorking = false;
  String? _message;

  @override
  void didUpdateWidget(covariant PilakMarketplaceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category != widget.category) _message = null;
  }

  Future<void> _purchase(PilakProduct product) async {
    setState(() {
      _isWorking = true;
      _message = null;
    });
    try {
      final purchased = await PilakService.instance.purchase(product.id);
      if (!mounted) return;
      setState(() {
        _message = purchased
            ? null
            : PilakService.instance.owns(product.id)
            ? 'Nabili mo na ang produktong ito.'
            : 'Kulang ang iyong Pilak.';
      });
    } catch (error) {
      if (mounted) {
        setState(() => _message = 'Hindi natuloy ang pagbili: $error');
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _confirmPurchase(PilakProduct product) async {
    final service = PilakService.instance;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: FrostedGoldSurface(
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kumpirmahin ang pagbili',
                    style: Theme.of(dialogContext).textTheme.titleLarge
                        ?.copyWith(
                          color: AppColors.sapphire,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Bibilhin mo ang ${product.name} sa halagang ${product.price} Pilak. Kasalukuyang balanse mo: ${service.balance} Pilak.',
                    style: Theme.of(dialogContext).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.midnight, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Kanselahin'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Bilhin'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) await _purchase(product);
  }

  Future<void> _export(PilakProduct product) async {
    try {
      final file = await PilakService.instance.exportMaterial(product.id);
      if (mounted) {
        setState(
          () => _message = 'Na-save ang ${product.name} sa ${file.path}.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _message =
              'Hindi pa magagamit ang materyal na ito. Walang kasamang kopya para sa ${product.name}. ($error)',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: PilakService.instance.initialize(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Hindi mabuksan ang talaan ng Pilak: ${snapshot.error}',
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final products = pilakProducts
            .where((product) => product.category == widget.category)
            .toList();
        final colorScheme = Theme.of(context).colorScheme;
        return Column(
          children: [
            if (widget.category != PilakProductCategory.theme)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: _buildCatalogHeader(context),
              ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  _message!,
                  style: TextStyle(
                    color: _message!.startsWith('Hindi')
                        ? colorScheme.error
                        : _message!.startsWith('Kulang')
                        ? AppColors.warning
                        : AppColors.success,
                  ),
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  16,
                  widget.category == PilakProductCategory.theme ? 36 : 8,
                  16,
                  20,
                ),
                itemCount: products.length,
                itemBuilder: (context, index) => TweenAnimationBuilder<double>(
                  key: ValueKey(products[index].id),
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: Duration(
                    milliseconds: 260 + (index.clamp(0, 6) * 35).toInt(),
                  ),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Opacity(
                    opacity: value,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - value)),
                      child: child,
                    ),
                  ),
                  child: products[index].category == PilakProductCategory.theme
                      ? _ThemePreviewCard(
                          product: products[index],
                          child: _productCard(products[index]),
                        )
                      : _productCard(products[index]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCatalogHeader(BuildContext context) {
    final isFeatures = widget.category == PilakProductCategory.feature;
    return FrostedGoldSurface(
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                isFeatures
                    ? Icons.auto_awesome_outlined
                    : Icons.menu_book_outlined,
                color: AppColors.sapphire,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isFeatures ? 'Mga Tampok' : 'Mga Materyales',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.sapphire,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isFeatures
                        ? 'Mga dagdag na kasangkapan, libre para sa lahat.'
                        : 'Mga kagamitang pampag-aaral na libre para sa lahat.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.mutedText),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _productCard(PilakProduct product) {
    final service = PilakService.instance;
    final colorScheme = Theme.of(context).colorScheme;
    final owned = service.owns(product.id);
    final icon = switch (product.category) {
      PilakProductCategory.theme => Icons.palette_outlined,
      PilakProductCategory.feature => Icons.lock_open_outlined,
      PilakProductCategory.material => Icons.inventory_2_outlined,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FrostedGoldSurface(
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: AppColors.sapphire),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _categoryLabel(product.category),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: colorScheme.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _priceBadge(product),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                product.description,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.midnight, height: 1.35),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: _productAction(product: product, owned: owned),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _priceBadge(PilakProduct product) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.gold.withValues(alpha: 0.3),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.gold.withValues(alpha: 0.8)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          product.price == 0
              ? const Icon(
                  Icons.check_circle_outline,
                  size: 16,
                  color: AppColors.sapphire,
                )
              : const PilakIcon(size: 16),
          const SizedBox(width: 4),
          Text(
            product.price == 0 ? 'LIBRE' : '${product.price}',
            style: const TextStyle(
              color: AppColors.sapphire,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _productAction({required PilakProduct product, required bool owned}) {
    final service = PilakService.instance;
    if (product.category == PilakProductCategory.feature) {
      if (product.id == 'streak_freeze') {
        return service.hasActiveStreakFreeze
            ? const Chip(
                avatar: Icon(Icons.check, size: 18),
                label: Text('Aktibo'),
              )
            : FilledButton.icon(
                onPressed: _isWorking ? null : () => _purchase(product),
                icon: const Icon(Icons.bolt_outlined, size: 18),
                label: const Text('Gamitin nang libre'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.sapphire,
                  foregroundColor: Colors.white,
                ),
              );
      }
      if (product.id == 'quiz_decay_reset') {
        return FilledButton.icon(
          onPressed: _isWorking ? null : () => _purchase(product),
          icon: const Icon(Icons.replay_outlined, size: 18),
          label: const Text('Kumuha nang libre'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.sapphire,
            foregroundColor: Colors.white,
          ),
        );
      }
      return const Chip(
        avatar: Icon(Icons.check, size: 18),
        label: Text('Libre'),
      );
    }
    if (product.category == PilakProductCategory.material) {
      return OutlinedButton.icon(
        onPressed: _isWorking ? null : () => _export(product),
        icon: const Icon(Icons.download_outlined),
        label: const Text('I-download nang libre'),
      );
    }
    if (owned) {
      return const Chip(
        avatar: Icon(Icons.check, size: 18),
        label: Text('Nabili na'),
      );
    }
    return FilledButton.icon(
      onPressed: _isWorking ? null : () => _confirmPurchase(product),
      icon: const Icon(Icons.shopping_bag_outlined, size: 18),
      label: const Text('Bilhin'),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.sapphire,
        foregroundColor: Colors.white,
      ),
    );
  }

  String _categoryLabel(PilakProductCategory category) => switch (category) {
    PilakProductCategory.theme => 'Tema',
    PilakProductCategory.feature => 'Tampok',
    PilakProductCategory.material => 'Materyales',
  };
}

class PilakThemesScreen extends StatefulWidget {
  const PilakThemesScreen({super.key});

  @override
  State<PilakThemesScreen> createState() => _PilakThemesScreenState();
}

class _PilakThemesScreenState extends State<PilakThemesScreen> {
  final PilakService _service = PilakService.instance;
  late final Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = _service.initialize();
  }

  Future<void> _confirmThemeChange(PilakProduct? product) async {
    final themeName = product?.name ?? 'Default na Tema';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: FrostedGoldSurface(
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ilapat ang tema?',
                    style: Theme.of(dialogContext).textTheme.titleLarge
                        ?.copyWith(
                          color: AppColors.sapphire,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Gagamitin ang $themeName. Maaari mo itong palitan anumang oras sa Mga Tema.',
                    style: Theme.of(dialogContext).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.midnight, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Kanselahin'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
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
    );
    if (confirmed != true || !mounted) return;

    try {
      final activated = product == null
          ? await _service.activateDefaultTheme()
          : await _service.activateTheme(product.id);
      if (!mounted) return;
      final message = activated
          ? 'Inilapat ang $themeName.'
          : 'Hindi mailapat ang tema. Tiyaking pag-aari mo ito.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hindi mailapat ang tema: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Hindi ma-load ang mga tema: ${snapshot.error}'),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        return ListenableBuilder(
          listenable: _service,
          builder: (context, _) {
            final ownedThemes = pilakProducts
                .where(
                  (product) =>
                      product.category == PilakProductCategory.theme &&
                      _service.owns(product.id),
                )
                .toList();

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                FrostedGoldSurface(
                  borderRadius: BorderRadius.circular(22),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Aking mga Tema',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: AppColors.sapphire,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pumili sa default na tema o sa mga temang nabili mo. Kinakailangan ang kumpirmasyon bago magpalit.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppColors.midnight,
                                height: 1.4,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _ThemeOptionCard(
                  title: 'Default na Tema',
                  description: 'Ibalik ang orihinal na itsura ng app.',
                  icon: Icons.palette_outlined,
                  isActive: _service.activeThemeId == null,
                  onPressed: _service.activeThemeId == null
                      ? null
                      : () => _confirmThemeChange(null),
                ),
                for (final product in ownedThemes) ...[
                  const SizedBox(height: 12),
                  _ThemeOptionCard(
                    title: product.name,
                    description: product.description,
                    icon: Icons.color_lens_outlined,
                    isActive: product.themeId == _service.activeThemeId,
                    onPressed: product.themeId == _service.activeThemeId
                        ? null
                        : () => _confirmThemeChange(product),
                  ),
                ],
                if (ownedThemes.isEmpty) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Wala ka pang nabibiling tema. Makakabili ka ng mga tema sa Pamilihan.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.isActive,
    required this.onPressed,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool isActive;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FrostedGoldSurface(
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, size: 32, color: AppColors.sapphire),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.sapphire,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.midnight),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (isActive)
              const Icon(Icons.check_circle, color: AppColors.gold)
            else
              IconButton(
                tooltip: 'Ilapat ang $title',
                onPressed: onPressed,
                icon: const Icon(Icons.arrow_forward),
                color: AppColors.sapphire,
              ),
          ],
        ),
      ),
    );
  }
}
