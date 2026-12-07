import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../services/sharetrip_service.dart';

/// This screen replaces the old driver-entered fare / ride-posting form.
/// Vehicle capacity is used by automatic dispatch; fares are admin-controlled.
class DriverPostRideScreen extends StatefulWidget {
  const DriverPostRideScreen({super.key});

  @override
  State<DriverPostRideScreen> createState() => _DriverPostRideScreenState();
}

class _DriverPostRideScreenState extends State<DriverPostRideScreen> {
  final _service = ShareTripService.instance;
  final _capacity = TextEditingController();
  final _plate = TextEditingController();
  final _model = TextEditingController();
  final _color = TextEditingController();
  final _vehicles = ['Motorcycle', 'Tricycle', 'Shuttle'];
  String _vehicleType = 'Motorcycle';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() { super.initState(); _loadProfile(); }
  @override
  void dispose() { _capacity.dispose(); _plate.dispose(); _model.dispose(); _color.dispose(); super.dispose(); }

  Future<void> _loadProfile() async {
    try {
      final profile = await _service.getMyProfile();
      if (!mounted) return;
      if (profile != null) {
        _vehicleType = _vehicles.contains(profile['vehicle_type']) ? profile['vehicle_type'] : 'Motorcycle';
        _capacity.text = profile['vehicle_capacity']?.toString() ?? '1';
        _plate.text = profile['plate_number']?.toString() ?? '';
        _model.text = profile['make_model']?.toString() ?? '';
        _color.text = profile['vehicle_color']?.toString() ?? '';
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load vehicle details: $e')));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final capacity = int.tryParse(_capacity.text.trim());
    if (capacity == null || capacity < 1 || capacity > 10 || _plate.text.trim().isEmpty || _model.text.trim().isEmpty || _color.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Complete all vehicle fields. Capacity must be from 1 to 10.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.updateDriverVehicle(vehicleType: _vehicleType, capacity: capacity, plateNumber: _plate.text.trim(), makeModel: _model.text.trim(), vehicleColor: _color.text.trim());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vehicle details updated.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return SingleChildScrollView(padding: const EdgeInsets.all(22), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Vehicle & Capacity', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textDark)),
      const SizedBox(height: 6),
      const Text('Keep your vehicle information current. ShareTrip uses vehicle type, capacity, and your live location to determine which requests you can receive.', style: TextStyle(color: AppColors.textGrey, fontSize: 12, height: 1.5)),
      const SizedBox(height: 24),
      _label('VEHICLE TYPE'),
      DropdownButtonFormField<String>(value: _vehicleType, items: _vehicles.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => _vehicleType = v ?? _vehicleType), decoration: _decoration()),
      const SizedBox(height: 16),
      _label('PASSENGER CAPACITY'),
      TextField(controller: _capacity, keyboardType: TextInputType.number, decoration: _decoration(hint: 'Including the student booking passenger count')),
      const SizedBox(height: 16),
      _label('PLATE NUMBER'),
      TextField(controller: _plate, decoration: _decoration()),
      const SizedBox(height: 16),
      _label('MAKE / MODEL'),
      TextField(controller: _model, decoration: _decoration()),
      const SizedBox(height: 16),
      _label('COLOR'),
      TextField(controller: _color, decoration: _decoration()),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, height: 52, child: ElevatedButton(onPressed: _saving ? null : _save, style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryPurple, foregroundColor: Colors.white), child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Vehicle Details'))),
      const SizedBox(height: 14),
      const Text('Fare is set by the administrator and calculated automatically. Drivers cannot enter or edit ride prices.', style: TextStyle(color: AppColors.textGrey, fontSize: 11)),
    ]));
  }

  Widget _label(String value) => Padding(padding: const EdgeInsets.only(bottom: 7), child: Text(value, style: const TextStyle(color: AppColors.textGrey, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8)));
  InputDecoration _decoration({String? hint}) => InputDecoration(hintText: hint, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.inputBorder)));
}
