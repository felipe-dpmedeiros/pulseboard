import 'package:flutter/material.dart';

import '../../../utils/currency_formatter.dart';

class UnifiedStatCard extends StatefulWidget {
  const UnifiedStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.isCurrency = false,
    this.isPercent = false,
    this.trailing,
  });

  final String label;
  final double value;
  final IconData icon;
  final bool isCurrency;
  final bool isPercent;
  final Widget? trailing;

  @override
  State<UnifiedStatCard> createState() => _UnifiedStatCardState();
}

class _UnifiedStatCardState extends State<UnifiedStatCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lift = _pressed ? 0.98 : (_hovered ? 1.015 : 1.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        child: AnimatedScale(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          scale: lift,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _hovered
                    ? theme.colorScheme.primary.withValues(alpha: 0.25)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
            ),
            child: Card(
              margin: EdgeInsets.zero,
              color: theme.colorScheme.surfaceContainerHigh,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      tween: Tween(begin: 0, end: widget.value),
                      builder: (context, animatedValue, _) {
                        return Text(
                          _format(animatedValue),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        );
                      },
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary
                                .withValues(alpha: _hovered ? 0.2 : 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Semantics(
                            label: 'Icone de ${widget.label}',
                            child: Icon(
                              widget.icon,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (widget.trailing != null) widget.trailing!,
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
  }

  String _format(double value) {
    if (widget.isCurrency) {
      return CurrencyFormatter.format(value);
    }
    if (widget.isPercent) {
      return '${value.toStringAsFixed(0)}%';
    }
    return value.toStringAsFixed(0);
  }
}
