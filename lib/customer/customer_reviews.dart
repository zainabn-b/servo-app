import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/servo_theme.dart';

class CustomerReview {
  final String id;
  final String customerName;
  final int rating;
  final String reviewText;
  final String serviceLabel;
  final String orderId;
  final DateTime createdAt;

  const CustomerReview({
    required this.id,
    required this.customerName,
    required this.rating,
    required this.reviewText,
    this.serviceLabel = '',
    this.orderId = '',
    required this.createdAt,
  });
}

class CustomerReviewsRepository {
  CustomerReviewsRepository([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<CustomerReview>> fetchProfessionalReviews(
    String professionalId,
  ) async {
    final rows = await _client
        .from('reviews')
        .select('id,order_id,customer_id,rating,review_text,created_at')
        .eq('professional_id', professionalId)
        .order('created_at', ascending: false);
    if (rows.isEmpty) return const [];

    final customerIds =
        rows.map((row) => row['customer_id'].toString()).toSet().toList();
    final orderIds =
        rows.map((row) => row['order_id'].toString()).toSet().toList();
    final orders = await _client
        .from('orders')
        .select('id,category_name,service_name')
        .inFilter('id', orderIds);
    final serviceByOrderId = {
      for (final order in orders)
        order['id'].toString():
            '${order['category_name'] ?? 'Service'} · ${order['service_name'] ?? 'Booking'}',
    };
    final profiles = await _client
        .from('public_profiles')
        .select('id,name')
        .inFilter('id', customerIds);
    final namesById = {
      for (final profile in profiles)
        profile['id'].toString(): profile['name']?.toString().trim(),
    };

    return rows.map((row) {
      final customerId = row['customer_id'].toString();
      final name = namesById[customerId];
      return CustomerReview(
        id: row['id'].toString(),
        customerName: name?.isNotEmpty == true ? name! : 'Customer',
        rating: (row['rating'] as num).toInt(),
        reviewText: row['review_text'].toString(),
        serviceLabel: serviceByOrderId[row['order_id'].toString()] ?? 'Service',
        orderId: row['order_id'].toString(),
        createdAt: DateTime.parse(row['created_at'].toString()),
      );
    }).toList();
  }

  Future<CustomerReview?> fetchOrderReview(String orderId) async {
    final row =
        await _client
            .from('reviews')
            .select('id,customer_id,rating,review_text,created_at')
            .eq('order_id', orderId)
            .maybeSingle();
    if (row == null) return null;

    final profile =
        await _client
            .from('public_profiles')
            .select('name')
            .eq('id', row['customer_id'].toString())
            .maybeSingle();
    final name = profile?['name']?.toString().trim();
    final order =
        await _client
            .from('orders')
            .select('category_name,service_name')
            .eq('id', orderId)
            .maybeSingle();
    return CustomerReview(
      id: row['id'].toString(),
      customerName: name?.isNotEmpty == true ? name! : 'Customer',
      rating: (row['rating'] as num).toInt(),
      reviewText: row['review_text'].toString(),
      serviceLabel:
          order == null
              ? 'Service'
              : '${order['category_name']} · ${order['service_name']}',
      orderId: orderId,
      createdAt: DateTime.parse(row['created_at'].toString()),
    );
  }

  Future<void> submitReview({
    required String orderId,
    required int rating,
    required String reviewText,
  }) async {
    await _client.rpc(
      'submit_review',
      params: {
        'p_order_id': orderId,
        'p_rating': rating,
        'p_review_text': reviewText.trim(),
      },
    );
  }
}

class ProfessionalReviewsSection extends StatefulWidget {
  final String professionalId;

  const ProfessionalReviewsSection({super.key, required this.professionalId});

  @override
  State<ProfessionalReviewsSection> createState() =>
      _ProfessionalReviewsSectionState();
}

class _ProfessionalReviewsSectionState
    extends State<ProfessionalReviewsSection> {
  final _repository = CustomerReviewsRepository();
  late Future<List<CustomerReview>> _reviewsFuture;

  @override
  void initState() {
    super.initState();
    _reviewsFuture = _repository.fetchProfessionalReviews(
      widget.professionalId,
    );
  }

  void _reload() {
    setState(() {
      _reviewsFuture = _repository.fetchProfessionalReviews(
        widget.professionalId,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CustomerReview>>(
      future: _reviewsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _reviewCard(
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return _reviewCard(
            _ReviewMessage(
              icon: Icons.cloud_off_rounded,
              message: 'Could not load reviews',
              action: TextButton(
                onPressed: _reload,
                child: const Text('Retry'),
              ),
            ),
          );
        }

        final reviews = snapshot.data ?? const [];
        if (reviews.isEmpty) {
          return _reviewCard(
            const _ReviewMessage(
              icon: Icons.star_outline,
              message: 'No reviews yet',
            ),
          );
        }

        final average =
            reviews.map((review) => review.rating).reduce((a, b) => a + b) /
            reviews.length;
        return _reviewCard(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.star, color: Colors.amber, size: 22),
                  const SizedBox(width: 6),
                  Text(
                    '${average.toStringAsFixed(1)} (${reviews.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF142B55),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...reviews.map((review) => _ReviewTile(review: review)),
            ],
          ),
        );
      },
    );
  }
}

class OrderReviewSection extends StatefulWidget {
  final String orderId;

  const OrderReviewSection({super.key, required this.orderId});

  @override
  State<OrderReviewSection> createState() => _OrderReviewSectionState();
}

class _OrderReviewSectionState extends State<OrderReviewSection> {
  final _repository = CustomerReviewsRepository();
  final _textController = TextEditingController();
  CustomerReview? _existingReview;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  int _rating = 5;

  @override
  void initState() {
    super.initState();
    _loadReview();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadReview() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final review = await _repository.fetchOrderReview(widget.orderId);
      if (!mounted) return;
      setState(() {
        _existingReview = review;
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

  Future<void> _submit() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Please write a review before submitting.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _repository.submitReview(
        orderId: widget.orderId,
        rating: _rating,
        reviewText: text,
      );
      await _loadReview();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Review submitted. Thank you!')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not submit review: $error';
        _submitting = false;
      });
    }
    if (!mounted) return;
    setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return _reviewCard(
        const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }
    if (_error != null &&
        _existingReview == null &&
        _textController.text.isEmpty) {
      return _reviewCard(
        _ReviewMessage(
          icon: Icons.cloud_off_rounded,
          message: _error!,
          action: TextButton(
            onPressed: _loadReview,
            child: const Text('Retry'),
          ),
        ),
      );
    }
    if (_existingReview != null) {
      return _reviewCard(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your Review',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF142B55),
              ),
            ),
            const SizedBox(height: 8),
            _ReviewTile(review: _existingReview!),
          ],
        ),
      );
    }

    return _reviewCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rate this professional',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF142B55),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(
              5,
              (index) => IconButton(
                tooltip: '${index + 1} star${index == 0 ? '' : 's'}',
                onPressed:
                    _submitting
                        ? null
                        : () => setState(() => _rating = index + 1),
                icon: Icon(
                  index < _rating ? Icons.star : Icons.star_border,
                  color: Colors.amber,
                  size: 30,
                ),
              ),
            ),
          ),
          TextField(
            controller: _textController,
            enabled: !_submitting,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: 'Write your review',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1769E8),
                foregroundColor: Colors.white,
              ),
              child:
                  _submitting
                      ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                      : const Text('Submit Review'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final CustomerReview review;

  const _ReviewTile({required this.review});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ServoColors.surfaceTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ServoColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: ServoColors.backgroundSoft,
                child: Text(
                  review.customerName.isNotEmpty
                      ? review.customerName[0].toUpperCase()
                      : 'C',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: ServoColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  review.customerName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ServoColors.navy,
                  ),
                ),
              ),
              Row(
                children: List.generate(
                  5,
                  (index) => Icon(
                    index < review.rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: Colors.amber,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (review.serviceLabel.isNotEmpty)
            Text(
              review.serviceLabel,
              style: const TextStyle(
                fontSize: 12,
                color: ServoColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          if (review.orderId.isNotEmpty)
            Text(
              'Booking ${review.orderId}',
              style: const TextStyle(fontSize: 11, color: ServoColors.textMuted),
            ),
          const SizedBox(height: 4),
          Text(
            review.reviewText,
            style: const TextStyle(
              fontSize: 13.5,
              color: ServoColors.textPrimary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _reviewDate(review.createdAt),
            style: const TextStyle(fontSize: 11, color: ServoColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ReviewMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final Widget? action;

  const _ReviewMessage({
    required this.icon,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: ServoColors.textMuted, size: 34),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: ServoColors.textSecondary),
        ),
        if (action != null) action!,
      ],
    );
  }
}

Widget _reviewCard(Widget child) {
  return ServoCard(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    padding: const EdgeInsets.all(16),
    radius: 18,
    child: child,
  );
}

String _reviewDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
