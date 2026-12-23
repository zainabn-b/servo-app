import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../account_id.dart';
import '../demo_login_screen.dart';
import '../ui/servo_theme.dart';

class CustomerProfilePage extends StatefulWidget {
  final String userId;

  const CustomerProfilePage({super.key, required this.userId});

  @override
  State<CustomerProfilePage> createState() => _CustomerProfilePageState();
}

class _CustomerProfilePageState extends State<CustomerProfilePage> {
  static const Color primary = Color(0xFF1769E8);
  static const Color dark = Color(0xFF142B55);
  String _name = '';
  String _email = '';
  String _phone = '';
  String _city = '';
  String _area = '';
  int? _customerNumber;
  String _dateOfBirth = '';
  String? _role;
  bool _profileLoading = true;
  String? _profileError;
  List<_ProfileAddress> _addresses = [];
  bool _addressesLoading = true;
  String? _addressesError;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadAddresses();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _profileLoading = true;
      _profileError = null;
    });

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null || user.id != widget.userId) {
        throw StateError('Sign in as this customer to view your profile.');
      }

      final profile =
          await client
              .from('profiles')
              .select('role, name, whatsapp, city, area')
              .eq('id', user.id)
              .maybeSingle();
      if (profile == null) {
        throw StateError('Your customer profile could not be found.');
      }
      if (profile['role'] != 'customer') {
        throw StateError('This account is not a customer account.');
      }
      final customer =
          await client
              .from('customers')
              .select('customer_number, date_of_birth')
              .eq('profile_id', user.id)
              .maybeSingle();
      if (customer == null) {
        throw StateError('Your customer ID could not be found.');
      }

      if (!mounted) return;
      setState(() {
        _role = profile['role']?.toString();
        _name = profile['name']?.toString().trim() ?? '';
        _email = user.email?.trim() ?? '';
        _phone = profile['whatsapp']?.toString().trim() ?? '';
        _city = profile['city']?.toString().trim() ?? '';
        _area = profile['area']?.toString().trim() ?? '';
        _customerNumber = (customer['customer_number'] as num?)?.toInt();
        _dateOfBirth = customer['date_of_birth']?.toString() ?? '';
        _profileLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _profileError = error.toString();
        _profileLoading = false;
      });
    }
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _addressesLoading = true;
      _addressesError = null;
    });

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null || user.id != widget.userId) {
        throw StateError('Sign in as this customer to view saved addresses.');
      }
      final rows = await client
          .from('profile_addresses')
          .select(
            'id, label, address_line, city, region, postal_code, country, '
            'is_default, created_at',
          )
          .eq('profile_id', user.id)
          .order('is_default', ascending: false)
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _addresses = rows.map(_ProfileAddress.fromRow).toList(growable: true);
        _addressesLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _addressesError = error.toString();
        _addressesLoading = false;
      });
    }
  }

  String _requireCustomerId() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || user.id != widget.userId || _role != 'customer') {
      throw StateError('Sign in as this customer to update account details.');
    }
    return user.id;
  }

  Future<void> _saveProfile(
    String name,
    String phone,
    String city,
    String area,
  ) async {
    final customerId = _requireCustomerId();
    final profile =
        await Supabase.instance.client
            .from('profiles')
            .update({
              'name': name.trim(),
              'whatsapp': phone.trim().isEmpty ? null : phone.trim(),
              'city': city.trim().isEmpty ? null : city.trim(),
              'area': area.trim().isEmpty ? null : area.trim(),
            })
            .eq('id', customerId)
            .select('name, whatsapp, city, area')
            .maybeSingle();
    if (profile == null) {
      throw StateError('Your profile was not updated.');
    }

    if (!mounted) return;
    setState(() {
      _name = profile['name']?.toString().trim() ?? '';
      _phone = profile['whatsapp']?.toString().trim() ?? '';
      _city = profile['city']?.toString().trim() ?? '';
      _area = profile['area']?.toString().trim() ?? '';
    });
  }

  Future<void> _saveAddress(
    _ProfileAddressDraft draft,
    _ProfileAddress? existing,
  ) async {
    final customerId = _requireCustomerId();
    final client = Supabase.instance.client;
    final values = draft.toRow();
    final Map<String, dynamic>? row;

    if (existing == null) {
      if (values['label'] == '') {
        values['label'] = 'Home';
      }
      row =
          await client
              .from('profile_addresses')
              .insert({
                'profile_id': customerId,
                ...values,
                'is_default': !_addresses.any((address) => address.isDefault),
              })
              .select(
                'id, label, address_line, city, region, postal_code, country, '
                'is_default, created_at',
              )
              .maybeSingle();
    } else {
      row =
          await client
              .from('profile_addresses')
              .update(values)
              .eq('id', existing.id)
              .eq('profile_id', customerId)
              .select(
                'id, label, address_line, city, region, postal_code, country, '
                'is_default, created_at',
              )
              .maybeSingle();
    }

    if (row == null) {
      throw StateError('The address was not saved.');
    }
    final address = _ProfileAddress.fromRow(row);
    if (!mounted) return;
    final existingIndex =
        existing == null
            ? -1
            : _addresses.indexWhere((item) => item.id == existing.id);
    if (existing != null && existingIndex == -1) {
      throw StateError('The saved address is no longer in this list.');
    }
    setState(() {
      if (existing == null) {
        _addresses.add(address);
      } else {
        _addresses[existingIndex] = address;
      }
      _addresses.sort((a, b) {
        if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
        return b.createdAt.compareTo(a.createdAt);
      });
    });
  }

  Future<void> _editProfile() async {
    await showDialog<void>(
      context: context,
      builder:
          (_) => _CustomerProfileEditor(
            name: _name,
            phone: _phone,
            city: _city,
            area: _area,
            onSave: _saveProfile,
          ),
    );
  }

  Future<void> _editAddress([_ProfileAddress? address]) async {
    await showDialog<void>(
      context: context,
      builder:
          (_) => _ProfileAddressEditor(
            address: address,
            onSave: (draft) => _saveAddress(draft, address),
          ),
    );
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logout failed: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName =
        _name.isNotEmpty
            ? _name
            : _profileLoading
            ? 'Loading profile...'
            : _profileError != null
            ? 'Profile unavailable'
            : 'Name not provided';
    return Scaffold(
      backgroundColor: ServoColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 224,
            backgroundColor: primary,
            automaticallyImplyLeading: false,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: ServoColors.heroGradient,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 52),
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
                        radius: 42,
                        backgroundColor: Colors.white,
                        child:
                            _name.isEmpty
                                ? const Icon(
                                  Icons.person_outline,
                                  size: 42,
                                  color: primary,
                                )
                                : Text(
                                  _name[0].toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w900,
                                    color: primary,
                                  ),
                                ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Customer Account',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            title: const Text(
              'Profile',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _profileCard(),
                      const SizedBox(height: 14),
                      _addressesCard(),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (_) =>
                                        const DemoLoginScreen(role: 'technician'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.swap_horiz_rounded, color: primary),
                          label: const Text('Switch to Technician View'),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: ServoColors.borderStrong),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: _loggingOut ? null : _logout,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ServoColors.danger,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon:
                              _loggingOut
                                  ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                  : const Icon(Icons.logout_rounded),
                          label: Text(
                            _loggingOut ? 'Signing out...' : 'Logout',
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'ServO v1.0.0 — Smart Local Service Booking',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: ServoColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileCard() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Account Information',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: dark,
                ),
              ),
              if (!_profileLoading && _profileError == null)
                TextButton.icon(
                  onPressed: _editProfile,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
            ],
          ),
          if (_profileLoading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_profileError != null) ...[
            Text(
              'Could not load your profile: $_profileError',
              style: const TextStyle(color: Colors.red),
            ),
            TextButton.icon(
              onPressed: _loadProfile,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ] else ...[
            _infoRow(
              Icons.person_outline,
              'Name',
              _name.isEmpty ? 'Not provided' : _name,
            ),
            _infoRow(
              Icons.badge_outlined,
              'Customer ID',
              formatAccountId(_customerNumber),
            ),
            _infoRow(
              Icons.email_outlined,
              'Email',
              _email.isEmpty ? 'Not available' : _email,
            ),
            _infoRow(
              Icons.phone_outlined,
              'Phone',
              _phone.isEmpty ? 'Not provided' : _phone,
            ),
            _infoRow(
              Icons.location_city_outlined,
              'City',
              _city.isEmpty ? 'Not provided' : _city,
            ),
            _infoRow(
              Icons.location_on_outlined,
              'Area',
              _area.isEmpty ? 'Not provided' : _area,
            ),
            _infoRow(
              Icons.cake_outlined,
              'Date of Birth',
              _dateOfBirth.isEmpty ? 'Not provided' : _dateOfBirth,
            ),
          ],
        ],
      ),
    );
  }

  Widget _addressesCard() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Saved Addresses',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: dark,
                ),
              ),
              TextButton.icon(
                onPressed:
                    _role == 'customer' &&
                            !_addressesLoading &&
                            _addressesError == null
                        ? () => _editAddress()
                        : null,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          if (_addressesLoading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_addressesError != null) ...[
            Text(
              'Could not load saved addresses: $_addressesError',
              style: const TextStyle(color: Colors.red),
            ),
            TextButton.icon(
              onPressed: _loadAddresses,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ] else if (_addresses.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No saved addresses.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            ..._addresses.map(
              (address) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  address.label.trim().isEmpty
                                      ? 'Address'
                                      : address.label,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              if (address.isDefault) ...[
                                const SizedBox(width: 8),
                                const Text(
                                  'Default',
                                  style: TextStyle(
                                    color: primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            address.formattedAddress,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed:
                          _role == 'customer'
                              ? () => _editAddress(address)
                              : null,
                      tooltip: 'Edit address',
                      icon: const Icon(Icons.edit_outlined, color: primary),
                    ),
                  ],
                ),
              ),
            ),
        ],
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

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: ServoColors.backgroundSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: ServoColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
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

class _ProfileAddress {
  final String id;
  final String label;
  final String addressLine;
  final String city;
  final String region;
  final String postalCode;
  final String country;
  final bool isDefault;
  final DateTime createdAt;

  const _ProfileAddress({
    required this.id,
    required this.label,
    required this.addressLine,
    required this.city,
    required this.region,
    required this.postalCode,
    required this.country,
    required this.isDefault,
    required this.createdAt,
  });

  factory _ProfileAddress.fromRow(Map<String, dynamic> row) => _ProfileAddress(
    id: row['id'].toString(),
    label: row['label']?.toString() ?? '',
    addressLine: row['address_line']?.toString() ?? '',
    city: row['city']?.toString() ?? '',
    region: row['region']?.toString() ?? '',
    postalCode: row['postal_code']?.toString() ?? '',
    country: row['country']?.toString() ?? '',
    isDefault: row['is_default'] == true,
    createdAt:
        DateTime.tryParse(row['created_at']?.toString() ?? '') ??
        DateTime(1970),
  );

  String get formattedAddress => [
    addressLine,
    city,
    region,
    postalCode,
    country,
  ].where((part) => part.trim().isNotEmpty).join(', ');
}

class _ProfileAddressDraft {
  final String label;
  final String addressLine;
  final String city;
  final String region;
  final String postalCode;
  final String country;

  const _ProfileAddressDraft({
    required this.label,
    required this.addressLine,
    required this.city,
    required this.region,
    required this.postalCode,
    required this.country,
  });

  Map<String, dynamic> toRow() => {
    'label': label.trim(),
    'address_line': addressLine.trim(),
    'city': city.trim(),
    'region': region.trim().isEmpty ? null : region.trim(),
    'postal_code': postalCode.trim().isEmpty ? null : postalCode.trim(),
    'country': country.trim(),
  };
}

class _CustomerProfileEditor extends StatefulWidget {
  final String name;
  final String phone;
  final String city;
  final String area;
  final Future<void> Function(
    String name,
    String phone,
    String city,
    String area,
  )
  onSave;

  const _CustomerProfileEditor({
    required this.name,
    required this.phone,
    required this.city,
    required this.area,
    required this.onSave,
  });

  @override
  State<_CustomerProfileEditor> createState() => _CustomerProfileEditorState();
}

class _CustomerProfileEditorState extends State<_CustomerProfileEditor> {
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(text: widget.phone);
  late final _city = TextEditingController(text: widget.city);
  late final _area = TextEditingController(text: widget.area);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(_name.text, _phone.text, _city.text, _area.text);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save profile: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit profile'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Full name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _city,
            decoration: const InputDecoration(labelText: 'City'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _area,
            decoration: const InputDecoration(labelText: 'Area'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving...' : 'Save'),
      ),
    ],
  );
}

