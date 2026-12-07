import 'dart:async';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../services/sharetrip_service.dart';

class DriverMyTripsScreen extends StatefulWidget {
  const DriverMyTripsScreen({super.key});

  @override
  State<DriverMyTripsScreen> createState() => _DriverMyTripsScreenState();
}

class _DriverMyTripsScreenState extends State<DriverMyTripsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _service = ShareTripService.instance;
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _currentTrips = [];
  List<Map<String, dynamic>> _pastTrips = [];
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchTrips();
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) => _refreshTripsQuietly());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchTrips() async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      final requests = await _service.getDriverRequests();
      if (!mounted) return;
      setState(() {
        _currentTrips = requests.where((r) => [
          'accepted', 'driver_en_route', 'arrived', 'boarding_confirmed', 'in_progress'
        ].contains(r['status'])).toList();
        _pastTrips = requests.where((r) => ['completed', 'cancelled'].contains(r['status'])).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _errorMessage = e.toString(); _isLoading = false; });
    }
  }

  Future<void> _refreshTripsQuietly() async {
    try {
      final requests = await _service.getDriverRequests();
      if (!mounted) return;
      setState(() {
        _currentTrips = requests.where((r) => [
          'accepted', 'driver_en_route', 'arrived', 'boarding_confirmed', 'in_progress'
        ].contains(r['status'])).toList();
        _pastTrips = requests.where((r) => ['completed', 'cancelled'].contains(r['status'])).toList();
      });
    } catch (_) { }
  }

  Future<void> _updateStatus(String requestId, String status) async {
    try {
      await _service.updateRideStatus(requestId, status);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ride status updated.'), backgroundColor: Colors.green));
      }
      await _fetchTrips();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
    }
  }

  Future<void> _cancelRide(String requestId) async {
    try {
      await _service.cancelDriverRequest(requestId);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ride cancelled. ShareTrip will contact the next eligible driver.')));
      await _fetchTrips();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
    }
  }

  Future<void> _rateStudent(String requestId) async {
    int stars = 5;
    final commentController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: const Text('Rate passenger'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('How was your experience with this student?'),
          const SizedBox(height: 12),
          DropdownButton<int>(value: stars, isExpanded: true, items: [1,2,3,4,5].map((n) => DropdownMenuItem(value: n, child: Text('$n star${n == 1 ? '' : 's'}'))).toList(), onChanged: (v) => setDialogState(() => stars = v ?? 5)),
          TextField(controller: commentController, decoration: const InputDecoration(hintText: 'Optional feedback'), maxLines: 2),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Submit'))],
      )),
    );
    if (confirmed == true) {
      try {
        await _service.submitRating(requestId: requestId, stars: stars, comment: commentController.text.trim());
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Passenger rating submitted.')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    commentController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 42, 24, 24),
        decoration: const BoxDecoration(color: AppColors.headerNavy, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28))),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('My Trips', style: TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w800)),
          SizedBox(height: 5),
          Text('Manage accepted requests and completed rides', style: TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: TabBar(
          controller: _tabController,
          labelColor: AppColors.primaryPurple,
          unselectedLabelColor: AppColors.textGrey,
          indicatorColor: AppColors.primaryPurple,
          tabs: [Tab(text: 'Current (${_currentTrips.length})'), Tab(text: 'Past (${_pastTrips.length})')],
        ),
      ),
      Expanded(child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_errorMessage!, textAlign: TextAlign.center)))
              : TabBarView(controller: _tabController, children: [
                  _tripList(_currentTrips, isPast: false),
                  _tripList(_pastTrips, isPast: true),
                ])),
    ]);
  }

  Widget _tripList(List<Map<String, dynamic>> trips, {required bool isPast}) {
    if (trips.isEmpty) return Center(child: Text(isPast ? 'Completed rides will appear here.' : 'No accepted rides yet.', style: const TextStyle(color: AppColors.textGrey)));
    return RefreshIndicator(
      onRefresh: _fetchTrips,
      child: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: trips.length,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (context, index) => _tripCard(trips[index], isPast: isPast),
      ),
    );
  }

  Widget _tripCard(Map<String, dynamic> ride, {required bool isPast}) {
    final status = ride['status']?.toString() ?? '';
    final student = ride['student'] is Map ? Map<String, dynamic>.from(ride['student']) : <String, dynamic>{};
    final requestId = ride['id'].toString();
    String? nextStatus;
    String? actionLabel;
    String instruction = '';

    if (status == 'accepted') {
      nextStatus = 'driver_en_route';
      actionLabel = 'Head to Pickup';
      instruction = 'Proceed to the student pickup location.';
    } else if (status == 'driver_en_route') {
      nextStatus = 'arrived';
      actionLabel = 'Mark Arrived';
      instruction = 'Only mark arrived when you are physically at the pickup point.';
    } else if (status == 'arrived') {
      instruction = 'Waiting for the student to confirm boarding. You cannot start the trip yet.';
    } else if (status == 'boarding_confirmed') {
      nextStatus = 'in_progress';
      actionLabel = 'Start Trip';
      instruction = 'The student confirmed boarding. You may now start the ride.';
    } else if (status == 'in_progress') {
      nextStatus = 'completed';
      actionLabel = 'Complete Trip';
      instruction = 'Complete only after reaching the destination.';
    }

    final statusLabel = status.replaceAll('_', ' ').toUpperCase();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.inputBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('RIDE REQUEST', style: TextStyle(color: AppColors.primaryPurple, fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 1)),
          Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFEFF2FF), borderRadius: BorderRadius.circular(12)), child: Text(statusLabel, style: const TextStyle(color: AppColors.primaryPurple, fontSize: 9, fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: 10),
        Text(student['full_name']?.toString() ?? 'Student', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        if (student['course'] != null) Text(student['course'].toString(), style: const TextStyle(color: AppColors.textGrey, fontSize: 11)),
        const Divider(height: 24),
        _line(Icons.trip_origin, ride['pickup_address']?.toString() ?? ''),
        const SizedBox(height: 8),
        _line(Icons.location_on, ride['destination_address']?.toString() ?? ''),
        const Divider(height: 24),
        Row(children: [
          Expanded(child: _value('Passengers', '${ride['passenger_count'] ?? 1}')),
          Expanded(child: _value('Vehicle', ride['vehicle_type']?.toString() ?? '')),
          Expanded(child: _value('Fare', '₱${(ride['fare_total'] as num? ?? 0).toStringAsFixed(2)}')),
        ]),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFEFF8F2), borderRadius: BorderRadius.circular(10)),
          child: Text(
            (ride['estimated_fuel_saved_liters'] as num? ?? 0) > 0
                ? 'Estimated shared-trip fuel savings: ${(ride['estimated_fuel_saved_liters'] as num).toStringAsFixed(2)} L · ₱${(ride['estimated_fuel_saved_pesos'] as num? ?? 0).toStringAsFixed(2)}'
                : 'Fuel-saving estimate unavailable until the admin configures vehicle efficiency and fuel price.',
            style: const TextStyle(color: Color(0xFF24734A), fontSize: 11),
          ),
        ),
        if (instruction.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(instruction, style: const TextStyle(color: AppColors.textGrey, fontSize: 11, height: 1.4)),
        ],
        if (!isPast && nextStatus != null) ...[
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: () => _updateStatus(requestId, nextStatus!),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryPurple, foregroundColor: Colors.white),
            child: Text(actionLabel!),
          )),
        ],
        if (!isPast && ['accepted', 'driver_en_route', 'arrived'].contains(status))
          SizedBox(width: double.infinity, child: TextButton(onPressed: () => _cancelRide(requestId), child: const Text('Cancel and Reassign', style: TextStyle(color: Colors.red)))),
        if (status == 'completed') ...[
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => _rateStudent(requestId), child: const Text('Rate Passenger'))),
        ],
      ]),
    );
  }

  Widget _line(IconData icon, String value) => Row(children: [Icon(icon, size: 17, color: AppColors.primaryPurple), const SizedBox(width: 8), Expanded(child: Text(value, style: const TextStyle(fontSize: 12, color: AppColors.textDark)))]);
  Widget _value(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textGrey)), const SizedBox(height: 3), Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textDark))]);
}
