import 'package:flutter/material.dart';

class GreetingHeader extends StatelessWidget {
  const GreetingHeader({
    super.key,
    required this.greeting,
    required this.dateText,
    required this.onNotificationsTap,
    this.onAppearanceTap,
  });

  final String greeting;
  final String dateText;
  final VoidCallback onNotificationsTap;
  final VoidCallback? onAppearanceTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Hoje',
                style: theme.textTheme.displayLarge,
              ),
              const SizedBox(height: 4),
              Text(
                dateText,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        Row(
          children: [
            if (onAppearanceTap != null) ...[
              Tooltip(
                message: 'Aparencia',
                child: Semantics(
                  button: true,
                  label: 'Abrir aparencia rapida',
                  child: IconButton.filledTonal(
                    onPressed: onAppearanceTap,
                    icon: const Icon(Icons.palette_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Tooltip(
              message: 'Notificacoes',
              child: Semantics(
                button: true,
                label: 'Abrir notificacoes',
                child: IconButton.filledTonal(
                  onPressed: onNotificationsTap,
                  icon: const Icon(Icons.notifications_outlined),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
