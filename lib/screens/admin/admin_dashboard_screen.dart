import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../services/sharetrip_service.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  @override
  void initState() { super.initState(); _tabs = TabController(length: 3, vsync: this); }
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bgLight,
    appBar: AppBar(
      title: const Text('ShareTrip Admin'),
      backgroundColor: AppColors.headerNavy,
      foregroundColor: Colors.white,
      actions: [IconButton(onPressed: () async { await Supabase.instance.client.auth.signOut(); if (context.mounted) Navigator.popUntil(context, (route) => route.isFirst); }, icon: const Icon(Icons.logout))],
      bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'Tariffs'), Tab(text: 'Drivers'), Tab(text: 'Analytics')]),
    ),
    body: TabBarView(controller: _tabs, children: const [_TariffTab(), _DriversTab(), _AnalyticsTab()]),
  );

}

class _TariffTab extends StatefulWidget {
  const _TariffTab();
  @override
  State<_TariffTab> createState() => _TariffTabState();
}

class _TariffTabState extends State<_TariffTab> {
  final _service = ShareTripService.instance;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _tariffs = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try { _tariffs = await _service.getTariffs(); }
    catch (e) { _error = e.toString(); }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _editTariff(String vehicle, Map<String, dynamic>? existing) async {
    final base = TextEditingController(text: existing?['base_fare']?.toString() ?? '');
    final included = TextEditingController(text: existing?['included_km']?.toString() ?? '0');
    final rate = TextEditingController(text: existing?['per_km_rate']?.toString() ?? '');
    final extra = TextEditingController(text: existing?['extra_passenger_fee']?.toString() ?? '0');
    final efficiency = TextEditingController(text: existing?['fuel_efficiency_km_per_liter']?.toString() ?? '0');
    final fuelPrice = TextEditingController(text: existing?['fuel_price_per_liter']?.toString() ?? '0');
    bool active = existing?['is_active'] == true;
    final save = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: Text('$vehicle tariff'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        _numberField(base, 'Base fare'), _numberField(included, 'Included distance (km)'),
        _numberField(rate, 'Rate per additional km'), _numberField(extra, 'Extra passenger fee'),
        const Divider(),
        _numberField(efficiency, 'Vehicle efficiency (km per liter)'),
        _numberField(fuelPrice, 'Fuel price per liter'),
        SwitchListTile(title: const Text('Tariff active'), value: active, onChanged: (v) => setDialogState(() => active = v)),
        const Text('Enter only values approved by the study. Activating a tariff makes it available for bookings.', style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save'))],
    )));
    if (save == true) {
      final values = [base, included, rate, extra, efficiency, fuelPrice].map((c) => double.tryParse(c.text.trim())).toList();
      if (values.any((v) => v == null || v < 0) || values[0] == 0 || values[2] == 0) {
        _showError('Enter valid non-negative amounts. Base fare and per-kilometer rate must be greater than zero.');
      } else {
        try {
          await _service.saveTariff(vehicleType: vehicle, baseFare: values[0]!, includedKm: values[1]!, perKmRate: values[2]!, extraPassengerFee: values[3]!, fuelEfficiencyKmPerLiter: values[4]!, fuelPricePerLiter: values[5]!, active: active);
          await _load();
        } catch (e) { _showError(e.toString()); }
      }
    }
    for (final controller in [base, included, rate, extra, efficiency, fuelPrice]) { controller.dispose(); }
  }

  void _showError(String text) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: Colors.red)); }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    final vehicles = ['Motorcycle', 'Tricycle', 'Shuttle'];
    return RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Approved fare configuration', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      const Text('Drivers and students cannot change fares. The system calculates the amount from these admin-managed rules.', style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
      const SizedBox(height: 14),
      for (final vehicle in vehicles) ...[
        Builder(builder: (context) {
          Map<String, dynamic>? existing;
          for (final tariff in _tariffs) {
            if (tariff['vehicle_type'] == vehicle) existing = tariff;
          }
          return Card(child: ListTile(
            title: Text(vehicle, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(existing == null ? 'Not configured' : 'Base ₱${existing['base_fare']} · ₱${existing['per_km_rate']}/km · ${existing['is_active'] == true ? 'Active' : 'Inactive'}'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => _editTariff(vehicle, existing),
          ));
        }),
      ],
    ]));
  }
}

