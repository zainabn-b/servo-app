import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/servo_theme.dart';
import 'customer_order.dart';
import 'order_attachment_path.dart';
import 'customer_post_request_page.dart';
import 'customer_reviews.dart';

class _BrowseCategory {
  final int id;
  final String name;
  final int? parentId;
  final IconData icon;
  final Color color;

  const _BrowseCategory({
    required this.id,
    required this.name,
    required this.parentId,
    required this.icon,
    required this.color,
  });
}

class BrowseListing {
  final String serviceId;
  final String professionalId;
  final String professionalName;
  final String? professionalPhone;
  final String? professionalCity;
  final String? professionalArea;
  final bool professionalAvailable;
  final int? categoryId;
  final String categoryName;
  final String serviceName;
  final String? serviceDescription;
  final double? price;
  final String currencyCode;
  final String? unit;
  final IconData categoryIcon;
  final Color categoryColor;

  const BrowseListing({
    required this.serviceId,
    required this.professionalId,
    required this.professionalName,
    required this.professionalPhone,
    required this.professionalCity,
    this.professionalArea,
    this.professionalAvailable = true,
    required this.categoryId,
    required this.categoryName,
    required this.serviceName,
    required this.serviceDescription,
    required this.price,
    required this.currencyCode,
    required this.unit,
    required this.categoryIcon,
    required this.categoryColor,
  });

  String get priceLabel {
    if (price == null) return 'Price on request';

    final amount =
        price == price!.roundToDouble()
            ? price!.toStringAsFixed(0)
            : price!.toStringAsFixed(2);
    final currency = switch (currencyCode.toUpperCase()) {
      'USD' => '\$',
      '' => '',
      _ => '$currencyCode ',
    };
    final unitLabel = unit?.trim().isNotEmpty == true ? '/${unit!.trim()}' : '';
    return '$currency$amount$unitLabel';
  }
}

class CustomerHomePage extends StatefulWidget {
  final String userName;
  final String userId;
  final String userPhone;
  const CustomerHomePage({
    super.key,
    required this.userName,
    required this.userId,
    required this.userPhone,
  });

  @override
  State<CustomerHomePage> createState() => _CustomerHomePageState();
}

