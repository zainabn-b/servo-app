import 'package:flutter/material.dart';

import '../ui/servo_theme.dart';
import 'technician_repository.dart';

class TechnicianWarrantyClaimsPage extends StatefulWidget {
  final String professionalId;

  const TechnicianWarrantyClaimsPage({
    super.key,
    required this.professionalId,
  });

  @override
  State<TechnicianWarrantyClaimsPage> createState() =>
      _TechnicianWarrantyClaimsPageState();
}

class _TechnicianWarrantyClaimsPageState
    extends State<TechnicianWarrantyClaimsPage> {
  final _repository = TechnicianRepository();
  late Future<List<TechnicianWarrantyClaim>> _claimsFuture;

  @override
  void initState() {
    super.initState();
    _claimsFuture = _load();
  }

  Future<List<TechnicianWarrantyClaim>> _load() =>
      _repository.fetchWarrantyClaims(widget.professionalId);

  Future<void> _refresh() async {
    setState(() => _claimsFuture = _load());
    await _claimsFuture;
  }

  Future<void> _scheduleVisit(TechnicianWarrantyClaim claim) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final existingDate = claim.professionalVisitDate;
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: existingDate != null && !existingDate.isBefore(today)
          ? existingDate
          : today,
      firstDate: today,
      lastDate: DateTime(now.year + 2),
      helpText: 'Choose your planned visit date',
    );
    if (selectedDate == null || !mounted) return;

    final controller = TextEditingController(
      text: claim.professionalResponse ??
          'I will visit to check and repair the same issue.',
    );
    final response = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tell the customer your visit date'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Planned visit: ${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                onChanged: (_) => setDialogState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Message to customer',
                  hintText: 'I will come on this date to fix the same issue.',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: controller.text.trim().length >= 5
                  ? () => Navigator.pop(dialogContext, controller.text.trim())
                  : null,
              child: const Text('Send to customer'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (response == null || !mounted) return;

    try {
      await _repository.scheduleWarrantyVisit(
        claimId: claim.id,
        visitDate: selectedDate,
        response: response,
      );
      if (!mounted) return;
      setState(() => _claimsFuture = _load());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Visit date sent to the customer.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send visit date: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ServoColors.background,
    appBar: AppBar(
      title: const Text('Warranty Claims'),
      backgroundColor: Colors.white,
      foregroundColor: ServoColors.navy,
      actions: [
        IconButton(
          tooltip: 'Refresh claims',
          onPressed: () => setState(() => _claimsFuture = _load()),
          icon: const Icon(Icons.refresh_rounded, color: ServoColors.primary),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: ServoColors.border),
      ),
    ),
    body: FutureBuilder<List<TechnicianWarrantyClaim>>(
      future: _claimsFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ServoStateView(
            icon: Icons.cloud_off_outlined,
            iconColor: ServoColors.danger,
            title: 'Could not load warranty claims.',
            message: snapshot.error.toString(),
            action: ElevatedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final claims = snapshot.data!;
        if (claims.isEmpty) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 90),
                ServoStateView(
                  icon: Icons.verified_user_outlined,
                  title: 'No warranty claims yet.',
                  message:
                      'If a customer reports the same fault during an active warranty, the claim will appear here.',
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: claims.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _WarrantyClaimCard(
              claim: claims[index],
              onScheduleVisit: () => _scheduleVisit(claims[index]),
            ),
          ),
        );
      },
    ),
  );
}

class _WarrantyClaimCard extends StatelessWidget {
  final TechnicianWarrantyClaim claim;
  final VoidCallback onScheduleVisit;

  const _WarrantyClaimCard({
    required this.claim,
    required this.onScheduleVisit,
  });

  @override
  Widget build(BuildContext context) {
    final isPending = claim.status == 'pending';
    final color = isPending ? const Color(0xFF9A5B00) : const Color(0xFF1769E8);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFDCEAFF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    claim.customerName,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF142B55),
                    ),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(isPending ? 'Pending Admin review' : claim.status),
                    labelStyle: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                    backgroundColor: isPending
                        ? const Color(0xFFFFF1D6)
                        : const Color(0xFFEAF3FF),
                    side: BorderSide.none,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ClaimDetail(label: 'Customer phone', value: claim.customerPhone.isEmpty ? 'Not provided' : claim.customerPhone),
              _ClaimDetail(label: 'Booking', value: claim.orderId),
              _ClaimDetail(label: 'Warranty', value: '${claim.warrantyNumber} · ${claim.durationDays} days'),
              _ClaimDetail(label: 'Service', value: claim.serviceDetails),
              _ClaimDetail(label: 'Claim received', value: _date(claim.createdAt)),
              _ClaimDetail(label: 'Warranty expires', value: _date(claim.expiresAt)),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F9FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Same issue reported by customer',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(claim.issueDetails),
                  ],
                ),
              ),
              if (isPending) ...[
                const SizedBox(height: 12),
                const Text(
                  'You can reply with a visit date. An Admin separately reviews the claim and sends the decision to both accounts.',
                  style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                ),
              ],
              if (claim.status == 'pending' || claim.status == 'approved') ...[
                const SizedBox(height: 12),
                if (claim.professionalVisitDate != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF7F0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Visit planned for ${_date(claim.professionalVisitDate!)}. ${claim.professionalResponse ?? ''}',
                      style: const TextStyle(color: Color(0xFF17643B)),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: onScheduleVisit,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(
                      claim.professionalVisitDate == null
                          ? 'Tell customer when you will visit'
                          : 'Update visit date/message',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _date(DateTime value) {
    final local = value.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }
}

class _ClaimDetail extends StatelessWidget {
  final String label;
  final String value;

  const _ClaimDetail({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Wrap(
      spacing: 6,
      children: [
        Text('$label:', style: const TextStyle(color: Colors.blueGrey)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}
