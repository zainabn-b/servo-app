import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/servo_theme.dart';

class TechnicianServicesPage extends StatefulWidget {
  final String professionalId;

  const TechnicianServicesPage({super.key, required this.professionalId});

  @override
  State<TechnicianServicesPage> createState() => _TechnicianServicesPageState();
}

class _TechnicianServicesPageState extends State<TechnicianServicesPage> {
  static const Color primary = Color(0xFF1769E8);
  static const Color dark = Color(0xFF142B55);

  List<_ProfessionalService> _services = [];
  final Set<String> _updatingServiceIds = {};
  bool _loading = true;
  bool _openingForm = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  Future<void> _loadServices() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null || user.id != widget.professionalId) {
        throw StateError('Sign in as this professional to view services.');
      }

      final rows = await client
          .from('services')
          .select(
            'id, professional_id, category_id, category_name, service_name, '
            'price, currency_code, unit, is_active, created_at',
          )
          .eq('professional_id', user.id)
          .order('created_at', ascending: false);

      final services =
          rows
              .map(
                (row) => _ProfessionalService.fromMap(
                  Map<String, dynamic>.from(row),
                ),
              )
              .toList();

      if (!mounted) return;
      setState(() {
        _services = services;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openAddService([_ProfessionalService? service]) async {
    setState(() => _openingForm = true);

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null || user.id != widget.professionalId) {
        throw StateError('Sign in as this professional to manage services.');
      }

      final rows = await client
          .from('service_categories')
          .select('id, name, parent_id, sort_order')
          .order('sort_order')
          .order('name');
      final categoryNames = <int, String>{
        for (final row in rows)
          (row['id'] as num).toInt(): row['name'] as String,
      };
      final categories =
          rows.map((row) {
            final parentId = (row['parent_id'] as num?)?.toInt();
            return _ServiceCategory(
              id: (row['id'] as num).toInt(),
              name: row['name'] as String,
              parentName: parentId == null ? null : categoryNames[parentId],
            );
          }).toList();

      if (categories.isEmpty) {
        throw StateError('No service categories are available.');
      }
      if (!mounted) return;

      final created = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder:
            (_) => _AddServiceSheet(
              professionalId: user.id,
              categories: categories,
              service: service,
            ),
      );

      if (created == true && mounted) {
        await _loadServices();
        if (mounted) {
          _showMessage(
            service == null
                ? 'Service added successfully.'
                : 'Service updated successfully.',
          );
        }
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Could not ${service == null ? 'add' : 'edit'} service: $error',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _openingForm = false);
    }
  }

  Future<void> _toggleServiceActive(_ProfessionalService service) async {
    if (_updatingServiceIds.contains(service.id)) return;
    final nextIsActive = !service.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(
              nextIsActive ? 'Activate service?' : 'Deactivate service?',
            ),
            content: Text(
              nextIsActive
                  ? 'This service will become visible to customers.'
                  : 'Customers will no longer see this service.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(nextIsActive ? 'Activate' : 'Deactivate'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;

    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || user.id != widget.professionalId) {
      _showMessage('Sign in as this professional to manage services.');
      return;
    }

    setState(() => _updatingServiceIds.add(service.id));
    try {
      await client
          .from('services')
          .update({'is_active': nextIsActive})
          .eq('id', service.id)
          .eq('professional_id', user.id);

      await _loadServices();
      if (mounted) {
        _showMessage(
          nextIsActive ? 'Service activated.' : 'Service deactivated.',
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Could not update service status: $error', isError: true);
      }
    } finally {
      if (mounted) setState(() => _updatingServiceIds.remove(service.id));
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      appBar: AppBar(
        title: const Text('My Services'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              onPressed: _openingForm ? null : _openAddService,
              icon:
                  _openingForm
                      ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                      : const Icon(Icons.add_rounded, size: 18),
              label: Text(_openingForm ? 'Loading' : 'Add Service'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: ServoColors.border),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return _MessageState(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load your services',
        detail: _error!,
        action: TextButton.icon(
          onPressed: _loadServices,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      );
    }

    if (_services.isEmpty) {
      return _MessageState(
        icon: Icons.home_repair_service_outlined,
        title: 'No services yet',
        detail: 'Your service listings will appear here.',
        action: const SizedBox.shrink(),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadServices,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        itemCount: _services.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder:
            (context, index) => _ServiceCard(
              service: _services[index],
              primary: primary,
              dark: dark,
              isUpdating: _updatingServiceIds.contains(_services[index].id),
              onEdit: () => _openAddService(_services[index]),
              onToggle: () => _toggleServiceActive(_services[index]),
            ),
      ),
    );
  }
}

class _ServiceCategory {
  final int id;
  final String name;
  final String? parentName;

  const _ServiceCategory({
    required this.id,
    required this.name,
    required this.parentName,
  });

  String get label => parentName == null ? name : '$parentName · $name';
}

class _AddServiceSheet extends StatefulWidget {
  final String professionalId;
  final List<_ServiceCategory> categories;
  final _ProfessionalService? service;

  const _AddServiceSheet({
    required this.professionalId,
    required this.categories,
    this.service,
  });

  @override
  State<_AddServiceSheet> createState() => _AddServiceSheetState();
}

class _AddServiceSheetState extends State<_AddServiceSheet> {
  static const Color primary = Color(0xFF1769E8);
  static const Color dark = Color(0xFF142B55);

  String get _currencyCode => widget.service?.currencyCode ?? 'PKR';

  final _formKey = GlobalKey<FormState>();
  final _serviceNameController = TextEditingController();
  final _priceController = TextEditingController();
  final _unitController = TextEditingController();

  int? _selectedCategoryId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final service = widget.service;
    if (service != null) {
      _selectedCategoryId = service.categoryId;
      _serviceNameController.text = service.serviceName;
      _priceController.text = service.price?.toStringAsFixed(2) ?? '';
      _unitController.text = service.unit ?? '';
    } else {
      _unitController.text = 'hour';
    }
  }

  @override
  void dispose() {
    _serviceNameController.dispose();
    _priceController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || user.id != widget.professionalId) {
      setState(
        () => _error = 'Sign in as this professional to manage services.',
      );
      return;
    }

    final category = widget.categories.firstWhere(
      (item) => item.id == _selectedCategoryId,
    );
    final price = double.parse(_priceController.text.trim());

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final values = {
        'category_id': category.id,
        'category_name': category.name,
        'service_name': _serviceNameController.text.trim(),
        'price': price,
        'currency_code': _currencyCode,
        'unit': 'hour',
      };
      final service = widget.service;
      if (service == null) {
        await client.from('services').insert({
          'professional_id': user.id,
          ...values,
          'image_urls': <String>[],
        });
      } else {
        final updated =
            await client
                .from('services')
                .update(values)
                .eq('id', service.id)
                .eq('professional_id', user.id)
                .select('id')
                .maybeSingle();
        if (updated == null) throw StateError('The service was not updated.');
      }

      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _validatePrice(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter a price in $_currencyCode';
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
      return 'Enter a positive price with up to 2 decimal places';
    }
    final price = double.tryParse(text);
    if (price == null || !price.isFinite || price <= 0) {
      return 'Price must be greater than zero';
    }
    if (price > 9999999999.99) return 'Price is too large';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.service != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isEditing ? 'Edit Service' : 'Add Service',
                          style: TextStyle(
                            color: dark,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed:
                            _saving ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    initialValue: _selectedCategoryId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items:
                        widget.categories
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
                        _saving
                            ? null
                            : (value) =>
                                setState(() => _selectedCategoryId = value),
                    validator:
                        (value) =>
                            value == null ? 'Select a service category' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _serviceNameController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Service name',
                      prefixIcon: Icon(Icons.home_repair_service_outlined),
                    ),
                    validator:
                        (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter a service name'
                                : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _priceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Hourly rate ($_currencyCode)',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                    validator: _validatePrice,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _unitController,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Rate unit',
                      helperText: 'Customer totals are calculated by the hour.',
                      prefixIcon: Icon(Icons.straighten_outlined),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Could not ${isEditing ? 'save changes' : 'add service'}: $_error',
                        style: TextStyle(
                          color: Colors.red.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child:
                          _saving
                              ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                              : Text(
                                isEditing ? 'Save Changes' : 'Save Service',
                              ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfessionalService {
  final String id;
  final int? categoryId;
  final String categoryName;
  final String serviceName;
  final double? price;
  final String currencyCode;
  final String? unit;
  final bool isActive;

  const _ProfessionalService({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.serviceName,
    required this.price,
    required this.currencyCode,
    required this.unit,
    required this.isActive,
  });

  factory _ProfessionalService.fromMap(Map<String, dynamic> row) {
    return _ProfessionalService(
      id: row['id'] as String,
      categoryId: (row['category_id'] as num?)?.toInt(),
      categoryName: row['category_name'] as String,
      serviceName: row['service_name'] as String,
      price: (row['price'] as num?)?.toDouble(),
      currencyCode: (row['currency_code'] as String? ?? 'PKR').trim(),
      unit: row['unit'] as String?,
      isActive: row['is_active'] as bool,
    );
  }

  String get priceLabel {
    if (price == null) return 'Price on request';
    final amount =
        price == price!.roundToDouble()
            ? price!.toStringAsFixed(0)
            : price!.toStringAsFixed(2);
    final unitLabel =
        unit?.trim().isNotEmpty == true ? ' / ${unit!.trim()}' : '';
    final currency = switch (currencyCode.toUpperCase()) {
      'USD' => '\$',
      '' => '',
      _ => '$currencyCode ',
    };
    return '$currency$amount$unitLabel';
  }
}

class _ServiceCard extends StatelessWidget {
  final _ProfessionalService service;
  final Color primary;
  final Color dark;
  final bool isUpdating;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  const _ServiceCard({
    required this.service,
    required this.primary,
    required this.dark,
    required this.isUpdating,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = service.isActive ? Colors.green : Colors.grey;

    return ServoCard(
      padding: const EdgeInsets.all(18),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  service.serviceName,
                  style: TextStyle(
                    color: dark,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ServoStatusPill(
                label: service.isActive ? 'Active' : 'Inactive',
                color: statusColor,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.category_outlined, size: 16, color: primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  service.categoryName,
                  style: const TextStyle(
                    color: ServoColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            service.priceLabel,
            style: TextStyle(
              color: primary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: isUpdating ? null : onEdit,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: isUpdating ? null : onToggle,
                icon:
                    isUpdating
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : Icon(
                          service.isActive
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                label: Text(service.isActive ? 'Deactivate' : 'Activate'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final Widget action;

  const _MessageState({
    required this.icon,
    required this.title,
    required this.detail,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF142B55),
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 12),
            action,
          ],
        ),
      ),
    );
  }
}