Widget _numberField(TextEditingController controller, String label) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: TextField(controller: controller, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())),
);

class _DriversTab extends StatefulWidget {
  const _DriversTab();
  @override
  State<_DriversTab> createState() => _DriversTabState();
}

class _DriversTabState extends State<_DriversTab> {
  final _service = ShareTripService.instance;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _drivers = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try { _drivers = await _service.getDriversForAdmin(); }
    catch (e) { _error = e.toString(); }
    if (mounted) setState(() => _loading = false);
  }
  Future<void> _verify(String id, bool value) async {
    try { await _service.setDriverVerified(id, value); await _load(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }
  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    if (_drivers.isEmpty) return const Center(child: Text('No driver accounts yet.'));
    return RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.all(16), itemCount: _drivers.length, itemBuilder: (context, index) {
      final driver = _drivers[index];
      final verified = driver['is_verified'] == true;
      return Card(child: ListTile(
        title: Text(driver['full_name']?.toString() ?? 'Driver'),
        subtitle: Text('${driver['vehicle_type'] ?? ''} · ${driver['make_model'] ?? ''} · ${driver['plate_number'] ?? ''}\nCapacity: ${driver['vehicle_capacity'] ?? 1}'),
        isThreeLine: true,
        trailing: TextButton(onPressed: () => _verify(driver['id'].toString(), !verified), child: Text(verified ? 'Revoke' : 'Verify')),
      ));
    }));
  }
}

class _AnalyticsTab extends StatefulWidget {
  const _AnalyticsTab();
  @override
  State<_AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<_AnalyticsTab> {
  final _service = ShareTripService.instance;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  DateTime? _startDate;
  DateTime? _endDate;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try { _rows = await _service.getCourseAnalytics(startDate: _startDate, endDate: _endDate); }
    catch (e) { _error = e.toString(); }
    if (mounted) setState(() => _loading = false);
  }
  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    final total = _rows.fold<int>(0, (sum, row) => sum + ((row['total_bookings'] as num?)?.toInt() ?? 0));
    return RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Usage by academic program', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      const Text('Booking counts are grouped using the course saved in each student profile.', style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () async { final date = await showDatePicker(context: context, initialDate: _startDate ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now()); if (date != null) { setState(() { _startDate = date; if (_endDate != null && date.isAfter(_endDate!)) _endDate = null; }); _load(); } }, icon: const Icon(Icons.calendar_today, size: 15), label: Text(_startDate == null ? 'Start date' : 'From ${_startDate!.year}-${_startDate!.month}-${_startDate!.day}')),
        OutlinedButton.icon(onPressed: () async { final date = await showDatePicker(context: context, initialDate: _endDate ?? DateTime.now(), firstDate: _startDate ?? DateTime(2020), lastDate: DateTime.now()); if (date != null) { setState(() => _endDate = date); _load(); } }, icon: const Icon(Icons.event, size: 15), label: Text(_endDate == null ? 'End date' : 'To ${_endDate!.year}-${_endDate!.month}-${_endDate!.day}')),
        TextButton(onPressed: () { setState(() { _startDate = null; _endDate = null; }); _load(); }, child: const Text('All time')),
      ]),
      const SizedBox(height: 14),
      for (final row in _rows)
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(row['course']?.toString() ?? 'Unspecified', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(spacing: 14, runSpacing: 8, children: [
            _metric('Bookings', row['total_bookings']),
            _metric('Completed', row['completed_rides']),
            _metric('Cancelled', row['cancelled_rides']),
            _metric('Students', row['active_students']),
          ]),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: total == 0 ? 0 : ((row['total_bookings'] as num?)?.toDouble() ?? 0) / total),
          const SizedBox(height: 4),
          Text('${total == 0 ? 0 : (((row['total_bookings'] as num?)?.toDouble() ?? 0) / total * 100).toStringAsFixed(1)}% of bookings', style: const TextStyle(color: AppColors.textGrey, fontSize: 10)),
        ]))),
    ]));
  }
  Widget _metric(String label, dynamic value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: AppColors.textGrey, fontSize: 10)), Text('${value ?? 0}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))]);
}
