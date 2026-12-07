import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../core/constants/app_colors.dart';

class LiveMapView extends StatefulWidget {
  final double height;
  final bool interactive;
  final LatLng? initialSelection;
  final LatLng? driverLocation;
  final ValueChanged<LatLng>? onLocationSelected;

  const LiveMapView({
    super.key,
    this.height = 200,
    this.interactive = true,
    this.initialSelection,
    this.driverLocation,
    this.onLocationSelected,
  });

  @override
  State<LiveMapView> createState() => _LiveMapViewState();
}

class _LiveMapViewState extends State<LiveMapView> {
  final MapController _mapController = MapController();
  LatLng _currentCenter = const LatLng(14.2667, 121.1167); // Bay, Laguna default
  Marker? _userMarker;
  Marker? _selectedMarker;
  Marker? _driverMarker;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    if (widget.initialSelection != null) {
      _currentCenter = widget.initialSelection!;
      _selectedMarker = _makeSelectionMarker(_currentCenter);
    }
    if (widget.driverLocation != null) {
      _currentCenter = widget.driverLocation!;
      _driverMarker = _makeDriverMarker(_currentCenter);
    }
    if (widget.initialSelection == null && widget.driverLocation == null) {
      _getUserLocation();
    } else {
      _isLoading = false;
    }
  }

  @override
  void didUpdateWidget(covariant LiveMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.driverLocation != oldWidget.driverLocation && widget.driverLocation != null) {
      _driverMarker = _makeDriverMarker(widget.driverLocation!);
      _currentCenter = widget.driverLocation!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _mapController.move(widget.driverLocation!, 15.0);
      });
    }
    if (widget.initialSelection != oldWidget.initialSelection) {
      _selectedMarker = widget.initialSelection == null ? null : _makeSelectionMarker(widget.initialSelection!);
      if (widget.initialSelection != null) {
        _currentCenter = widget.initialSelection!;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _mapController.move(widget.initialSelection!, 15.0);
        });
      }
    }
  }

  Future<void> _getUserLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _isLoading = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() => _isLoading = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() => _isLoading = false);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _currentCenter = LatLng(position.latitude, position.longitude);
        _userMarker = Marker(
          point: _currentCenter,
          width: 40,
          height: 40,
          child: const Icon(Icons.my_location, color: AppColors.primaryPurple, size: 36),
        );
        _isLoading = false;
      });
      _mapController.move(_currentCenter, 15.0);
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.inputBorder, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentCenter,
              initialZoom: 14.0,
              minZoom: 10.0,
              maxZoom: 18.0,
              interactionOptions: InteractionOptions(
                flags: widget.interactive ? InteractiveFlag.all : InteractiveFlag.none,
              ),
              onTap: widget.onLocationSelected == null
                  ? null
                  : (tapPosition, point) {
                      setState(() {
                        _selectedMarker = _makeSelectionMarker(point);
                        _currentCenter = point;
                      });
                      widget.onLocationSelected!(point);
                    },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.sharetrip_student_driver',
                maxZoom: 19,
              ),
              if (_userMarker != null || _selectedMarker != null || _driverMarker != null)
                MarkerLayer(markers: [
                  if (_userMarker != null) _userMarker!,
                  if (_selectedMarker != null) _selectedMarker!,
                  if (_driverMarker != null) _driverMarker!,
                ]),
            ],
          ),

          // Zoom Controls
          Positioned(
            top: 12, left: 12,
            child: Column(
              children: [
                _buildMapButton(Icons.add, () {
                  _mapController.move(_mapController.camera.center, _mapController.camera.zoom + 1);
                }),
                const SizedBox(height: 4),
                _buildMapButton(Icons.remove, () {
                  _mapController.move(_mapController.camera.center, _mapController.camera.zoom - 1);
                }),
              ],
            ),
          ),

          // Re-center Button
          Positioned(
            top: 12, right: 12,
            child: _buildMapButton(Icons.my_location, () => _getUserLocation()),
          ),

          // Loading
          if (_isLoading)
            const Center(child: CircularProgressIndicator(color: AppColors.primaryPurple)),

          // Attribution
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              color: Colors.white.withOpacity(0.85),
              child: const Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 9, color: AppColors.textGrey),
                textAlign: TextAlign.right,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Marker _makeDriverMarker(LatLng point) {
    return Marker(
      point: point,
      width: 44,
      height: 44,
      child: const Icon(Icons.directions_car_filled, color: Color(0xFF1B8A5A), size: 38),
    );
  }

  Marker _makeSelectionMarker(LatLng point) {
    return Marker(
      point: point,
      width: 42,
      height: 42,
      child: const Icon(Icons.location_pin, color: Colors.red, size: 40),
    );
  }

  Widget _buildMapButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Icon(icon, color: Colors.black87, size: 20),
      ),
    );
  }
}