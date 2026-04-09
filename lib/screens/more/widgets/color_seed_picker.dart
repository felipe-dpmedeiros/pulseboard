import 'package:flutter/material.dart';

class ColorSeedPicker extends StatelessWidget {
  const ColorSeedPicker({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<Color> options;
  final Color selected;
  final ValueChanged<Color> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final color in options)
          Tooltip(
            message: 'Selecionar cor',
            child: Semantics(
              button: true,
              label: 'Cor de tema',
              child: InkWell(
                onTap: () => onSelected(color),
                borderRadius: BorderRadius.circular(99),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color == selected
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.outlineVariant,
                      width: color == selected ? 3 : 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
