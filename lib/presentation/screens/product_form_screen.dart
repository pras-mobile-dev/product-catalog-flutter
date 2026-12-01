import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/product.dart';
import '../providers/product_list_provider.dart';

/// Add/edit product form. One screen handles both modes because the fields
/// and validation rules are identical. The mode is decided by whether
/// [product] is null.
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.product});

  /// null = create, non-null = edit.
  final Product? product;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _categoryController;
  late final TextEditingController _brandController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockController;

  bool _isSaving = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _titleController = TextEditingController(text: p?.title ?? '');
    _descriptionController = TextEditingController(text: p?.description ?? '');
    _categoryController = TextEditingController(text: p?.category ?? '');
    _brandController = TextEditingController(text: p?.brand ?? '');
    _priceController = TextEditingController(
      text: p == null ? '' : p.price.toStringAsFixed(2),
    );
    _stockController = TextEditingController(
      text: p == null ? '' : '${p.stock}',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _brandController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Validate every field first.
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final provider = context.read<ProductListProvider>();
    final product = Product(
      id: widget.product?.id ?? DateTime.now().millisecondsSinceEpoch,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _categoryController.text.trim(),
      price: double.parse(_priceController.text.trim()),
      stock: int.parse(_stockController.text.trim()),
      rating: widget.product?.rating ?? 0,
      thumbnail: widget.product?.thumbnail ?? '',
      brand: _brandController.text.trim().isEmpty
          ? null
          : _brandController.text.trim(),
    );

    final success = _isEditing
        ? await provider.editProduct(product)
        : await provider.addProduct(product);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Failed to save product'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Product' : 'Add Product')),
      body: Form(
        key: _formKey,
        // Validate as the user types, once a field is touched.
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _SectionLabel('Product Information'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _titleController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Product name *',
                hintText: 'e.g. Running Shoes Pro',
                prefixIcon: Icon(Icons.inventory_2_outlined),
              ),
              validator: _validateTitle,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              decoration: const InputDecoration(
                labelText: 'Description *',
                hintText: 'Briefly describe the product',
                alignLabelWithHint: true,
              ),
              validator: _validateDescription,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _categoryController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Category *',
                hintText: 'e.g. footwear',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              validator: _validateCategory,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _brandController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Brand (optional)',
                hintText: 'e.g. Nike',
                prefixIcon: Icon(Icons.business_outlined),
              ),
            ),
            const SizedBox(height: 24),
            _SectionLabel('Price & Stock'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
              inputFormatters: [
                // Digits and a single decimal point.
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              decoration: const InputDecoration(
                labelText: 'Price *',
                hintText: '0.00',
                prefixIcon: Icon(Icons.attach_money_rounded),
                prefixText: '\$ ',
              ),
              validator: _validatePrice,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _stockController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Stock *',
                hintText: '0',
                prefixIcon: Icon(Icons.warehouse_outlined),
              ),
              validator: _validateStock,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _isSaving ? null : _submit,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(
                _isSaving
                    ? 'Menyimpan...'
                    : (_isEditing ? 'Save Changes' : 'Add Product'),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // Validation

  String? _validateTitle(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Product name is required';
    if (text.length < 3) return 'Product name must be at least 3 characters';
    if (text.length > 100) return 'Product name must be at most 100 characters';
    return null;
  }

  String? _validateDescription(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Description is required';
    if (text.length < 10) return 'Description must be at least 10 characters';
    return null;
  }

  String? _validateCategory(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Category is required';
    if (!RegExp(r'^[a-zA-Z\s-]+$').hasMatch(text)) {
      return 'Category may only contain letters, spaces, and hyphens';
    }
    return null;
  }

  String? _validatePrice(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Price is required';
    final price = double.tryParse(text);
    if (price == null) return 'Price must be a number';
    if (price <= 0) return 'Price must be greater than 0';
    if (price > 1000000) return 'Price is too large';
    return null;
  }

  String? _validateStock(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Stock is required';
    final stock = int.tryParse(text);
    if (stock == null) return 'Stock must be a whole number';
    if (stock < 0) return 'Stock cannot be negative';
    if (stock > 100000) return 'Stock is too large';
    return null;
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