class _CustomerHomePageState extends State<CustomerHomePage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  _BrowseCategory? _selectedCategory;
  List<_BrowseCategory> _categories = [];
  List<BrowseListing> _listings = [];
  final Map<String, bool> _availabilityByProfessional = {};
  final Set<String> _savedServiceIds = {};
  bool _isLoading = true;
  String? _categoryLoadError;
  String? _listingLoadError;

  static const Color primary = Color(0xFF1769E8);
  static const Color dark = Color(0xFF142B55);

  @override
  void initState() {
    super.initState();
    _loadBrowseData();
  }

  Future<void> _loadBrowseData() async {
    setState(() {
      _isLoading = true;
      _categoryLoadError = null;
      _listingLoadError = null;
    });

    final client = Supabase.instance.client;
    final session = client.auth.currentSession;
    final expiresAt = session?.expiresAt;
    final hasActiveSession =
        session != null &&
        (expiresAt == null ||
            expiresAt > DateTime.now().millisecondsSinceEpoch ~/ 1000);
    debugPrint(
      '[CustomerBrowse] project=${Uri.parse(client.rest.url).host}, '
      'activeSession=$hasActiveSession, '
      'authenticatedUserMatchesPage=${client.auth.currentUser?.id == widget.userId}',
    );

    try {
      final savedRows = await client
          .from('saved_services')
          .select('service_id')
          .eq('profile_id', widget.userId);
      _savedServiceIds
        ..clear()
        ..addAll(savedRows.map((row) => row['service_id'].toString()));
    } on PostgrestException catch (error) {
      debugPrint('[CustomerBrowse][saved_services] ${error.toString()}');
    } catch (error) {
      debugPrint('[CustomerBrowse][saved_services] $error');
    }

    final categoryNames = <int, String>{};
    var categoryRows = <Map<String, dynamic>>[];
    try {
      final response = await client
          .from('service_categories')
          .select('id, name, parent_id, sort_order')
          .order('sort_order')
          .order('name');
      debugPrint(
        '[CustomerBrowse][service_categories] success rows=${response.length}',
      );
      categoryRows =
          response.map((row) => Map<String, dynamic>.from(row)).toList();
      categoryNames.addAll({
        for (final row in categoryRows)
          (row['id'] as num).toInt(): row['name'] as String,
      });
      final categories =
          categoryRows.map((row) {
            final id = (row['id'] as num).toInt();
            final parentId = (row['parent_id'] as num?)?.toInt();
            final styleName =
                parentId == null
                    ? row['name'] as String
                    : categoryNames[parentId] ?? row['name'] as String;
            return _BrowseCategory(
              id: id,
              name: row['name'] as String,
              parentId: parentId,
              icon: _categoryIcon(styleName),
              color: _categoryColor(styleName),
            );
          }).toList();
      if (!mounted) return;
      setState(() => _categories = categories);
    } on PostgrestException catch (error, stackTrace) {
      _logBrowseQueryError('service_categories', error, stackTrace);
      if (!mounted) return;
      setState(() => _categoryLoadError = error.toString());
    } catch (error, stackTrace) {
      _logBrowseQueryError('service_categories', error, stackTrace);
      if (!mounted) return;
      setState(() => _categoryLoadError = error.toString());
    }

    final listingErrors = <String>[];
    var serviceRows = <Map<String, dynamic>>[];
    try {
      final response = await client
          .from('services')
          .select(
            'id, professional_id, category_id, category_name, service_name, description, price, currency_code, unit',
          )
          .eq('is_active', true)
          .order('created_at', ascending: false);
      debugPrint('[CustomerBrowse][services] success rows=${response.length}');
      serviceRows =
          response.map((row) => Map<String, dynamic>.from(row)).toList();
    } on PostgrestException catch (error, stackTrace) {
      _logBrowseQueryError('services', error, stackTrace);
      listingErrors.add('services: ${error.toString()}');
    } catch (error, stackTrace) {
      _logBrowseQueryError('services', error, stackTrace);
      listingErrors.add('services: $error');
    }

    var activeProfessionalIds = <String>{};
    try {
      final response = await client
          .from('professionals')
          .select('profile_id, badge_status, availability_status');
      debugPrint(
        '[CustomerBrowse][professionals] success rows=${response.length}',
      );
      activeProfessionalIds =
          response.map((row) => row['profile_id'] as String).toSet();
      final availabilityById = {
        for (final row in response)
          row['profile_id'] as String: row['availability_status'] == 'available',
      };
      // Keep availability attached to the listings below.
      _availabilityByProfessional
        ..clear()
        ..addAll(availabilityById);
    } on PostgrestException catch (error, stackTrace) {
      _logBrowseQueryError('professionals', error, stackTrace);
      listingErrors.add('professionals: ${error.toString()}');
    } catch (error, stackTrace) {
      _logBrowseQueryError('professionals', error, stackTrace);
      listingErrors.add('professionals: $error');
    }

    var profileRows = <Map<String, dynamic>>[];
    if (activeProfessionalIds.isNotEmpty) {
      try {
        final response = await client
            .from('profiles')
            .select('id, name, whatsapp, city, area')
            .eq('role', 'professional')
            .inFilter('id', activeProfessionalIds.toList());
        debugPrint(
          '[CustomerBrowse][profiles] success rows=${response.length}',
        );
        profileRows =
            response.map((row) => Map<String, dynamic>.from(row)).toList();
      } on PostgrestException catch (error, stackTrace) {
        _logBrowseQueryError('profiles', error, stackTrace);
        listingErrors.add('profiles: ${error.toString()}');
      } catch (error, stackTrace) {
        _logBrowseQueryError('profiles', error, stackTrace);
        listingErrors.add('profiles: $error');
      }
    } else {
      debugPrint(
        '[CustomerBrowse][profiles] skipped: no professional IDs returned',
      );
    }

    final profilesById = <String, Map<String, dynamic>>{
      for (final profile in profileRows) profile['id'] as String: profile,
    };
    final listings = <BrowseListing>[];
    for (final row in serviceRows) {
      final professionalId = row['professional_id'] as String;
      final profile = profilesById[professionalId];
      if (!activeProfessionalIds.contains(professionalId) || profile == null) {
        continue;
      }

      final categoryId = (row['category_id'] as num?)?.toInt();
      final categoryName =
          categoryNames[categoryId] ?? row['category_name'] as String;
      listings.add(
        BrowseListing(
          serviceId: row['id'] as String,
          professionalId: professionalId,
          professionalName:
              (profile['name'] as String?)?.trim().isNotEmpty == true
                  ? (profile['name'] as String).trim()
                  : 'Professional',
          professionalPhone: profile['whatsapp'] as String?,
          professionalCity: profile['city'] as String?,
          professionalArea: profile['area'] as String?,
          professionalAvailable:
              _availabilityByProfessional[professionalId] ?? true,
          categoryId: categoryId,
          categoryName: categoryName,
          serviceName: row['service_name'] as String,
          serviceDescription: row['description'] as String?,
          price: (row['price'] as num?)?.toDouble(),
          currencyCode: (row['currency_code'] as String? ?? '').trim(),
          unit: row['unit'] as String?,
          categoryIcon: _categoryIcon(categoryName),
          categoryColor: _categoryColor(categoryName),
        ),
      );
    }
    if (!mounted) return;
    setState(() {
      _listings = listings;
      _listingLoadError =
          listingErrors.isEmpty ? null : listingErrors.join('\n');
      _isLoading = false;
    });
  }

  void _logBrowseQueryError(String table, Object error, StackTrace stackTrace) {
    if (error is PostgrestException) {
      debugPrint(
        '[CustomerBrowse][$table] PostgrestException: ${error.toString()}',
      );
      debugPrint(
        '[CustomerBrowse][$table] message=${error.message}, '
        'code=${error.code}, details=${error.details}, hint=${error.hint}',
      );
    } else {
      debugPrint('[CustomerBrowse][$table] exception: $error');
    }
    debugPrintStack(stackTrace: stackTrace);
  }

  static IconData _categoryIcon(String name) {
    final value = name.toLowerCase();
    if (value.contains('ac') || value.contains('air condition')) {
      return Icons.ac_unit;
    }
    if (value.contains('appliance')) return Icons.kitchen;
    if (value.contains('clean')) return Icons.cleaning_services;
    if (value.contains('plumb') ||
        value.contains('leak') ||
        value.contains('drain') ||
        value.contains('pipe')) {
      return Icons.plumbing;
    }
    if (value.contains('electric') ||
        value.contains('wiring') ||
        value.contains('light') ||
        value.contains('fan')) {
      return Icons.electrical_services;
    }
    if (value.contains('carpent') ||
        value.contains('furniture') ||
        value.contains('door') ||
        value.contains('shelf')) {
      return Icons.handyman;
    }
    if (value.contains('paint') || value.contains('wallpaper')) {
      return Icons.format_paint;
    }
    return Icons.build_circle;
  }

  static Color _categoryColor(String name) {
    final value = name.toLowerCase();
    if (value.contains('ac') || value.contains('air condition')) {
      return const Color(0xFF1769E8);
    }
    if (value.contains('appliance')) return const Color(0xFF1D4ED8);
    if (value.contains('clean')) return const Color(0xFF1769E8);
    if (value.contains('plumb') ||
        value.contains('leak') ||
        value.contains('drain') ||
        value.contains('pipe')) {
      return const Color(0xFF1D4ED8);
    }
    if (value.contains('electric') ||
        value.contains('wiring') ||
        value.contains('light') ||
        value.contains('fan')) {
      return const Color(0xFF2563EB);
    }
    if (value.contains('carpent') ||
        value.contains('furniture') ||
        value.contains('door') ||
        value.contains('shelf')) {
      return const Color(0xFF1E5ACB);
    }
    if (value.contains('paint') || value.contains('wallpaper')) {
      return const Color(0xFF3B82F6);
    }
    return dark;
  }

  bool _matchesCategory(BrowseListing listing, _BrowseCategory category) {
    return listing.categoryId == category.id ||
        _categories.any(
          (candidate) =>
              candidate.id == listing.categoryId &&
              candidate.parentId == category.id,
        ) ||
        listing.categoryName.toLowerCase() == category.name.toLowerCase();
  }

  List<BrowseListing> _listingsForCategory(_BrowseCategory category) {
    return _listings
        .where((listing) => _matchesCategory(listing, category))
        .toList();
  }

  List<BrowseListing> get _filteredListings {
    final query = _searchQuery.trim().toLowerCase();
    return _listings.where((listing) {
      if (_selectedCategory != null &&
          !_matchesCategory(listing, _selectedCategory!)) {
        return false;
      }
      if (query.isEmpty) return true;
      return listing.professionalName.toLowerCase().contains(query) ||
          listing.serviceName.toLowerCase().contains(query) ||
          listing.categoryName.toLowerCase().contains(query) ||
          listing.professionalCity?.toLowerCase().contains(query) == true ||
          listing.professionalArea?.toLowerCase().contains(query) == true;
    }).toList();
  }

  Future<void> _toggleSaved(BrowseListing listing) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || user.id != widget.userId) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in as this customer to save services.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final isSaved = _savedServiceIds.contains(listing.serviceId);
    try {
      if (isSaved) {
        await client
            .from('saved_services')
            .delete()
            .eq('profile_id', user.id)
            .eq('service_id', listing.serviceId);
      } else {
        await client.from('saved_services').insert({
          'profile_id': user.id,
          'service_id': listing.serviceId,
        });
      }
      if (!mounted) return;
      setState(() {
        if (isSaved) {
          _savedServiceIds.remove(listing.serviceId);
        } else {
          _savedServiceIds.add(listing.serviceId);
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not ${isSaved ? 'remove' : 'save'} service: $error',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  children: [
                    _buildSearchBar(),
                    _buildPromoBanner(),
                    _buildCategories(),
                    _buildTechnicianHeader(),
                  ],
                ),
              ),
            ),
          ),
          _buildTechnicianList(),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      pinned: true,
      backgroundColor: Colors.white,
      elevation: 0,
      automaticallyImplyLeading: false,
      title: const Row(
        children: [
          ServoBrandMark(size: 34, radius: 10),
          SizedBox(width: 10),
          Text(
            'ServO',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: ServoColors.navy,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ServoColors.borderStrong, width: 1.5),
            ),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: primary,
              child: Text(
                widget.userName.isNotEmpty
                    ? widget.userName[0].toUpperCase()
                    : 'U',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: ServoColors.border),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome, ${widget.userName} 👋',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: ServoColors.navy,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'What service do you need today?',
            style: TextStyle(fontSize: 13.5, color: ServoColors.textMuted),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search technicians or services...',
              prefixIcon: const Icon(Icons.search_rounded, color: primary),
              suffixIcon:
                  _searchQuery.isNotEmpty
                      ? IconButton(
                        icon: const Icon(Icons.clear_rounded, color: primary),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                      : null,
              filled: true,
              fillColor: ServoColors.surfaceTint,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: ServoColors.heroGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'VERIFIED PROFESSIONALS',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Best Technicians\nin Your City',
                  style: TextStyle(
                    fontSize: 23,
                    height: 1.15,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Trusted home service experts at your doorstep',
                  style: TextStyle(fontSize: 13, color: Colors.white70),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ElevatedButton(
                      onPressed:
                          _isLoading || _listingLoadError != null
                              ? null
                              : () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => TechnicianListPage(
                                          category: null,
                                          listings: _listings,
                                          customerName: widget.userName,
                                          customerId: widget.userId,
                                          customerPhone: widget.userPhone,
                                          savedServiceIds: _savedServiceIds,
                                          onToggleSaved: _toggleSaved,
                                        ),
                                  ),
                                );
                              },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text(
                        'BOOK NOW',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final posted = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => CustomerPostRequestPage(
                                  customerId: widget.userId,
                                ),
                          ),
                        );
                        if (!mounted || posted != true) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Request posted. Professionals can now apply.',
                            ),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      icon: const Icon(Icons.post_add_rounded, size: 18),
                      label: const Text('Post a service request'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.home_repair_service_rounded,
              size: 44,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategories() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ServoColors.border),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ServoSectionHeader(
            title: 'Categories',
            subtitle: 'Browse by specialty',
            trailing: TextButton(
              onPressed: () => setState(() => _selectedCategory = null),
              child: const Text('All'),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 108,
            child:
                _isLoading
                    ? const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    )
                    : _categoryLoadError != null
                    ? const Center(
                      child: Text(
                        'Could not load categories',
                        style: TextStyle(color: ServoColors.textMuted),
                      ),
                    )
                    : _categories.isEmpty
                    ? const Center(
                      child: Text(
                        'No categories available',
                        style: TextStyle(color: ServoColors.textMuted),
                      ),
                    )
                    : ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      itemBuilder: (ctx, i) {
                        final cat = _categories[i];
                        final selected = _selectedCategory?.id == cat.id;
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedCategory = selected ? null : cat;
                            });
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (_) => TechnicianListPage(
                                      category: cat.name,
                                      listings: _listingsForCategory(cat),
                                      customerName: widget.userName,
                                      customerId: widget.userId,
                                      customerPhone: widget.userPhone,
                                      savedServiceIds: _savedServiceIds,
                                      onToggleSaved: _toggleSaved,
                                    ),
                              ),
                            );
                          },
                          child: Container(
                            width: 82,
                            margin: const EdgeInsets.only(right: 10),
                            child: Column(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color:
                                        selected
                                            ? cat.color
                                            : cat.color.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: cat.color.withValues(
                                        alpha: selected ? 1 : 0.28,
                                      ),
                                      width: selected ? 2 : 1,
                                    ),
                                    boxShadow:
                                        selected
                                            ? [
                                              BoxShadow(
                                                color: cat.color.withValues(
                                                  alpha: 0.28,
                                                ),
                                                blurRadius: 10,
                                                offset: const Offset(0, 4),
                                              ),
                                            ]
                                            : [],
                                  ),
                                  child: Icon(
                                    cat.icon,
                                    color: selected ? Colors.white : cat.color,
                                    size: 27,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  cat.name,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight:
                                        selected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                    color:
                                        selected
                                            ? cat.color
                                            : ServoColors.textSecondary,
                                  ),
                                ),
                              ],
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

  Widget _buildTechnicianHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 8),
      child: ServoSectionHeader(
        title:
            _selectedCategory != null
                ? '${_selectedCategory!.name} Technicians'
                : 'Available Technicians',
        trailing: ServoStatusPill(
          label: '${_filteredListings.length} found',
          color: primary,
        ),
      ),
    );
  }

  Widget _buildTechnicianList() {
    if (_isLoading) {
      return const SliverToBoxAdapter(
        child: SizedBox(
          height: 180,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_listingLoadError != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(Icons.cloud_off_rounded, color: Colors.blueGrey),
              const SizedBox(height: 8),
              const Text(
                'Could not load live technicians right now.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.blueGrey),
              ),
              TextButton(
                onPressed: _loadBrowseData,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    final list = _filteredListings;
    if (list.isEmpty) {
      return const SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Column(
              children: [
                Icon(Icons.search_off, size: 60, color: Colors.grey),
                SizedBox(height: 12),
                Text(
                  'No live technicians available yet. A technician must publish an active service before customers can book.',
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (ctx, i) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: _TechnicianCard(
              listing: list[i],
              customerName: widget.userName,
              customerId: widget.userId,
              customerPhone: widget.userPhone,
              isSaved: _savedServiceIds.contains(list[i].serviceId),
              onToggleSaved: () => _toggleSaved(list[i]),
            ),
          ),
        ),
        childCount: list.length,
      ),
    );
  }
}

// ── Technician Card ──────────────────────────────────────────
class _AvailabilityBadge extends StatelessWidget {
  final bool isAvailable;
  const _AvailabilityBadge({required this.isAvailable});

  @override
  Widget build(BuildContext context) {
    final color = isAvailable ? const Color(0xFF16834A) : Colors.blueGrey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.circle, size: 8, color: color),
        const SizedBox(width: 5),
        Text(isAvailable ? 'Online · taking bookings' : 'Offline · not taking bookings',
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _TechnicianCard extends StatelessWidget {
  final BrowseListing listing;
  final String customerName;
  final String customerId;
  final String customerPhone;
  final bool isSaved;
  final VoidCallback onToggleSaved;

  const _TechnicianCard({
    required this.listing,
    required this.customerName,
    required this.customerId,
    required this.customerPhone,
    required this.isSaved,
    required this.onToggleSaved,
  });

  @override
  Widget build(BuildContext context) {
    return ServoCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(16),
      radius: 18,
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => TechnicianProfilePage(
                    listing: listing,
                    customerName: customerName,
                    customerId: customerId,
                    customerPhone: customerPhone,
                  ),
            ),
          ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  listing.categoryColor,
                  listing.categoryColor.withValues(alpha: 0.78),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.center,
            child: Text(
              listing.professionalName[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listing.professionalName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: ServoColors.navy,
                  ),
                ),
                const SizedBox(height: 5),
                _AvailabilityBadge(isAvailable: listing.professionalAvailable),
                const SizedBox(height: 5),
                if (listing.professionalCity?.trim().isNotEmpty == true ||
                    listing.professionalArea?.trim().isNotEmpty == true) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 13.5,
                        color: ServoColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          [listing.professionalArea, listing.professionalCity]
                              .where(
                                (value) => value?.trim().isNotEmpty == true,
                              )
                              .map((value) => value!.trim())
                              .join(', '),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: ServoColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ServoStatusPill(
                      label: listing.categoryName,
                      color: listing.categoryColor,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          listing.categoryIcon,
                          color: listing.categoryColor,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          listing.serviceName,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: ServoColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                onPressed: onToggleSaved,
                tooltip: isSaved ? 'Unsave service' : 'Save service',
                icon: Icon(
                  isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: ServoColors.primary,
                ),
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(height: 2),
              Text(
                listing.priceLabel,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: ServoColors.navy,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: ServoColors.backgroundSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: ServoColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Technician Profile Page ──────────────────────────────────
class TechnicianProfilePage extends StatelessWidget {
  final BrowseListing listing;
  final String customerName;
  final String customerId;
  final String customerPhone;

  const TechnicianProfilePage({
    super.key,
    required this.listing,
    required this.customerName,
    required this.customerId,
    required this.customerPhone,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      appBar: AppBar(
        title: Text(listing.professionalName),
        backgroundColor: Colors.white,
        foregroundColor: ServoColors.navy,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: ServoColors.border),
        ),
      ),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: ServoColors.heroGradient,
                  ),
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.45),
                            width: 2.5,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 44,
                          backgroundColor: Colors.white,
                          child: Text(
                            listing.professionalName[0].toUpperCase(),
                            style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w900,
                              color: ServoColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        listing.professionalName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          listing.professionalAvailable
                              ? '● Online · taking bookings'
                              : '● Offline · not taking bookings',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        listing.categoryName,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Expanded(
                              child: _statChip(
                                listing.categoryIcon,
                                Colors.white,
                                listing.serviceName,
                                'Service',
                              ),
                            ),
                            Expanded(
                              child: _statChip(
                                Icons.category_outlined,
                                Colors.white,
                                listing.categoryName,
                                'Category',
                              ),
                            ),
                            Expanded(
                              child: _statChip(
                                Icons.payments_outlined,
                                Colors.white,
                                listing.priceLabel,
                                'Rate',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _infoCard('Service', listing.serviceName, Icons.info_outline),
                _infoCard(
                  'Location',
                  [listing.professionalArea, listing.professionalCity]
                      .where((value) => value?.trim().isNotEmpty == true)
                      .map((value) => value!.trim())
                      .join(', '),
                  Icons.location_on_outlined,
                ),
                if (listing.serviceDescription?.trim().isNotEmpty == true)
                  _infoCard(
                    'About this service',
                    listing.serviceDescription!.trim(),
                    Icons.description_outlined,
                  ),
                _infoCard(
                  'Contact',
                  listing.professionalPhone?.trim().isNotEmpty == true
                      ? listing.professionalPhone!.trim()
                      : 'Not provided',
                  Icons.phone_outlined,
                ),
                _infoCard('Rate', listing.priceLabel, Icons.payments_outlined),
                const SizedBox(height: 18),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  child: ServoSectionHeader(title: 'Reviews'),
                ),
                const SizedBox(height: 6),
                ProfessionalReviewsSection(
                  professionalId: listing.professionalId,
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed:
                          listing.professionalAvailable
                              ? () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => BookingFormPage(
                                          listing: listing,
                                          customerName: customerName,
                                          customerId: customerId,
                                          customerPhone: customerPhone,
                                        ),
                                  ),
                                );
                              }
                              : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ServoColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.calendar_month_rounded),
                      label: Text(
                        listing.professionalAvailable
                            ? 'Book Now'
                            : 'Technician Offline',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statChip(IconData icon, Color color, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 5),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.white70),
        ),
      ],
    );
  }

  Widget _infoCard(String title, String value, IconData icon) {
    return ServoCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(16),
      radius: 16,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: ServoColors.backgroundSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: ServoColors.primary, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: ServoColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? 'Not provided' : value,
                  style: const TextStyle(
                    fontSize: 14.5,
                    color: ServoColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Technician List Page ─────────────────────────────────────
class TechnicianListPage extends StatelessWidget {
  final String? category;
  final List<BrowseListing> listings;
  final String customerName;
  final String customerId;
  final String customerPhone;
  final Set<String> savedServiceIds;
  final Future<void> Function(BrowseListing) onToggleSaved;

  const TechnicianListPage({
    super.key,
    required this.category,
    required this.listings,
    required this.customerName,
    required this.customerId,
    required this.customerPhone,
    required this.savedServiceIds,
    required this.onToggleSaved,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      appBar: AppBar(
        title: Text(category ?? 'All Technicians'),
        backgroundColor: Colors.white,
        foregroundColor: ServoColors.navy,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: ServoColors.border),
        ),
      ),
      body:
          listings.isEmpty
              ? const ServoStateView(
                icon: Icons.engineering_outlined,
                title: 'No technicians available',
                message: 'No professionals or services in this category yet.',
              )
              : ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 10),
                itemCount: listings.length,
                itemBuilder:
                    (ctx, i) => Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: _TechnicianCard(
                          listing: listings[i],
                          customerName: customerName,
                          customerId: customerId,
                          customerPhone: customerPhone,
                          isSaved: savedServiceIds.contains(
                            listings[i].serviceId,
                          ),
                          onToggleSaved: () => onToggleSaved(listings[i]),
                        ),
                      ),
                    ),
              ),
    );
  }
}

