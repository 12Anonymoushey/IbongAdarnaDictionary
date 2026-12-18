import 'package:flutter/material.dart';

import 'frosted_dropdown_menu.dart';
import 'frosted_glass.dart';

class MagneticSortOption<T> {
  const MagneticSortOption({required this.value, required this.label});

  final T value;
  final String label;
}

class MagneticSortButton<T> extends StatefulWidget {
  const MagneticSortButton({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.ascending,
    required this.onAscendingChanged,
  });

  final T value;
  final List<MagneticSortOption<T>> options;
  final ValueChanged<T> onChanged;
  final bool ascending;
  final ValueChanged<bool> onAscendingChanged;

  @override
  State<MagneticSortButton<T>> createState() => _MagneticSortButtonState<T>();
}

class _MagneticSortButtonState<T> extends State<MagneticSortButton<T>> {
  double _dragDistance = 0;
  double _dragOffset = 0;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final selectedOption = widget.options.firstWhere(
      (option) => option.value == widget.value,
    );

    return GestureDetector(
      onVerticalDragStart: (_) {
        _dragDistance = 0;
        setState(() => _dragging = true);
      },
      onVerticalDragUpdate: (details) {
        _dragDistance += details.delta.dy;
        setState(() {
          _dragOffset = (_dragOffset + details.delta.dy / 72).clamp(
            -0.55,
            0.55,
          );
        });
      },
      onVerticalDragEnd: (details) {
        if (_dragDistance.abs() > 12) {
          widget.onAscendingChanged(_dragDistance < 0);
        }
        setState(() {
          _dragging = false;
          _dragOffset = 0;
        });
      },
      child: AnimatedSlide(
        offset: Offset(0, _dragOffset),
        duration: _dragging ? Duration.zero : const Duration(milliseconds: 520),
        curve: Curves.elasticOut,
        child: FrostedDropdownMenu<T>(
          options: [
            for (final option in widget.options)
              FrostedDropdownOption(value: option.value, label: option.label),
          ],
          onSelected: widget.onChanged,
          alignmentOffset: const Offset(-100, 0),
          minWidth: 180,
          child: FrostedGoldSurface(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.ascending
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                      color: Theme.of(context).colorScheme.primary,
                      size: 19,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      selectedOption.label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.expand_more,
                      color: Theme.of(context).colorScheme.primary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
