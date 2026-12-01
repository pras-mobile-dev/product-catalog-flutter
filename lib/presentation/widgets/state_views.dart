import 'package:material_ui/material_ui.dart';

/// Views for the empty and error states. Kept together because they share a
/// structure and differ only in content and colour.
class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = isError ? scheme.error : scheme.primary;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: accent),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant, height: 1.5),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: 200,
                child: FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Distinguishes "nothing here yet" from "no search results", because the
/// two mean different things to the user.
class EmptyView extends StatelessWidget {
  const EmptyView({super.key, this.query, this.onReset});

  final String? query;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final isSearch = query != null && query!.isNotEmpty;

    return StateMessage(
      icon: isSearch ? Icons.search_off_rounded : Icons.inventory_2_outlined,
      title: isSearch ? 'No results found' : 'No products yet',
      description: isSearch
          ? 'No products match "$query".\nTry a different keyword.'
          : 'There are no products to display right now.',
      actionLabel: isSearch ? 'Clear search' : null,
      onAction: isSearch ? onReset : null,
    );
  }
}

/// Error state with a retry action.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return StateMessage(
      icon: Icons.cloud_off_rounded,
      title: 'Failed to load data',
      description: message,
      actionLabel: 'Try again',
      onAction: onRetry,
      isError: true,
    );
  }
}
