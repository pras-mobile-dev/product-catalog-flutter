import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/product.dart';
import '../providers/product_list_provider.dart';
import '../widgets/product_card.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/state_views.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

/// Layar utama: daftar produk, pull to refresh, infinite scroll, pencarian.
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _debounce;

  /// True once the user has scrolled far enough to warrant showing the
  /// back-to-top button.
  final ValueNotifier<bool> _showScrollToTop = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);

    // The initial load is triggered here rather than from the DI wiring, so
    // the screen still works when the provider is supplied another way (in a
    // test, for instance). The provider itself guards against double loading.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProductListProvider>().ensureLoaded();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _showScrollToTop.dispose();
    super.dispose();
  }

  /// Loads the next page once the view is within 400px of the bottom, so
  /// data is ready before the user actually reaches the end.
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;

    final shouldShow = position.pixels > 500;
    if (shouldShow != _showScrollToTop.value) {
      _showScrollToTop.value = shouldShow;
    }

    if (position.pixels >= position.maxScrollExtent - 400) {
      context.read<ProductListProvider>().loadMore();
    }
  }

  /// Debounced by 400ms.
  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      context.read<ProductListProvider>().search(value);
    });
  }

  /// Pull to refresh. A failed refresh keeps the existing list, so the problem
  /// is reported with a snackbar rather than an error screen.
  Future<void> _handleRefresh(ProductListProvider provider) async {
    await provider.refresh();
    if (!mounted) return;

    final message = provider.errorMessage;
    if (message != null && provider.products.isNotEmpty) {
      provider.clearError();
      _showSnack(message, isError: true);
    }
  }

  /// Safe to call even if the controller is not attached to a list.
  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const ProductFormScreen()));
    if (created == true && mounted) {
      _showSnack('Product added successfully');
    }
  }

  Future<void> _openEditForm(Product product) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ProductFormScreen(product: product)),
    );
    if (updated == true && mounted) {
      _showSnack('Product updated successfully');
    }
  }

  Future<void> _confirmDelete(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text('"${product.title}" will be removed from the list.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size(88, 44),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<ProductListProvider>();
    final success = await provider.removeProduct(product.id);
    if (!mounted) return;
    _showSnack(
      success ? 'Product deleted' : 'Failed to delete product',
      isError: !success,
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Catalog'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _SearchField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: _onSearchChanged,
              onClear: () {
                _searchController.clear();
                _debounce?.cancel();
                context.read<ProductListProvider>().clearSearch();
              },
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateForm,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add'),
      ),
      body: Stack(
        children: [
          Consumer<ProductListProvider>(
            builder: (context, provider, _) {
              switch (provider.status) {
                case ListStatus.initial:
                case ListStatus.loading:
                  return const ProductListSkeleton();

                case ListStatus.error:
                  return ErrorView(
                    message: provider.errorMessage ?? 'Something went wrong.',
                    onRetry: provider.loadInitial,
                  );

                case ListStatus.empty:
                  return RefreshIndicator(
                    onRefresh: () => _handleRefresh(provider),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.sizeOf(context).height * 0.6,
                          child: EmptyView(
                            query: provider.query,
                            onReset: () {
                              _searchController.clear();
                              provider.clearSearch();
                            },
                          ),
                        ),
                      ],
                    ),
                  );

                case ListStatus.loaded:
                case ListStatus.loadingMore:
                  return RefreshIndicator(
                    onRefresh: () => _handleRefresh(provider),
                    child: _ProductList(
                      controller: _scrollController,
                      provider: provider,
                      onEdit: _openEditForm,
                      onDelete: _confirmDelete,
                    ),
                  );
              }
            },
          ),
          // Scroll-to-top sits just above the FAB, where the thumb already is.
          // It only appears once the user has scrolled past a screen or so.
          Positioned(
            right: 16,
            bottom: 88,
            child: ValueListenableBuilder<bool>(
              valueListenable: _showScrollToTop,
              builder: (context, show, _) {
                return AnimatedOpacity(
                  opacity: show ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: IgnorePointer(
                    ignoring: !show,
                    child: FloatingActionButton.small(
                      heroTag: 'scrollToTop',
                      onPressed: _scrollToTop,
                      tooltip: 'Back to top',
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      elevation: 2,
                      child: const Icon(Icons.arrow_upward_rounded),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      // A stable key keeps the same element (and therefore the same text input
      // connection) across rebuilds. Without it, swapping the suffix icon on
      // the first keystroke can drop the connection, so only one character
      // registers.
      key: const ValueKey('product-search-field'),
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search products...',
        prefixIcon: const Icon(Icons.search_rounded),
        // Always occupy the suffix slot; only its contents change. Toggling
        // between a widget and nothing is what destabilises the decoration.
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            return AnimatedOpacity(
              opacity: value.text.isEmpty ? 0 : 1,
              duration: const Duration(milliseconds: 150),
              child: IgnorePointer(
                ignoring: value.text.isEmpty,
                child: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Clear',
                  onPressed: onClear,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ProductList extends StatelessWidget {
  const _ProductList({
    required this.controller,
    required this.provider,
    required this.onEdit,
    required this.onDelete,
  });

  final ScrollController controller;
  final ProductListProvider provider;
  final ValueChanged<Product> onEdit;
  final ValueChanged<Product> onDelete;

  @override
  Widget build(BuildContext context) {
    final products = provider.products;
    final isLoadingMore = provider.status == ListStatus.loadingMore;

    return ListView.separated(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      // +1 for the footer (loading indicator or end-of-list note).
      itemCount: products.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == products.length) {
          return _ListFooter(
            isLoadingMore: isLoadingMore,
            hasMore: provider.hasMore,
            total: provider.total,
            loaded: products.length,
            isSearching: provider.isSearching,
          );
        }

        final product = products[index];
        return ProductCard(
          product: product,
          matchReason: provider.matchReason(product),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ProductDetailScreen(product: product),
            ),
          ),
          onEdit: () => onEdit(product),
          onDelete: () => onDelete(product),
        );
      },
    );
  }
}

/// Footer list.
class _ListFooter extends StatelessWidget {
  const _ListFooter({
    required this.isLoadingMore,
    required this.hasMore,
    required this.total,
    required this.loaded,
    required this.isSearching,
  });

  final bool isLoadingMore;
  final bool hasMore;
  final int total;
  final int loaded;
  final bool isSearching;

  @override
  Widget build(BuildContext context) {
    if (isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }

    if (hasMore) {
      // Leave room so scrolling can still trigger loadMore.
      return const SizedBox(height: 40);
    }

    // While searching, report the API's match count so the number lines up
    // with the result set rather than the size of the whole catalog.
    final label = isSearching
        ? 'Showing $loaded of $total ${total == 1 ? 'match' : 'matches'}'
        : 'Showing $loaded of $total products';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
