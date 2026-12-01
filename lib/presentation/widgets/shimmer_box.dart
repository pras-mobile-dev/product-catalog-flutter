import 'package:material_ui/material_ui.dart';

/// Shimmer effect for skeletons. The gradient sweeps left to right.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({
    super.key,
    this.width,
    this.height = 14,
    this.borderRadius = 8,
  });

  final double? width;
  final double height;
  final double borderRadius;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Enough contrast for the skeleton to be clearly visible, while staying
    // softer than real content.
    final baseColor = scheme.onSurface.withValues(alpha: 0.10);
    final highlightColor = scheme.onSurface.withValues(alpha: 0.04);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.1, 0.5, 0.9],
              begin: Alignment(-1.0 - 2 * _controller.value, 0),
              end: Alignment(1.0 - 2 * _controller.value, 0),
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton for one product card. It mirrors the real card's shape so the
/// swap to actual content does not jump.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ShimmerBox(width: 88, height: 88, borderRadius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ShimmerBox(height: 16, width: double.infinity),
                  const SizedBox(height: 8),
                  const ShimmerBox(height: 12, width: 140),
                  const SizedBox(height: 12),
                  const ShimmerBox(height: 12, width: 90),
                  const SizedBox(height: 10),
                  Row(
                    children: const [
                      ShimmerBox(height: 22, width: 70, borderRadius: 11),
                      SizedBox(width: 8),
                      ShimmerBox(height: 22, width: 60, borderRadius: 11),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton list for the initial load.
class ProductListSkeleton extends StatelessWidget {
  const ProductListSkeleton({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, _) => const ProductCardSkeleton(),
    );
  }
}
