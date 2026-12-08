import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';

class StudentTripHistoryScreen extends StatefulWidget {
  const StudentTripHistoryScreen({super.key});
  @override
  State<StudentTripHistoryScreen> createState() => _StudentTripHistoryScreenState();
}

class _StudentTripHistoryScreenState extends State<StudentTripHistoryScreen> {
  final _client = Supabase.instance.client;
  final _search = TextEditingController();
  List<Map<String, dynamic>> _trips = [];
  bool _loading = true;
  String? _error;
  int _selectedFilterIndex = 0;
  final List<String> _filters = ['All', 'Completed', 'Cancelled'];

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _load() async {
    final user = _client.auth.currentUser;
    if (user == null) { setState(() { _loading = false; _error = 'Please sign in to view your trip history.'; }); return; }
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client.from('ride_requests')
          .select('id, vehicle_type, passenger_count, fare_total, status, pickup_address, destination_address, distance_km, created_at, driver:profiles!ride_requests_assigned_driver_id_fkey(full_name, vehicle_type, plate_number)')
          .eq('student_id', user.id).order('created_at', ascending: false);
      if (mounted) setState(() { _trips = List<Map<String, dynamic>>.from(rows); _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = 'Could not load trip history: $e'; _loading = false; });
    }
  }

  List<Map<String, dynamic>> get _visibleTrips {
    final query = _search.text.trim().toLowerCase();
    return _trips.where((trip) {
      final status = trip['status']?.toString() ?? '';
      if (_selectedFilterIndex == 1 && status != 'completed') return false;
      if (_selectedFilterIndex == 2 && status != 'cancelled') return false;
      final driver = trip['driver'] is Map ? trip['driver'] as Map : const {};
      final text = '${driver['full_name'] ?? 'Unassigned driver'} ${trip['vehicle_type'] ?? ''} ${trip['pickup_address'] ?? ''} ${trip['destination_address'] ?? ''}'.toLowerCase();
      return text.contains(query);
    }).toList();
  }

  String _label(String value) => value.replaceAll('_', ' ').split(' ').map((s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}').join(' ');
  String _date(dynamic raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (value == null) return '';
    return '${value.month}/${value.day}/${value.year}';
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleTrips;
    return Scaffold(backgroundColor: const Color(0xFFF7F8FA), body: Column(children: [
      Container(width: double.infinity, padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 24), decoration: const BoxDecoration(color: AppColors.headerNavy, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(onTap: () => Navigator.pop(context), child: Container(width: 40, height: 40, decoration: BoxDecoration(color: Colors.white.withOpacity(.1), shape: BoxShape.circle), child: const Icon(Icons.arrow_back, color: Colors.white, size: 20))),
        const SizedBox(height: 20),
        const Text('Trip History', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
        Text('Your previous campus rides', style: TextStyle(color: Colors.white.withOpacity(.7), fontSize: 13)),
        const SizedBox(height: 16),
        Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)), child: TextField(controller: _search, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Search trip history...', prefixIcon: Icon(Icons.search), border: InputBorder.none))),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: List.generate(_filters.length, (index) => ChoiceChip(label: Text(_filters[index]), selected: _selectedFilterIndex == index, onSelected: (_) => setState(() => _selectedFilterIndex = index))),),
      ])),
      Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _error != null
        ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
        : visible.isEmpty ? const Center(child: Text('No trips found.', style: TextStyle(color: AppColors.textGrey)))
        : RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.all(20), itemCount: visible.length, itemBuilder: (context, index) {
          final trip = visible[index];
          final driver = trip['driver'] is Map ? trip['driver'] as Map : const {};
          final status = trip['status']?.toString() ?? 'unknown';
          final cancelled = status == 'cancelled' || status == 'no_driver';
          final date = _date(trip['created_at']);
          final fare = (trip['fare_total'] as num?)?.toDouble() ?? 0;
          final vehicle = '${trip['vehicle_type'] ?? 'Vehicle'} · ${trip['passenger_count'] ?? 1} passenger(s)${date.isEmpty ? '' : ' · $date'}';
          return Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(driver['full_name']?.toString() ?? 'Driver not assigned', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textDark)), const SizedBox(height: 4), Text(vehicle, style: const TextStyle(fontSize: 12, color: AppColors.textGrey))])), Chip(label: Text(_label(status)), backgroundColor: cancelled ? const Color(0xFFFFEBEE) : status == 'completed' ? const Color(0xFFE8F8F0) : const Color(0xFFF0F1FF))),
            const SizedBox(height: 10), Text('${trip['pickup_address'] ?? ''}  →  ${trip['destination_address'] ?? ''}', style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
            const SizedBox(height: 12), Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('₱${fare.toStringAsFixed(2)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark)), Text('${(trip['distance_km'] as num?)?.toStringAsFixed(2) ?? '0.00'} km', style: const TextStyle(color: AppColors.textGrey, fontSize: 12))]),
          ])));
        })),
      ),
    ]));
  }
}
