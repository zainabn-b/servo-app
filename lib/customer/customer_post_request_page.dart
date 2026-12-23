import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/servo_theme.dart';

class CustomerPostRequestPage extends StatefulWidget {
  final String customerId;

  const CustomerPostRequestPage({super.key, required this.customerId});

  @override
  State<CustomerPostRequestPage> createState() =>
      _CustomerPostRequestPageState();
}

class _CustomerPostRequestPageState extends State<CustomerPostRequestPage> {
  static const Color primary = Color(0xFF1769E8);
  static const Color dark = Color(0xFF142B55);

  final _formKey = GlobalKey<FormState>();
  final _serviceController = TextEditingController();
  final _addressController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _budgetController = TextEditingController();

  List<_PostCategory> _categories = [];
  int? _selectedCategoryId;
  bool _loadingCategories = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _serviceController.dispose();
    _addressController.dispose();
    _descriptionController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _loadingCategories = true;
      _error = null;
    });
    try {
      final rows = await Supabase.instance.client
          .from('service_categories')
          .select('id, name, parent_id, sort_order')
          .order('sort_order')
          .order('name');
      final names = <int, String>{
        for (final row in rows)
          (row['id'] as num).toInt(): row['name'] as String,
      };
      final categories =
          rows
              .map(
                (row) => _PostCategory(
                  id: (row['id'] as num).toInt(),
                  name: row['name'] as String,
                  parentName:
                      row['parent_id'] == null
                          ? null
                          : names[(row['parent_id'] as num).toInt()],
                ),
              )
              .toList();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _loadingCategories = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loadingCategories = false;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || user.id != widget.customerId) {
      setState(() => _error = 'Sign in as this customer to post a request.');
      return;
    }

    final category = _categories.firstWhere(
      (item) => item.id == _selectedCategoryId,
    );
    final budget = _budgetController.text.trim();
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await client.from('orders').insert({
        'customer_id': user.id,
        'category_name': category.name,
        'service_name': _serviceController.text.trim(),
        'order_type': 'customer_post',
        'status': 'waiting',
        'price_offer': budget.isEmpty ? null : double.parse(budget),
        'currency_code': 'PKR',
        'description':
            _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
        'location': {'address': _addressController.text.trim()},
      });

      if (!mounted) return;
      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _validateBudget(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
      return 'Enter a positive PKR amount with up to 2 decimals';
    }
    final amount = double.tryParse(text);
    if (amount == null || !amount.isFinite || amount <= 0) {
      return 'Budget must be greater than zero';
    }
    if (amount > 9999999999.99) return 'Budget is too large';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      appBar: AppBar(
        title: const Text('Post a Service Request'),
        backgroundColor: Colors.white,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: ServoColors.border),
        ),
      ),
      body:
          _loadingCategories
              ? const Center(child: CircularProgressIndicator())
              : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: ServoCard(
                      padding: const EdgeInsets.all(24),
                      radius: 22,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: ServoColors.backgroundSoft,
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: const Icon(
                                    Icons.post_add_rounded,
                                    color: primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Describe the service you need',
                                        style: TextStyle(
                                          color: dark,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        'Verified professionals will apply with offers.',
                                        style: TextStyle(
                                          color: ServoColors.textMuted,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (_categories.isEmpty && _error == null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: ServoColors.dangerBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'No service categories are available.',
                                  style: TextStyle(color: ServoColors.danger),
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            DropdownButtonFormField<int>(
                              initialValue: _selectedCategoryId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Category',
                                prefixIcon: Icon(
                                  Icons.category_outlined,
                                  color: primary,
                                ),
                              ),
                              items:
                                  _categories
                                      .map(
                                        (category) => DropdownMenuItem<int>(
                                          value: category.id,
                                          child: Text(
                                            category.label,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged:
                                  _submitting
                                      ? null
                                      : (value) => setState(
                                        () => _selectedCategoryId = value,
                                      ),
                              validator:
                                  (value) =>
                                      value == null
                                          ? 'Select a category'
                                          : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _serviceController,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Service needed',
                                prefixIcon: Icon(
                                  Icons.home_repair_service_outlined,
                                  color: primary,
                                ),
                              ),
                              validator:
                                  (value) =>
                                      value == null || value.trim().isEmpty
                                          ? 'Describe the service you need'
                                          : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _addressController,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Service address',
                                prefixIcon: Icon(
                                  Icons.location_on_outlined,
                                  color: primary,
                                ),
                              ),
                              validator:
                                  (value) =>
                                      value == null || value.trim().isEmpty
                                          ? 'Enter the service address'
                                          : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _budgetController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Budget in PKR (optional)',
                                prefixIcon: Icon(
                                  Icons.payments_outlined,
                                  color: primary,
                                ),
                              ),
                              validator: _validateBudget,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _descriptionController,
                              minLines: 2,
                              maxLines: 4,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Additional details (optional)',
                                alignLabelWithHint: true,
                                prefixIcon: Icon(
                                  Icons.notes_outlined,
                                  color: primary,
                                ),
                              ),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: ServoColors.dangerBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: ServoColors.danger,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              if (!_loadingCategories && _categories.isEmpty)
                                TextButton(
                                  onPressed: _loadCategories,
                                  child: const Text('Retry'),
                                ),
                            ],
                            const SizedBox(height: 22),
                            SizedBox(
                              height: 52,
                              child: ElevatedButton.icon(
                                onPressed:
                                    _submitting ||
                                            _categories.isEmpty ||
                                            _loadingCategories
                                        ? null
                                        : _submit,
                                icon:
                                    _submitting
                                        ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                        : const Icon(Icons.send_rounded),
                                label: Text(
                                  _submitting ? 'Posting...' : 'Post Request',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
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

class _PostCategory {
  final int id;
  final String name;
  final String? parentName;

  const _PostCategory({
    required this.id,
    required this.name,
    required this.parentName,
  });

  String get label => parentName == null ? name : '$parentName · $name';
}
