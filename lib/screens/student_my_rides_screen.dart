import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../services/sharetrip_service.dart';

class StudentMyRidesScreen extends StatefulWidget {
  final VoidCallback onBookRide;
  const StudentMyRidesScreen({super.key, required this.onBookRide});

  @override
  State<StudentMyRidesScreen> createState() => _StudentMyRidesScreenState();
}

class _StudentMyRidesScreenState extends State<StudentMyRidesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _service = ShareTripService.instance;
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _active = [];
  List<Map<String, dynamic>> _past = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadRides();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadRides() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final rides = await _service.getStudentRequests();
      if (!mounted) return;
      setState(() {
        _active = rides.where((r) => !['completed', 'cancelled', 'no_driver'].contains(r['status'])).toList();
        _past = rides.where((r) => ['completed', 'cancelled', 'no_driver'].contains(r['status'])).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _isLoading = false; });
    }
  }

  Future<void> _cancel(String id) async {
    try {
      await _service.cancelStudentRequest(id);
      await _loadRides();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _confirmBoarding(String id) async {
    try {
      await _service.confirmBoarding(id);
      await _loadRides();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _rateDriver(String id) async {
    int stars = 5;
    final comment = TextEditingController();
    final submit = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Rate your driver'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('How was your ride?'),
          DropdownButton<int>(value: stars, isExpanded: true, items: [1,2,3,4,5].map((n) => DropdownMenuItem(value: n, child: Text('$n star${n == 1 ? '' : 's'}'))).toList(), onChanged: (v) => setDialogState(() => stars = v ?? 5)),
          TextField(controller: comment, maxLines: 2, decoration: const InputDecoration(hintText: 'Optional feedback')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Submit'))],
      ),
    ));
    if (submit == true) {
      try {
        await _service.submitRating(requestId: id, stars: stars, comment: comment.text.trim());
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Driver rating submitted.')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    comment.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 42, 24, 24),
        decoration: const BoxDecoration(color: AppColors.headerNavy, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28))),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('My Rides', style: TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w800)),
          SizedBox(height: 5),
          Text('Track your booking and review completed trips', style: TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ),
      const SizedBox(height: 12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: TabBar(
        controller: _tabController,
        labelColor: AppColors.primaryPurple,
        unselectedLabelColor: AppColors.textGrey,
        indicatorColor: AppColors.primaryPurple,
        tabs: [Tab(text: 'Active (${_active.length})'), Tab(text: 'History (${_past.length})')],
      )),
      Expanded(child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!, textAlign: TextAlign.center)))
              : TabBarView(controller: _tabController, children: [
                  _rideList(_active, isPast: false),
                  _rideList(_past, isPast: true),
                ])),
    ]);
  }

  Widget _rideList(List<Map<String, dynamic>> rides, {required bool isPast}) {
    if (rides.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(isPast ? 'Your completed and cancelled rides will appear here.' : 'You have no active bookings.', style: const TextStyle(color: AppColors.textGrey), textAlign: TextAlign.center),
      if (!isPast) TextButton(onPressed: widget.onBookRide, child: const Text('Book a ride')),
    ]));
    return RefreshIndicator(onRefresh: _loadRides, child: ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: rides.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) => _rideCard(rides[index], isPast: isPast),
    ));
  }

  Widget _rideCard(Map<String, dynamic> ride, {required bool isPast}) {
    final status = ride['status']?.toString() ?? '';
    final driver = ride['driver'] is Map ? Map<String, dynamic>.from(ride['driver']) : <String, dynamic>{};
    final id = ride['id'].toString();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.inputBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('SHARETRIP BOOKING', style: TextStyle(color: AppColors.primaryPurple, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
          Text(status.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(color: AppColors.primaryPurple, fontSize: 9, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 12),
        _line(Icons.trip_origin, ride['pickup_address']?.toString() ?? ''),
        const SizedBox(height: 8),
        _line(Icons.location_on, ride['destination_address']?.toString() ?? ''),
        const Divider(height: 24),
        _detail('Driver', driver['full_name']?.toString() ?? (status == 'searching' ? 'Finding a driver' : 'Not assigned')),
        _detail('Vehicle', ride['vehicle_type']?.toString() ?? ''),
        _detail('Passengers', '${ride['passenger_count'] ?? 1}'),
        _detail('Fare', '₱${(ride['fare_total'] as num? ?? 0).toStringAsFixed(2)}'),
        if (status == 'arrived') ...[
          const SizedBox(height: 12),
          const Text('Your driver has arrived. Confirm only after you have boarded the correct vehicle.', style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
          SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => _confirmBoarding(id), child: const Text('Confirm I Am On Board'))),
        ],
        if (!isPast && ['searching','pending','accepted','driver_en_route','arrived'].contains(status))
          SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => _cancel(id), child: const Text('Cancel Booking'))),
        if (status == 'completed')
          SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => _rateDriver(id), child: const Text('Rate Driver'))),
        if (status == 'no_driver') const Text('No eligible driver was available for this request.', style: TextStyle(color: Colors.red, fontSize: 11)),
      ]),
    );
  }

  Widget _line(IconData icon, String value) => Row(children: [Icon(icon, size: 17, color: AppColors.primaryPurple), const SizedBox(width: 8), Expanded(child: Text(value, style: const TextStyle(fontSize: 12, color: AppColors.textDark)))]);
  Widget _detail(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: const TextStyle(color: AppColors.textGrey, fontSize: 11)), Text(value, style: const TextStyle(color: AppColors.textDark, fontWeight: FontWeight.bold, fontSize: 12))]));
}
