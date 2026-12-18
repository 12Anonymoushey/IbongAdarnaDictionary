import 'package:flutter/material.dart';

import 'frosted_glass.dart';

class FrostedDropdownOption<T> {
  const FrostedDropdownOption({required this.value, required this.label});

  final T value;
  final String label;
}

class FrostedDropdownMenu<T> extends StatefulWidget {
  const FrostedDropdownMenu({
    super.key,
    required this.options,
    required this.onSelected,
    required this.child,
    this.alignmentOffset = Offset.zero,
    this.minWidth = 220,
  });

  final List<FrostedDropdownOption<T>> options;
  final ValueChanged<T> onSelected;
  final Widget child;
  final Offset alignmentOffset;
  final double minWidth;

  @override
  State<FrostedDropdownMenu<T>> createState() => _FrostedDropdownMenuState<T>();
}

class _FrostedDropdownMenuState<T> extends State<FrostedDropdownMenu<T>> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      controller: _menuController,
      alignmentOffset: widget.alignmentOffset,
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(0),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      menuChildren: [
        FrostedGoldSurface(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: widget.minWidth,
              maxWidth: 300,
              maxHeight: 320,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final option in widget.options)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          widget.onSelected(option.value);
                          _menuController.close();
                        },
                        child: SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Text(option.label),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
      builder: (context, controller, child) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: controller.isOpen ? controller.close : controller.open,
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}
