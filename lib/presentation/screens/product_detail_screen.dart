import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/entities/product.dart';

/// Product detail with share content (bonus).
class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.product});

  final Product product;

  /// The text that gets shared.
  String _buildShareText() {
    final price = NumberFormat.currency(
      locale: 'id_ID',
      symbol: '\$',
      decimalDigits: 2,
    ).format(product.price);

    return '''
${product.title}
${product.brand != null ? 'by ${product.brand}\n' : ''}
Price: $price
Category: ${product.category}
${product.isInStock ? 'In stock: ${product.stock}' : 'Out of stock'}

${product.description}
''';
  }

  Future<void> _share() async {
    await SharePlus.instance.share(
      ShareParams(text: _buildShareText(), subject: product.title),
    );
  }

  Future<void> _copyToClipboard(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: _buildShareText()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Product details copied to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final price = NumberFormat.currency(
      locale: 'id_ID',
      symbol: '\$',
      decimalDigits: 2,
    ).format(product.price);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            actions: [
              IconButton(
                onPressed: () => _copyToClipboard(context),
                icon: const Icon(Icons.copy_rounded),
                tooltip: 'Copy details',
              ),
              IconButton(
                onPressed: _share,
                icon: const Icon(Icons.share_rounded),
                tooltip: 'Share',
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: _HeroImage(url: product.thumbnail),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.brand != null)
                    Text(
                      product.brand!.toUpperCase(),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    product.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(
                        price,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      _StatusPill(product: product),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _InfoGrid(product: product),
                  const SizedBox(height: 24),
                  Text(
                    'Description',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.6,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroImage extends StatelessWidget {
  const _HeroImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      color: scheme.surfaceContainerHighest,
      child: url.isEmpty
          ? Icon(
              Icons.image_not_supported_outlined,
              size: 64,
              color: scheme.onSurfaceVariant,
            )
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(
                Icons.image_not_supported_outlined,
                size: 64,
                color: scheme.onSurfaceVariant,
              ),
            ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final color = product.isInStock
        ? const Color(0xFF17A673)
        : Theme.of(context).colorScheme.error;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            product.isInStock
                ? Icons.check_circle_rounded
                : Icons.cancel_rounded,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            product.isInStock ? 'In stock' : 'Out of stock',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          _InfoRow(label: 'Category', value: product.category),
          const Divider(height: 20),
          _InfoRow(label: 'Stock', value: '${product.stock} units'),
          const Divider(height: 20),
          _InfoRow(
            label: 'Rating',
            value: '${product.rating.toStringAsFixed(1)} / 5.0',
          ),
          if (product.brand != null) ...[
            const Divider(height: 20),
            _InfoRow(label: 'Brand', value: product.brand!),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