class _ProfileAddressEditor extends StatefulWidget {
  final _ProfileAddress? address;
  final Future<void> Function(_ProfileAddressDraft draft) onSave;

  const _ProfileAddressEditor({required this.address, required this.onSave});

  @override
  State<_ProfileAddressEditor> createState() => _ProfileAddressEditorState();
}

class _ProfileAddressEditorState extends State<_ProfileAddressEditor> {
  late final _label = TextEditingController(
    text: widget.address?.label ?? 'Home',
  );
  late final _line = TextEditingController(
    text: widget.address?.addressLine ?? '',
  );
  late final _city = TextEditingController(text: widget.address?.city ?? '');
  late final _region = TextEditingController(
    text: widget.address?.region ?? '',
  );
  late final _postal = TextEditingController(
    text: widget.address?.postalCode ?? '',
  );
  late final _country = TextEditingController(
    text: widget.address?.country ?? 'Pakistan',
  );
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _label,
      _line,
      _city,
      _region,
      _postal,
      _country,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_line.text.trim().isEmpty ||
        _city.text.trim().isEmpty ||
        _country.text.trim().isEmpty) {
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(
        _ProfileAddressDraft(
          label: _label.text,
          addressLine: _line.text,
          city: _city.text,
          region: _region.text,
          postalCode: _postal.text,
          country: _country.text,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save address: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.address == null ? 'Add address' : 'Edit address'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _label,
            decoration: const InputDecoration(labelText: 'Label'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _line,
            decoration: const InputDecoration(labelText: 'Street address'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _city,
            decoration: const InputDecoration(labelText: 'City'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _region,
            decoration: const InputDecoration(labelText: 'Area / region'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _postal,
            decoration: const InputDecoration(labelText: 'Postal code'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _country,
            decoration: const InputDecoration(labelText: 'Country'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving...' : 'Save'),
      ),
    ],
  );
}
