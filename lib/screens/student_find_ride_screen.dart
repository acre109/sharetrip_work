import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../core/constants/app_colors.dart';
import '../services/sharetrip_service.dart';
import '../widgets/live_map_view.dart';

class StudentFindRideScreen extends StatefulWidget {
  const StudentFindRideScreen({super.key});

  @override
  State<StudentFindRideScreen> createState() => _StudentFindRideScreenState();
}

class _StudentFindRideScreenState extends State<StudentFindRideScreen> {
  final _pickupController = TextEditingController();
  final _destinationController = TextEditingController();
  final _service = ShareTripService.instance;

  final List<String> _vehicles = ['Motorcycle', 'Tricycle', 'Shuttle'];
  String _selectedVehicle = 'Motorcycle';
  int _passengerCount = 1;
  bool _selectingPickup = true;
  bool _isSubmitting = false;
  bool _isLoadingProfile = true;
  LatLng? _pickupPoint;
  LatLng? _destinationPoint;
  String? _activeRequestId;
  Map<String, dynamic>? _activeRequest;
  String? _errorMessage;
  Timer? _dispatchTimer;
  Timer? _trackingTimer;

  @override
  void initState() {
    super.initState();
    _loadStudentProfile();
  }

  @override
  void dispose() {
    _dispatchTimer?.cancel();
    _trackingTimer?.cancel();
    _pickupController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _loadStudentProfile() async {
    try {
      final profile = await _service.getMyProfile();
      if (!mounted) return;
      if (profile != null) {
        _pickupController.text = profile['home_pickup_address'] ?? '';
        final lat = profile['home_latitude'];
        final lng = profile['home_longitude'];
        if (lat != null && lng != null) {
          _pickupPoint = LatLng((lat as num).toDouble(), (lng as num).toDouble());
        }
      }
      final active = await _service.getActiveStudentRequest();
      if (!mounted) return;
      if (active != null) {
        _startTracking(active['id'].toString());
      }
      if (active != null && active['status'] == 'searching') {
        final requestId = active['id'].toString();
        _dispatchTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
          try { await _service.advanceExpiredDispatch(requestId); } catch (_) { }
        });
      }
      setState(() {
        _activeRequest = active;
        _activeRequestId = active?['id']?.toString();
        _isLoadingProfile = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        _isLoadingProfile = false;
        _errorMessage = 'Could not load your saved pickup address: $e';
      });
    }
  }

  void _startTracking(String requestId) {
    _trackingTimer?.cancel();
    _trackingTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      try {
        final latest = await _service.getActiveStudentRequest();
        if (mounted && latest != null && latest['id'].toString() == requestId) {
          setState(() => _activeRequest = latest);
        }
      } catch (_) { }
    });
  }

  Future<void> _useCurrentLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is required to use your current location.');
      }
      final position = await Geolocator.getCurrentPosition();
      final point = LatLng(position.latitude, position.longitude);
      setState(() {
        if (_selectingPickup) {
          _pickupPoint = point;
        } else {
          _destinationPoint = point;
        }
      });
    } catch (e) {
      if (mounted) _showMessage(e.toString(), isError: true);
    }
  }

  Future<void> _requestRide() async {
    if (_pickupController.text.trim().isEmpty ||
        _destinationController.text.trim().isEmpty ||
        _pickupPoint == null ||
        _destinationPoint == null) {
      _showMessage('Enter both addresses and pin both locations on the map.', isError: true);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final result = await _service.createRideRequest(
        pickupAddress: _pickupController.text.trim(),
        pickupLatitude: _pickupPoint!.latitude,
        pickupLongitude: _pickupPoint!.longitude,
        destinationAddress: _destinationController.text.trim(),
        destinationLatitude: _destinationPoint!.latitude,
        destinationLongitude: _destinationPoint!.longitude,
        vehicleType: _selectedVehicle,
        passengerCount: _passengerCount,
      );

      final requestId = result['request_id']?.toString();
      if (requestId == null) throw Exception('The booking was created without a request ID.');
      if (!mounted) return;
      _startTracking(requestId);
      _dispatchTimer?.cancel();
      _dispatchTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
        try { await _service.advanceExpiredDispatch(requestId); } catch (_) { }
      });
      setState(() {
        _activeRequestId = requestId;
        _activeRequest = {
          'id': requestId,
          'fare_total': result['fare_total'],
          'distance_km': result['distance_km'],
          'status': (result['dispatch'] is Map && result['dispatch']['dispatched'] == false)
              ? 'no_driver'
              : 'searching',
        };
      });
      _showMessage('Booking request submitted. ShareTrip is contacting the nearest eligible driver.');
    } catch (e) {
      if (mounted) _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _cancelRequest() async {
    if (_activeRequestId == null) return;
    try {
      await _service.cancelStudentRequest(_activeRequestId!);
      _dispatchTimer?.cancel();
      _trackingTimer?.cancel();
      if (mounted) setState(() {
        _activeRequestId = null;
        _activeRequest = null;
      });
      _showMessage('Booking cancelled.');
    } catch (e) {
      _showMessage(e.toString(), isError: true);
    }
  }

  Future<void> _confirmBoarding() async {
    if (_activeRequestId == null) return;
    try {
      await _service.confirmBoarding(_activeRequestId!);
      _showMessage('Pickup confirmed. Your driver can now start the trip.');
    } catch (e) {
      _showMessage(e.toString(), isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red : Colors.green,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 24),
            decoration: const BoxDecoration(color: AppColors.headerNavy),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
              ),
              const SizedBox(height: 20),
              const Text('Book a Ride', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Choose your pickup and destination. We will find the driver.',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: _isLoadingProfile
                ? const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()))
                : _activeRequestId != null
                    ? _buildActiveRequest()
                    : _buildBookingForm(),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingForm() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_errorMessage != null) _messageCard(_errorMessage!, Colors.orange),
      _sectionLabel('PICKUP ADDRESS'),
      TextField(controller: _pickupController, decoration: _inputDecoration('Your saved home address')),
      const SizedBox(height: 14),
      _sectionLabel('DESTINATION'),
      TextField(controller: _destinationController, decoration: _inputDecoration('Where are you going?')),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _locationChoice('Pin pickup', _selectingPickup)),
        const SizedBox(width: 10),
        Expanded(child: _locationChoice('Pin destination', !_selectingPickup)),
      ]),
      const SizedBox(height: 10),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _useCurrentLocation,
          icon: const Icon(Icons.my_location),
          label: Text(_selectingPickup ? 'Use current location for pickup' : 'Use current location for destination'),
        ),
      ),
      const SizedBox(height: 10),
      LiveMapView(
        height: 250,
        initialSelection: _selectingPickup ? _pickupPoint : _destinationPoint,
        onLocationSelected: (point) {
          setState(() {
            if (_selectingPickup) {
              _pickupPoint = point;
            } else {
              _destinationPoint = point;
            }
          });
        },
      ),
      const SizedBox(height: 8),
      Text(
        'Pickup pin: ${_pickupPoint == null ? 'Not set' : '${_pickupPoint!.latitude.toStringAsFixed(5)}, ${_pickupPoint!.longitude.toStringAsFixed(5)}'}',
        style: const TextStyle(fontSize: 11, color: AppColors.textGrey),
      ),
      Text(
        'Destination pin: ${_destinationPoint == null ? 'Not set' : '${_destinationPoint!.latitude.toStringAsFixed(5)}, ${_destinationPoint!.longitude.toStringAsFixed(5)}'}',
        style: const TextStyle(fontSize: 11, color: AppColors.textGrey),
      ),
      const SizedBox(height: 20),
      _sectionLabel('VEHICLE TYPE'),
      DropdownButtonFormField<String>(
        value: _selectedVehicle,
        decoration: _inputDecoration('Select vehicle'),
        items: _vehicles.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
        onChanged: (value) => setState(() => _selectedVehicle = value ?? _selectedVehicle),
      ),
      const SizedBox(height: 18),
      _sectionLabel('PASSENGERS INCLUDING YOU'),
      Row(children: [
        IconButton(onPressed: _passengerCount > 1 ? () => setState(() => _passengerCount--) : null, icon: const Icon(Icons.remove_circle_outline)),
        Text('$_passengerCount', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        IconButton(onPressed: _passengerCount < 10 ? () => setState(() => _passengerCount++) : null, icon: const Icon(Icons.add_circle_outline)),
        const Expanded(child: Text('The system checks vehicle capacity before dispatch.', style: TextStyle(fontSize: 11, color: AppColors.textGrey))),
      ]),
      const SizedBox(height: 20),
      SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          onPressed: _isSubmitting ? null : _requestRide,
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryPurple, foregroundColor: Colors.white),
          child: _isSubmitting
              ? const CircularProgressIndicator(color: Colors.white)
              : const Text('Find My Driver', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ),
    ]);
  }

  Widget _buildActiveRequest() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _service.watchStudentRequests(),
      builder: (context, snapshot) {
        final rows = snapshot.data ?? [];
        final matches = rows.where((row) => row['id']?.toString() == _activeRequestId).toList();
        final request = <String, dynamic>{};
        if (_activeRequest != null) request.addAll(_activeRequest!);
        if (matches.isNotEmpty) request.addAll(matches.first);
        final status = request['status']?.toString() ?? 'searching';
        final fare = request['fare_total'] ?? _activeRequest?['fare_total'];
        final distance = request['distance_km'] ?? _activeRequest?['distance_km'];
        final driver = request['driver'];
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12)]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('YOUR BOOKING', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textGrey, fontSize: 11, letterSpacing: 1)),
            const SizedBox(height: 12),
            Text(_statusTitle(status), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text(_statusDescription(status), style: const TextStyle(color: AppColors.textGrey, height: 1.4)),
            if (status == 'searching') ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              const Text('Nearest eligible drivers are contacted one at a time.', style: TextStyle(fontSize: 12, color: AppColors.textGrey)),
            ],
            if (driver is Map && driver['last_latitude'] != null && driver['last_longitude'] != null) ...[
              const SizedBox(height: 14),
              const Text('DRIVER LOCATION', style: TextStyle(color: AppColors.textGrey, fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 1)),
              const SizedBox(height: 8),
              LiveMapView(
                height: 170,
                interactive: false,
                driverLocation: LatLng((driver['last_latitude'] as num).toDouble(), (driver['last_longitude'] as num).toDouble()),
              ),
            ],
            const Divider(height: 28),
            if (fare != null) _detailLine('Estimated fare', '₱${(fare as num).toStringAsFixed(2)}'),
            if (distance != null) _detailLine('Route distance', '${(distance as num).toStringAsFixed(2)} km'),
            if (driver is Map) _detailLine('Driver', driver['full_name']?.toString() ?? 'Assigned'),
            if (status == 'arrived') ...[
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, child: ElevatedButton(
                onPressed: _confirmBoarding,
                child: const Text('Confirm I Am On Board'),
              )),
            ],
            if (status == 'no_driver') ...[
              const SizedBox(height: 12),
              const Text('No eligible driver is available right now. Cancel this request and try again later.',
                  style: TextStyle(color: Colors.red, fontSize: 12)),
            ],
            if (['searching', 'pending', 'accepted', 'driver_en_route', 'arrived', 'no_driver'].contains(status)) ...[
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: OutlinedButton(
                onPressed: _cancelRequest,
                child: const Text('Cancel Booking'),
              )),
            ],
            if (status == 'in_progress')
              const Padding(padding: EdgeInsets.only(top: 12), child: Text('Your trip is underway.')),
            if (status == 'completed') ...[
              const Padding(padding: EdgeInsets.only(top: 12), child: Text('Trip completed. Thank you for riding with ShareTrip.')),
              SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () { _dispatchTimer?.cancel(); _trackingTimer?.cancel(); setState(() { _activeRequestId = null; _activeRequest = null; }); }, child: const Text('Book Another Ride'))),
            ],
            if (status == 'cancelled' || status == 'no_driver')
              SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () { _dispatchTimer?.cancel(); _trackingTimer?.cancel(); setState(() { _activeRequestId = null; _activeRequest = null; }); }, child: const Text('Start New Booking'))),
            if (snapshot.hasError)
              Padding(padding: const EdgeInsets.only(top: 12), child: Text('Live status update unavailable: ${snapshot.error}', style: const TextStyle(color: Colors.red, fontSize: 11))),
          ]),
        );
      },
    );
  }

  String _statusTitle(String status) {
    switch (status) {
      case 'searching': return 'Finding your driver';
      case 'accepted': return 'Driver assigned';
      case 'driver_en_route': return 'Driver is on the way';
      case 'arrived': return 'Your driver has arrived';
      case 'boarding_confirmed': return 'Boarding confirmed';
      case 'in_progress': return 'Trip in progress';
      case 'completed': return 'Trip completed';
      case 'cancelled': return 'Booking cancelled';
      case 'no_driver': return 'No driver available';
      default: return 'Booking status';
    }
  }

  String _statusDescription(String status) {
    if (status == 'arrived') return 'Check the vehicle and driver, then confirm that you are on board. The driver cannot start before your confirmation.';
    if (status == 'no_driver') return 'The system could not find an eligible nearby driver for this request.';
    return 'Your booking status updates as the driver responds and progresses through the trip.';
  }

  Widget _locationChoice(String label, bool selected) => OutlinedButton(
    onPressed: () => setState(() => _selectingPickup = label == 'Pin pickup'),
    style: OutlinedButton.styleFrom(
      foregroundColor: selected ? Colors.white : AppColors.primaryPurple,
      backgroundColor: selected ? AppColors.primaryPurple : Colors.white,
    ),
    child: Text(label),
  );

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textGrey, letterSpacing: 0.8)),
  );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: const Color(0xFFFAFAFC),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inputBorder)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inputBorder)),
  );

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: AppColors.textGrey, fontSize: 12)),
      Text(value, style: const TextStyle(color: AppColors.textDark, fontWeight: FontWeight.bold, fontSize: 13)),
    ]),
  );

  Widget _messageCard(String message, Color color) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
    child: Text(message, style: TextStyle(color: color, fontSize: 12)),
  );
}
