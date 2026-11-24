// STAY MODE — minimal, honest placeholder.
//
// Per design/BUSINESS_ROLE_ARCHITECTURE.md §7 ("booking and guest data must
// not be reachable from a device sitting in a kitchen"), this is
// deliberately READ-ONLY and deliberately thin: a list of this business's
// pending stay bookings, nothing else. No calendar, no guest messaging, no
// accept/decline actions — those are full goouts_host-sized features (see
// host_12_availability_calendar_screen.dart,
// host_13_booking_requests_screen.dart,
// host_22_guest_messaging_screen.dart) and are out of scope for this pass.
//
// Reuses the SAME server-side entry point goouts_host's own booking
// requests screen uses — the `listHostBookingRequests` Cloud Function
// (europe-west1) — rather than a raw Firestore query, because
// stay_host_service.dart documents that `stay_bookings` is
// `allow create/update/delete: if false` for every client and is read via
// Cloud Function, not a client listener. The function resolves "this
// host's" bookings server-side from the signed-in uid, which lines up with
// GoOuts Partner's login being the same phone-auth uid as the business's
// ownerUid.
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';
import 'partner_account_screen.dart';

class _StayBookingRow {
  final String bookingId;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final int nights;
  final int adults;
  final int children;
  final int hostPayoutPence;

  const _StayBookingRow({
    required this.bookingId,
    required this.checkIn,
    required this.checkOut,
    required this.nights,
    required this.adults,
    required this.children,
    required this.hostPayoutPence,
  });

  static Map<String, dynamic> _sub(dynamic v) =>
      (v as Map?)?.cast<String, dynamic>() ?? const {};

  factory _StayBookingRow.fromWire(Map<String, dynamic> m) {
    final g = _sub(m['guests']);
    final p = _sub(m['pricing']);
    return _StayBookingRow(
      bookingId: (m['bookingId'] ?? '') as String,
      checkIn: DateTime.tryParse((m['checkIn'] ?? '') as String),
      checkOut: DateTime.tryParse((m['checkOut'] ?? '') as String),
      nights: (m['nights'] as num?)?.toInt() ?? 0,
      adults: (g['adults'] as num?)?.toInt() ?? 1,
      children: (g['children'] as num?)?.toInt() ?? 0,
      hostPayoutPence: (p['hostPayout'] as num?)?.toInt() ?? 0,
    );
  }

  String get payoutDisplay =>
      '£${(hostPayoutPence / 100).toStringAsFixed(2)}';
}

class StayModeScreen extends StatefulWidget {
  const StayModeScreen({super.key});

  @override
  State<StayModeScreen> createState() => _StayModeScreenState();
}

class _StayModeScreenState extends State<StayModeScreen> {
  bool _loading = true;
  String? _error;
  List<_StayBookingRow> _bookings = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fn = FirebaseFunctions.instanceFor(region: 'europe-west1');
      final res = await fn
          .httpsCallable('listHostBookingRequests')
          .call<Map<String, dynamic>>({});
      final list = ((res.data['requests'] as List?) ?? const [])
          .map((e) =>
              _StayBookingRow.fromWire((e as Map).cast<String, dynamic>()))
          .toList();
      if (!mounted) return;
      setState(() {
        _bookings = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Could not load bookings. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      appBar: AppBar(
        backgroundColor: GoOutsDarkColors.railDark,
        title: const Text('Bookings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Account',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PartnerAccountScreen()),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: GoOutsDarkColors.brand,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: GoOutsDarkColors.brand));
    }
    if (_error != null) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          const Icon(Icons.wifi_off, color: Colors.white24, size: 40),
          const SizedBox(height: 12),
          Center(
              child:
                  Text(_error!, style: const TextStyle(color: Colors.white60))),
        ],
      );
    }
    if (_bookings.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Icon(Icons.night_shelter_outlined, color: Colors.white24, size: 48),
          SizedBox(height: 12),
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                'No pending stay bookings right now.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 15),
              ),
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: _bookings.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final b = _bookings[i];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: GoOutsDarkColors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_month, color: GoOutsDarkColors.brand),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.checkIn != null && b.checkOut != null
                          ? '${_fmt(b.checkIn!)} → ${_fmt(b.checkOut!)}  '
                              '(${b.nights} night${b.nights == 1 ? '' : 's'})'
                          : 'Dates pending',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${b.adults + b.children} guest'
                      '${(b.adults + b.children) == 1 ? '' : 's'}',
                      style:
                          const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(b.payoutDisplay,
                  style: const TextStyle(
                      color: GoOutsDarkColors.success,
                      fontWeight: FontWeight.bold)),
            ],
          ),
        );
      },
    );
  }

  String _fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';
}