// ── Booking Form Page ────────────────────────────────────────
class BookingFormPage extends StatefulWidget {
  final BrowseListing listing;
  final String customerName;
  final String customerId;
  final String customerPhone;

  const BookingFormPage({
    super.key,
    required this.listing,
    required this.customerName,
    required this.customerId,
    required this.customerPhone,
  });

  @override
  State<BookingFormPage> createState() => _BookingFormPageState();
}

class _BookingFormPageState extends State<BookingFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _addressCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController(text: '1');
  String _selectedService = '';
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  bool _submitting = false;
  final _imagePicker = ImagePicker();
  final _recorder = AudioRecorder();
  final List<_ProblemAttachment> _attachments = [];
  final List<int> _recordedPcm = [];
  StreamSubscription<Uint8List>? _recordingSubscription;
  Timer? _recordingTimer;
  bool _recording = false;
  String? _attachmentError;
  String? _createdOrderId;
  CustomerOrder? _createdBooking;

  static const Color primary = Color(0xFF1769E8);

  late final List<String> _services;

  @override
  void initState() {
    super.initState();
    _services = [widget.listing.serviceName];
    _selectedService = widget.listing.serviceName;
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    _hoursCtrl.dispose();
    _recordingTimer?.cancel();
    _recordingSubscription?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _pickImages(ImageSource source) async {
    try {
      final images =
          source == ImageSource.gallery
              ? await _imagePicker.pickMultiImage(imageQuality: 82)
              : [
                if (await _imagePicker.pickImage(
                      source: ImageSource.camera,
                      imageQuality: 82,
                    )
                    case final image?)
                  image,
              ];
      for (final image in images) {
        final extension = image.name.split('.').last.toLowerCase();
        final contentType = switch (extension) {
          'png' => 'image/png',
          'webp' => 'image/webp',
          _ => 'image/jpeg',
        };
        final bytes = await image.readAsBytes();
        if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
          throw StateError('Each image must be smaller than 10 MB.');
        }
        _attachments.add(
          _ProblemAttachment(
            kind: 'image',
            contentType: contentType,
            extension: switch (contentType) {
              'image/png' => 'png',
              'image/webp' => 'webp',
              _ => 'jpg',
            },
            bytes: bytes,
            name: image.name,
          ),
        );
      }
      if (mounted) setState(() => _attachmentError = null);
    } catch (error) {
      if (mounted) {
        setState(() => _attachmentError = 'Could not add image: $error');
      }
    }
  }

  Future<void> _startVoiceRecording() async {
    try {
      if (!await _recorder.hasPermission()) {
        throw StateError('Microphone permission was not granted.');
      }
      _recordedPcm.clear();
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      _recordingSubscription = stream.listen(
        _recordedPcm.addAll,
        onError: (Object error) {
          if (mounted) {
            setState(() => _attachmentError = 'Recording failed: $error');
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _recording = true;
        _attachmentError = null;
      });
      _recordingTimer = Timer(const Duration(minutes: 2), _stopVoiceRecording);
    } catch (error) {
      if (mounted) {
        setState(() => _attachmentError = 'Could not start recording: $error');
      }
    }
  }

  Uint8List _wavFromPcm(List<int> pcm) {
    const sampleRate = 16000;
    const channels = 1;
    const bitsPerSample = 16;
    final bytes = Uint8List(44 + pcm.length);
    final data = ByteData.sublistView(bytes);
    void writeText(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes[offset + i] = value.codeUnitAt(i);
      }
    }

    writeText(0, 'RIFF');
    data.setUint32(4, bytes.length - 8, Endian.little);
    writeText(8, 'WAVE');
    writeText(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, channels, Endian.little);
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(
      28,
      sampleRate * channels * bitsPerSample ~/ 8,
      Endian.little,
    );
    data.setUint16(32, channels * bitsPerSample ~/ 8, Endian.little);
    data.setUint16(34, bitsPerSample, Endian.little);
    writeText(36, 'data');
    data.setUint32(40, pcm.length, Endian.little);
    bytes.setRange(44, bytes.length, pcm);
    return bytes;
  }

  Future<void> _stopVoiceRecording() async {
    if (!_recording) return;
    _recordingTimer?.cancel();
    try {
      await _recorder.stop();
      await _recordingSubscription?.cancel();
      _recordingSubscription = null;
      final wav = _wavFromPcm(_recordedPcm);
      if (wav.length > 20 * 1024 * 1024) {
        throw StateError('Voice recording exceeds the 20 MB upload limit.');
      }
      setState(() {
        _attachments.add(
          _ProblemAttachment(
            kind: 'voice',
            contentType: 'audio/wav',
            extension: 'wav',
            bytes: wav,
            name: 'Voice description',
          ),
        );
        _recording = false;
        _attachmentError = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _recording = false;
          _attachmentError = 'Could not finish recording: $error';
        });
      }
    }
  }

  Future<void> _uploadAttachments(String orderId) async {
    final client = Supabase.instance.client;
    final pending = List<_ProblemAttachment>.from(_attachments);
    for (final attachment in pending) {
      final objectPath = newOrderAttachmentObjectPath(
        orderId,
        attachment.extension,
      );
      try {
        await client.storage
            .from('servo-order-attachments')
            .uploadBinary(
              objectPath,
              attachment.bytes,
              fileOptions: FileOptions(
                contentType: attachment.contentType,
                upsert: false,
              ),
            );
        await client.rpc<String>(
          'register_order_attachment',
          params: {
            'p_order_id': orderId,
            'p_attachment_kind': attachment.kind,
            'p_object_path': objectPath,
            'p_content_type': attachment.contentType,
            'p_byte_size': attachment.bytes.length,
          },
        );
        _attachments.remove(attachment);
        if (mounted) setState(() {});
      } catch (error) {
        throw StateError('Could not upload ${attachment.name}: $error');
      }
    }
  }

  void _continueToConfirmation({bool skipFailedAttachments = false}) {
    final booking = _createdBooking;
    if (booking == null || !mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => BookingConfirmationPage(booking: booking),
      ),
    );
    if (skipFailedAttachments && _attachments.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Booking saved. Some problem attachments were skipped.',
          ),
        ),
      );
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
      builder:
          (ctx, child) => Theme(
            data: Theme.of(
              ctx,
            ).copyWith(colorScheme: const ColorScheme.light(primary: primary)),
            child: child!,
          ),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _submit() async {
    if (_recording) {
      _showMsg('Stop the voice recording before continuing.');
      return;
    }
    if (_createdOrderId != null) {
      await _retryAttachmentUpload();
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    final hours = int.tryParse(_hoursCtrl.text.trim());
    if (hours == null || hours < 1 || hours > 24) {
      _showMsg('Choose service hours from 1 to 24.');
      return;
    }
    if (_selectedDate == null) {
      _showMsg('Please select a date');
      return;
    }
    if (_selectedTime == null) {
      _showMsg('Please select a time');
      return;
    }

    setState(() => _submitting = true);
    try {
      final date = _selectedDate!;
      final serviceDate =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final serviceTime = _selectedTime!.format(context);
      final orderId = await Supabase.instance.client.rpc<String>(
        'create_direct_order_with_hours',
        params: {
          'p_service_id': widget.listing.serviceId,
          'p_hours': hours,
          'p_description':
              _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
          'p_service_date': serviceDate,
          'p_service_time': serviceTime,
          'p_location': {'address': _addressCtrl.text.trim()},
        },
      );

      if (!mounted) return;
      final booking = CustomerOrder(
        id: orderId,
        professionalId: widget.listing.professionalId,
        professionalName: widget.listing.professionalName,
        orderType: 'customer_request',
        categoryName: widget.listing.categoryName,
        serviceName: _selectedService,
        status: 'assigned',
        serviceDate: serviceDate,
        serviceTime: serviceTime,
        address: _addressCtrl.text.trim(),
        priceOffer: (widget.listing.price ?? 0) * hours,
        currencyCode: widget.listing.currencyCode,
        serviceHours: hours,
      );
      _createdOrderId = orderId;
      _createdBooking = booking;
      await _uploadAttachments(orderId);
      _continueToConfirmation();
    } on PostgrestException catch (error) {
      if (_createdOrderId != null && mounted) {
        setState(() => _attachmentError = error.message);
      }
      _showMsg('Could not create booking: ${error.message}');
    } catch (error) {
      if (_createdOrderId != null && mounted) {
        setState(() => _attachmentError = error.toString());
      }
      _showMsg('Could not create booking: $error');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _retryAttachmentUpload() async {
    final orderId = _createdOrderId;
    if (orderId == null || _submitting) return;
    setState(() {
      _submitting = true;
      _attachmentError = null;
    });
    try {
      await _uploadAttachments(orderId);
      if (mounted) _continueToConfirmation();
    } catch (error) {
      if (mounted) setState(() => _attachmentError = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.orange),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FF),
      appBar: AppBar(
        title: const Text('Book Service'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Technician summary
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: widget.listing.categoryColor,
                            radius: 26,
                            child: Text(
                              widget.listing.professionalName[0].toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.listing.professionalName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  widget.listing.categoryName,
                                  style: const TextStyle(
                                    color: primary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            widget.listing.priceLabel,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Color(0xFF142B55),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _card(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Service Type',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedService,
                            decoration: const InputDecoration(
                              labelText: 'Select Service',
                              prefixIcon: Icon(
                                Icons.home_repair_service,
                                color: primary,
                              ),
                            ),
                            items:
                                _services
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(s),
                                      ),
                                    )
                                    .toList(),
                            onChanged:
                                (v) => setState(() => _selectedService = v!),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _card(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Schedule',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _hoursCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Required service hours',
                              prefixIcon: const Icon(
                                Icons.schedule,
                                color: primary,
                              ),
                              helperText:
                                  widget.listing.price == null
                                      ? 'Technician will confirm price'
                                      : 'Estimated total: ${widget.listing.currencyCode} ${(widget.listing.price! * (int.tryParse(_hoursCtrl.text) ?? 1)).toStringAsFixed(0)}',
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (value) {
                              final hours = int.tryParse(value?.trim() ?? '');
                              return hours == null || hours < 1 || hours > 24
                                  ? 'Enter 1 to 24 hours'
                                  : null;
                            },
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _pickDate,
                                  icon: const Icon(
                                    Icons.calendar_today,
                                    color: primary,
                                  ),
                                  label: Text(
                                    _selectedDate == null
                                        ? 'Select Date'
                                        : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
                                    style: TextStyle(
                                      color:
                                          _selectedDate == null
                                              ? Colors.grey
                                              : Colors.black87,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color:
                                          _selectedDate == null
                                              ? Colors.grey.shade300
                                              : primary,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _pickTime,
                                  icon: const Icon(
                                    Icons.access_time,
                                    color: primary,
                                  ),
                                  label: Text(
                                    _selectedTime == null
                                        ? 'Select Time'
                                        : _selectedTime!.format(context),
                                    style: TextStyle(
                                      color:
                                          _selectedTime == null
                                              ? Colors.grey
                                              : Colors.black87,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color:
                                          _selectedTime == null
                                              ? Colors.grey.shade300
                                              : primary,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _card(
                      Column(
                        children: [
                          TextFormField(
                            controller: _addressCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Service Address',
                              hintText: 'Enter your complete address',
                              prefixIcon: Icon(
                                Icons.location_on_outlined,
                                color: primary,
                              ),
                            ),
                            validator:
                                (v) =>
                                    v == null || v.trim().isEmpty
                                        ? 'Please enter your address'
                                        : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _notesCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Additional Notes (optional)',
                              hintText: 'Describe your problem...',
                              prefixIcon: Icon(
                                Icons.notes_outlined,
                                color: primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Problem details and attachments',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF142B55),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed:
                                    _submitting
                                        ? null
                                        : () => _pickImages(ImageSource.camera),
                                icon: const Icon(Icons.camera_alt_outlined),
                                label: const Text('Camera'),
                              ),
                              OutlinedButton.icon(
                                onPressed:
                                    _submitting
                                        ? null
                                        : () =>
                                            _pickImages(ImageSource.gallery),
                                icon: const Icon(Icons.photo_library_outlined),
                                label: const Text('Gallery'),
                              ),
                              OutlinedButton.icon(
                                onPressed:
                                    _submitting
                                        ? null
                                        : _recording
                                        ? _stopVoiceRecording
                                        : _startVoiceRecording,
                                icon: Icon(
                                  _recording ? Icons.stop : Icons.mic_none,
                                  color: _recording ? Colors.red : primary,
                                ),
                                label: Text(
                                  _recording
                                      ? 'Stop recording'
                                      : 'Record voice (max 2 min)',
                                ),
                              ),
                            ],
                          ),
                          if (_recording)
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Text(
                                'Recording… allow microphone access when prompted.',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ),
                          if (_attachments.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ..._attachments.map(
                              (attachment) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  attachment.kind == 'image'
                                      ? Icons.image_outlined
                                      : Icons.audio_file_outlined,
                                  color: primary,
                                ),
                                title: Text(attachment.name),
                                subtitle: Text(
                                  '${(attachment.bytes.length / 1024).ceil()} KB',
                                ),
                                trailing: IconButton(
                                  tooltip: 'Remove attachment',
                                  onPressed:
                                      _submitting
                                          ? null
                                          : () => setState(
                                            () =>
                                                _attachments.remove(attachment),
                                          ),
                                  icon: const Icon(Icons.close),
                                ),
                              ),
                            ),
                          ],
                          if (_attachmentError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _attachmentError!,
                              style: const TextStyle(color: Colors.red),
                            ),
                            if (_createdOrderId != null)
                              Wrap(
                                children: [
                                  TextButton.icon(
                                    onPressed:
                                        _submitting
                                            ? null
                                            : _retryAttachmentUpload,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Retry upload'),
                                  ),
                                  TextButton(
                                    onPressed:
                                        _submitting
                                            ? null
                                            : () => _continueToConfirmation(
                                              skipFailedAttachments: true,
                                            ),
                                    child: const Text(
                                      'Continue without failed files',
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Price estimate
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCEAFF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: primary.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Estimated Cost',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.black87,
                            ),
                          ),
                          Text(
                            widget.listing.priceLabel,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF142B55),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _submitting || _recording ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon:
                            _submitting
                                ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                                : const Icon(Icons.check_circle_rounded),
                        label: Text(
                          _submitting
                              ? 'Saving booking and files...'
                              : _createdOrderId != null
                              ? 'Retry attachment upload'
                              : 'Confirm Booking',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your booking will be saved to Supabase.',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Widget child) {
    return ServoCard(
      padding: const EdgeInsets.all(18),
      radius: 18,
      child: child,
    );
  }
}

class _ProblemAttachment {
  final String kind;
  final String contentType;
  final String extension;
  final Uint8List bytes;
  final String name;

  const _ProblemAttachment({
    required this.kind,
    required this.contentType,
    required this.extension,
    required this.bytes,
    required this.name,
  });
}

// ── Booking Confirmation Page ────────────────────────────────
class BookingConfirmationPage extends StatelessWidget {
  final CustomerOrder booking;
  const BookingConfirmationPage({super.key, required this.booking});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ServoColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: ServoColors.successBg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ServoColors.success.withValues(alpha: 0.3),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: ServoColors.success,
                      size: 56,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Booking Confirmed! 🎉',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: ServoColors.navy,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your service request has been submitted.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: ServoColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ServoCard(
                    padding: const EdgeInsets.all(22),
                    radius: 22,
                    child: Column(
                      children: [
                        _detailRow(
                          'Booking ID',
                          '#${booking.id.substring(0, booking.id.length < 8 ? booking.id.length : 8).toUpperCase()}',
                        ),
                        _detailRow('Technician', booking.professionalName),
                        _detailRow('Service', booking.serviceName),
                        _detailRow('Category', booking.categoryName),
                        _detailRow(
                          'Date',
                          booking.serviceDate ?? 'Not scheduled',
                        ),
                        _detailRow(
                          'Time',
                          booking.serviceTime ?? 'Not scheduled',
                        ),
                        _detailRow('Address', booking.address),
                        const Divider(height: 22),
                        _detailRow(
                          'Estimated Cost',
                          booking.priceLabel,
                          bold: true,
                          color: ServoColors.navy,
                        ),
                        const SizedBox(height: 12),
                        ServoStatusPill(
                          label: 'Status: ${booking.statusLabel}',
                          color: booking.statusColor,
                          icon: Icons.pending_rounded,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Your service request has been saved to your account.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: ServoColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.popUntil(context, (route) => route.isFirst);
                      },
                      icon: const Icon(Icons.home_rounded),
                      label: const Text(
                        'Back to Home',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.receipt_long_rounded),
                      label: const Text('View My Bookings'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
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

  Widget _detailRow(
    String label,
    String value, {
    bool bold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                color: color ?? Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
