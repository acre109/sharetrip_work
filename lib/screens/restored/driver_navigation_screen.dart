import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';

/// Driver-side pickup navigation. Uses the device's live GPS and can hand off
/// turn-by-turn directions to the device's map app. Live student coordinates
/// will be supplied by the ride-location backend integration.
class DriverNavigationScreen extends StatefulWidget {
  final double? pickupLatitude;
  final double? pickupLongitude;
  final String studentName;
  const DriverNavigationScreen({super.key, this.pickupLatitude, this.pickupLongitude, this.studentName = 'Student'});

  @override
  State<DriverNavigationScreen> createState() => _DriverNavigationScreenState();
}

class _DriverNavigationScreenState extends State<DriverNavigationScreen> {
  Position? _position;
  String? _error;
  bool _loading = true;
  @override
  void initState() { super.initState(); _locate(); }

  Future<void> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Turn on device location to use navigation.');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) throw Exception('Location permission is required.');
      final p = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      if (mounted) setState(() { _position = p; _loading = false; });
    } catch (e) { if (mounted) setState(() { _error = e.toString().replaceFirst('Exception: ', ''); _loading = false; }); }
  }

  Future<void> _openDirections() async {
    final p = _position;
    if (p == null) return;
    if (widget.pickupLatitude == null || widget.pickupLongitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pickup coordinates will appear once live ride-location sharing is connected.')));
      return;
    }
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&origin=${p.latitude},${p.longitude}&destination=${widget.pickupLatitude},${widget.pickupLongitude}&travelmode=driving');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open a maps application.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _position == null ? const LatLng(14.1833, 121.2667) : LatLng(_position!.latitude, _position!.longitude);
    final pickup = widget.pickupLatitude == null || widget.pickupLongitude == null ? null : LatLng(widget.pickupLatitude!, widget.pickupLongitude!);
    return Scaffold(
      appBar: AppBar(title: const Text('Pickup Navigation')),
      body: Column(children: [
        Expanded(child: Stack(children: [
          FlutterMap(options: MapOptions(initialCenter: current, initialZoom: 15), children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.sharetrip.app'),
            MarkerLayer(markers: [
              if (_position != null) Marker(point: current, width: 44, height: 44, child: const Icon(Icons.navigation, color: AppColors.primaryPurple, size: 36)),
              if (pickup != null) Marker(point: pickup, width: 44, height: 44, child: const Icon(Icons.location_pin, color: Colors.red, size: 40)),
            ]),
          ]),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null) Align(alignment: Alignment.topCenter, child: Container(margin: const EdgeInsets.all(12), padding: const EdgeInsets.all(12), color: Colors.white, child: Text(_error!))),
        ])),
        Container(width: double.infinity, padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Pickup for ${widget.studentName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 6),
          Text(pickup == null ? 'Waiting for the ride pickup location to be shared.' : 'Pickup coordinates received.', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: _position == null ? null : _openDirections, icon: const Icon(Icons.directions), label: const Text('Open turn-by-turn directions'))),
          const Text('The map shows your device GPS. Student live tracking and in-app route updates require the ride-location backend connection.', style: TextStyle(fontSize: 11, color: Colors.black54)),
        ])),
      ]),
    );
  }
}
