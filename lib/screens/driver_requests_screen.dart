import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../core/constants/app_colors.dart';
import '../services/sharetrip_service.dart';

class DriverRequestsScreen extends StatefulWidget {
  const DriverRequestsScreen({super.key});

  @override
  State<DriverRequestsScreen> createState() => _DriverRequestsScreenState();
}

class _DriverRequestsScreenState extends State<DriverRequestsScreen> {
  final _service = ShareTripService.instance;
  bool _isOnline = false;
  bool _isUpdatingPresence = false;
  bool _isLoadingProfile = true;
  Timer? _countdownTimer;
  Timer? _locationTimer;
  final Map<String, Future<Map<String, dynamic>>> _dispatchDetailFutures = {};
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadDriverStatus();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _locationTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadDriverStatus() async {
    try {
      final profile = await _service.getMyProfile();
      if (!mounted) return;
      setState(() {
        _isOnline = profile?['is_online'] == true;
        _isLoadingProfile = false;
      });
      if (_isOnline) _startLocationUpdates();
    } catch (e) {
      if (mounted) setState(() {
        _isLoadingProfile = false;
        _message = 'Could not load driver profile: $e';
      });
    }
  }

  Future<void> _toggleOnline(bool value) async {
    setState(() => _isUpdatingPresence = true);
    try {
      double? latitude;
      double? longitude;
      if (value) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          throw Exception('Location permission is required before receiving nearby requests.');
        }
        final position = await Geolocator.getCurrentPosition();
        latitude = position.latitude;
        longitude = position.longitude;
      }
      await _service.setDriverPresence(online: value, latitude: latitude, longitude: longitude);
      if (mounted) setState(() {
        _isOnline = value;
        _message = value ? 'You are online and eligible for nearby dispatch.' : 'You are now offline.';
      });
      _locationTimer?.cancel();
      if (value) _startLocationUpdates();
    } catch (e) {
      if (mounted) setState(() => _message = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isUpdatingPresence = false);
    }
  }

  void _startLocationUpdates() {
    _locationTimer?.cancel();
    _refreshLocation();
    _locationTimer = Timer.periodic(const Duration(seconds: 15), (_) => _refreshLocation());
  }

  Future<void> _refreshLocation() async {
    try {
      final current = await Geolocator.getCurrentPosition();
      await _service.setDriverPresence(online: true, latitude: current.latitude, longitude: current.longitude);
    } catch (_) { }
  }

  Future<void> _respond(String dispatchId, bool accept) async {
    try {
      await _service.respondToDispatch(dispatchId: dispatchId, accept: accept);
      if (mounted) setState(() => _message = accept
          ? 'Request accepted. Open My Trips to manage pickup and the ride.'
          : 'Request rejected. ShareTrip will contact the next eligible driver.');
    } catch (e) {
      if (mounted) setState(() => _message = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 42, 24, 24),
        decoration: const BoxDecoration(
          color: AppColors.headerNavy,
          borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Driver Dispatch', style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(_isOnline ? 'Online · Waiting for nearby requests' : 'Offline · You will not receive requests',
                style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12))),
            if (_isLoadingProfile || _isUpdatingPresence)
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            else
              Switch(value: _isOnline, onChanged: _toggleOnline, activeColor: Colors.white, activeTrackColor: Colors.green),
          ]),
        ]),
      ),
      if (_message != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFEFF2FF), borderRadius: BorderRadius.circular(10)),
            child: Text(_message!, style: const TextStyle(fontSize: 12, color: AppColors.primaryPurple)),
          ),
        ),
      Expanded(
        child: !_isOnline
            ? const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('Go online to receive requests from nearby students.', textAlign: TextAlign.center)))
            : StreamBuilder<List<Map<String, dynamic>>>(
                stream: _service.watchDriverDispatches(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return Center(child: Text('Unable to receive requests: ${snapshot.error}'));
                  final dispatches = (snapshot.data ?? []).where((d) =>
                    d['status'] == 'offered' && DateTime.tryParse(d['expires_at']?.toString() ?? '')?.isAfter(DateTime.now()) == true
                  ).toList();
                  if (dispatches.isEmpty) {
                    return const Center(child: Padding(
                      padding: EdgeInsets.all(30),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.radar, size: 48, color: AppColors.primaryPurple),
                        SizedBox(height: 12),
                        Text('No incoming requests', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                        SizedBox(height: 6),
                        Text('New requests are sent to the nearest eligible driver first.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
                      ]),
                    ));
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: dispatches.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (context, index) => _dispatchCard(dispatches[index]),
                  );
                },
              ),
      ),
    ]);
  }

  Widget _dispatchCard(Map<String, dynamic> dispatch) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _dispatchDetailFutures.putIfAbsent(dispatch['id'].toString(), () => _service.getDispatchDetails(dispatch['id'].toString())),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Card(child: Padding(padding: EdgeInsets.all(20), child: LinearProgressIndicator()));
        }
        if (snapshot.hasError) return Card(child: Padding(padding: const EdgeInsets.all(16), child: Text('Could not load request: ${snapshot.error}')));
        final row = snapshot.data!;
        final request = Map<String, dynamic>.from(row['request'] as Map);
        final student = request['student'] is Map ? Map<String, dynamic>.from(request['student']) : <String, dynamic>{};
        final expiry = DateTime.tryParse(row['expires_at']?.toString() ?? '');
        final seconds = expiry == null ? 0 : expiry.difference(DateTime.now()).inSeconds.clamp(0, 20);
        final id = row['id'].toString();
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.inputBorder), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('NEW RIDE REQUEST', style: TextStyle(color: AppColors.primaryPurple, fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 1)),
              Text('${seconds}s left', style: TextStyle(color: seconds <= 5 ? Colors.red : Colors.orange, fontWeight: FontWeight.bold, fontSize: 12)),
            ]),
            const SizedBox(height: 12),
            Text(student['full_name']?.toString() ?? 'Student', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            if (student['course'] != null) Text(student['course'].toString(), style: const TextStyle(color: AppColors.textGrey, fontSize: 11)),
            const Divider(height: 24),
            _infoLine(Icons.trip_origin, request['pickup_address']?.toString() ?? 'Pickup'),
            const SizedBox(height: 8),
            _infoLine(Icons.location_on, request['destination_address']?.toString() ?? 'Destination'),
            const Divider(height: 24),
            Row(children: [
              Expanded(child: _smallInfo('Vehicle', request['vehicle_type']?.toString() ?? '')),
              Expanded(child: _smallInfo('Passengers', '${request['passenger_count'] ?? 1}')),
              Expanded(child: _smallInfo('Fare', '₱${(request['fare_total'] as num? ?? 0).toStringAsFixed(2)}')),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(
                onPressed: seconds == 0 ? null : () => _respond(id, false),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Reject'),
              )),
              const SizedBox(width: 10),
              Expanded(child: ElevatedButton(
                onPressed: seconds == 0 ? null : () => _respond(id, true),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryPurple, foregroundColor: Colors.white),
                child: const Text('Accept'),
              )),
            ]),
          ]),
        );
      },
    );
  }

  Widget _infoLine(IconData icon, String text) => Row(children: [
    Icon(icon, color: AppColors.primaryPurple, size: 18),
    const SizedBox(width: 8),
    Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: AppColors.textDark))),
  ]);

  Widget _smallInfo(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(color: AppColors.textGrey, fontSize: 10)),
    const SizedBox(height: 3),
    Text(value, style: const TextStyle(color: AppColors.textDark, fontWeight: FontWeight.bold, fontSize: 12)),
  ]);
}
