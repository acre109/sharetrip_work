import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/app_colors.dart';
import '../safety_management_screen.dart';

class DriverSafetyScreen extends StatefulWidget {
  const DriverSafetyScreen({super.key});
  @override
  State<DriverSafetyScreen> createState() => _DriverSafetyScreenState();
}

class _DriverSafetyScreenState extends State<DriverSafetyScreen> {
  bool _loading = true;
  Map<String, dynamic>? _primaryContact;

  @override
  void initState() { super.initState(); _loadContact(); }

  Future<void> _loadContact() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        final row = await Supabase.instance.client.from('emergency_contacts').select()
            .eq('user_id', user.id).order('is_primary', ascending: false).order('created_at').limit(1).maybeSingle();
        if (mounted) setState(() => _primaryContact = row);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not load your emergency contact.')));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _sos() async {
    await _loadContact();
    final contact = _primaryContact?['phone_number']?.toString() ?? '';
    if (contact.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add an emergency contact first.')));
      return;
    }
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) throw Exception('Location permission is needed to include your coordinates.');
      final position = await Geolocator.getCurrentPosition();
      final body = Uri.encodeComponent('SHARETRIP DRIVER SOS: I need assistance. My location: https://maps.google.com/?q=${position.latitude},${position.longitude}');
      final uri = Uri.parse('sms:$contact?body=$body');
      if (!await launchUrl(uri)) throw Exception('Could not open the SMS application.');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _call911() async {
    final uri = Uri(scheme: 'tel', path: '911');
    if (!await launchUrl(uri) && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open the phone application.')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Driver Safety')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(20), children: [
      const Icon(Icons.shield_outlined, size: 54, color: AppColors.primaryPurple),
      const SizedBox(height: 12),
      const Text('Emergency contact', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 6),
      Text(_primaryContact == null ? 'No emergency contact saved.' : '${_primaryContact!['contact_name']} · ${_primaryContact!['phone_number']}'),
      const SizedBox(height: 10),
      OutlinedButton.icon(onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencyContactsScreen())); await _loadContact(); }, icon: const Icon(Icons.contacts_outlined), label: const Text('Manage emergency contacts')),
      const SizedBox(height: 24),
      FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.red, padding: const EdgeInsets.all(16)), onPressed: _sos, icon: const Icon(Icons.sos), label: const Text('OPEN SOS MESSAGE')),
      const SizedBox(height: 8),
      const Text('SOS opens your SMS app with your current coordinates. Review and press Send yourself; ShareTrip does not silently send messages.', style: TextStyle(fontSize: 12, color: Colors.black54)),
      const SizedBox(height: 18),
      OutlinedButton.icon(onPressed: _call911, icon: const Icon(Icons.call), label: const Text('Call emergency services (911)')),
      const SizedBox(height: 24),
      ListTile(leading: const Icon(Icons.report_problem_outlined, color: Colors.deepOrange), title: const Text('Report a safety incident'), subtitle: const Text('Submit a report to ShareTrip administrators'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IncidentReportScreen()))),
    ]),
  );
}
