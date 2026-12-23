import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/servo_theme.dart';
import 'customer_home_page.dart';

class CustomerSavedServicesPage extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String customerPhone;

  const CustomerSavedServicesPage({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
  });

  @override
  State<CustomerSavedServicesPage> createState() =>
      CustomerSavedServicesPageState();
}

class CustomerSavedServicesPageState extends State<CustomerSavedServicesPage> {
  static const Color primary = Color(0xFF1769E8);
  static const Color dark = Color(0xFF142B55);

  List<BrowseListing> _saved = [];
  bool _loading = true;
  String? _error;
  final Set<String> _removing = {};

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null || user.id != widget.customerId) {
        throw StateError('Sign in as this customer to view saved services.');
      }

      final savedRows = await client
          .from('saved_services')
          .select('service_id, created_at')
          .eq('profile_id', user.id)
          .order('created_at', ascending: false);
      final serviceIds =
          savedRows.map((row) => row['service_id'].toString()).toSet().toList();

      if (serviceIds.isEmpty) {
        if (!mounted) return;
        setState(() {
          _saved = [];
          _loading = false;
        });
        return;
      }

      final serviceRows = await client
          .from('services')
          .select(
            'id, professional_id, category_id, category_name, service_name, '
            'price, currency_code, unit',
          )
          .inFilter('id', serviceIds)
          .eq('is_active', true);

      final professionalIds =
          serviceRows
              .map((row) => row['professional_id']?.toString())
              .whereType<String>()
              .toSet()
              .toList();
      final profileRows =
          professionalIds.isEmpty
              ? <Map<String, dynamic>>[]
              : await client
                  .from('profiles')
                  .select('id, name, whatsapp, city, area')
                  .eq('role', 'professional')
                  .inFilter('id', professionalIds);

      final profilesById = <String, Map<String, dynamic>>{
        for (final profile in profileRows)
          profile['id'].toString(): Map<String, dynamic>.from(profile),
      };
      final listings =
          serviceRows.map<BrowseListing>((row) {
            final professionalId = row['professional_id'].toString();
            final profile = profilesById[professionalId];
            final categoryName =
                row['category_name']?.toString().trim().isNotEmpty == true
                    ? row['category_name'].toString()
                    : 'Service';
            final categoryIcon = _categoryIcon(categoryName);
            final categoryColor = _categoryColor(categoryName);
            return BrowseListing(
              serviceId: row['id'].toString(),
              professionalId: professionalId,
              professionalName:
                  profile?['name']?.toString().trim().isNotEmpty == true
                      ? profile!['name'].toString().trim()
                      : 'Professional',
              professionalPhone: profile?['whatsapp']?.toString(),
              professionalCity: profile?['city']?.toString(),
              professionalArea: profile?['area']?.toString(),
              categoryId: (row['category_id'] as num?)?.toInt(),
              categoryName: categoryName,
              serviceName: row['service_name']?.toString() ?? 'Service',
              serviceDescription: null,
              price: (row['price'] as num?)?.toDouble(),
              currencyCode: row['currency_code']?.toString() ?? 'PKR',
              unit: row['unit']?.toString(),
              categoryIcon: categoryIcon,
              categoryColor: categoryColor,
            );
          }).toList();

      listings.sort((a, b) {
        final aIndex = serviceIds.indexOf(a.serviceId);
        final bIndex = serviceIds.indexOf(b.serviceId);
        return aIndex.compareTo(bIndex);
      });

      if (!mounted) return;
      setState(() {
        _saved = listings;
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

  Future<void> _remove(BrowseListing listing) async {
    if (_removing.contains(listing.serviceId)) return;
    setState(() => _removing.add(listing.serviceId));
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null || user.id != widget.customerId) {
        throw StateError('Sign in as this customer to remove saved services.');
      }
      await client
          .from('saved_services')
          .delete()
          .eq('profile_id', user.id)
          .eq('service_id', listing.serviceId);
      if (!mounted) return;
      setState(() {
        _saved.removeWhere((item) => item.serviceId == listing.serviceId);
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not remove saved service: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _removing.remove(listing.serviceId));
    }
  }

  static IconData _categoryIcon(String name) {
    final value = name.toLowerCase();
    if (value.contains('clean')) return Icons.cleaning_services;
    if (value.contains('plumb') ||
        value.contains('leak') ||
        value.contains('drain') ||
        value.contains('pipe')) {
      return Icons.plumbing;
    }
    if (value.contains('electric')) return Icons.electrical_services;
    if (value.contains('carpent')) return Icons.handyman;
    if (value.contains('paint')) return Icons.format_paint;
    return Icons.build_circle;
  }

  static Color _categoryColor(String name) {
    final value = name.toLowerCase();
    if (value.contains('clean')) return const Color(0xFF1769E8);
    if (value.contains('plumb')) return const Color(0xFF1D4ED8);
    if (value.contains('electric')) return const Color(0xFF2563EB);
    if (value.contains('carpent')) return const Color(0xFF1E5ACB);
    if (value.contains('paint')) return const Color(0xFF3B82F6);
    return dark;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        title: const Text('Saved Services'),
        actions: [
          IconButton(
            onPressed: _loading ? null : reload,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: primary),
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
      return const Center(child: CircularProgressIndicator(color: primary));
    }
    if (_error != null) {
      return ServoStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: ServoColors.danger,
        title: 'Could not load saved services',
        message: _error!,
        action: ElevatedButton.icon(
          onPressed: reload,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Retry'),
        ),
      );
    }
    if (_saved.isEmpty) {
      return const ServoStateView(
        icon: Icons.bookmark_border_rounded,
        title: 'No saved services',
        message: 'Save a service from the Home page to find it quickly here.',
      );
    }

    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        itemCount: _saved.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final listing = _saved[index];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ServoCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => TechnicianProfilePage(
                            listing: listing,
                            customerName: widget.customerName,
                            customerId: widget.customerId,
                            customerPhone: widget.customerPhone,
                          ),
                    ),
                  );
                },
                padding: const EdgeInsets.all(16),
                radius: 18,
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            listing.categoryColor,
                            listing.categoryColor.withValues(alpha: 0.78),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        listing.categoryIcon,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listing.serviceName,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: ServoColors.navy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Flexible(
                                child: ServoStatusPill(
                                  label: listing.categoryName,
                                  color: listing.categoryColor,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  listing.professionalName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: ServoColors.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            listing.priceLabel,
                            style: const TextStyle(
                              color: primary,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed:
                          _removing.contains(listing.serviceId)
                              ? null
                              : () => _remove(listing),
                      tooltip: 'Unsave',
                      icon:
                          _removing.contains(listing.serviceId)
                              ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : const Icon(
                                Icons.bookmark_remove_rounded,
                                color: primary,
                              ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
