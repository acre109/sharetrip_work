import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/app_colors.dart';

class DriverSafetyScreen extends StatefulWidget {
  const DriverSafetyScreen({super.key});
  @override State<DriverSafetyScreen> createState() => _DriverSafetyScreenState();
}
class _DriverSafetyScreenState extends State<DriverSafetyScreen> {
  final _contact = TextEditingController();
  bool _loading = true;
  @override void initState() { super.initState(); _load(); }
  @override void dispose() { _contact.dispose(); super.dispose(); }
  Future<void> _load() async { final p = await SharedPreferences.getInstance(); _contact.text = p.getString('driver_emergency_contact') ?? ''; if (mounted) setState(() => _loading = false); }
  Future<void> _save() async { final value = _contact.text.trim(); if (value.isEmpty) return; final p = await SharedPreferences.getInstance(); await p.setString('driver_emergency_contact', value); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Emergency contact saved on this device.'))); }
  Future<void> _sos() async {
    final contact = _contact.text.trim();
    if (contact.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add an emergency contact first.'))); return; }
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) throw Exception('Location permission is needed to include your coordinates.');
      final p = await Geolocator.getCurrentPosition();
      final body = Uri.encodeComponent('SHARETRIP DRIVER SOS: I need assistance. My location: https://maps.google.com/?q=${p.latitude},${p.longitude}');
      final uri = Uri.parse('sms:$contact?body=$body');
      if (!await launchUrl(uri)) throw Exception('Could not open the SMS application.');
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')))); }
  }
  Future<void> _call911() async { final uri = Uri(scheme: 'tel', path: '911'); if (!await launchUrl(uri) && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open the phone application.'))); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Driver Safety')), body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(20), children: [
    const Icon(Icons.shield_outlined, size: 54, color: AppColors.primaryPurple), const SizedBox(height: 12),
    const Text('Emergency contact', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), const SizedBox(height: 6),
    const Text('Save a trusted contact. This is stored on this device until backend account settings are added.'), const SizedBox(height: 12),
    TextField(controller: _contact, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contact number', border: OutlineInputBorder())), const SizedBox(height: 10),
    OutlinedButton.icon(onPressed: _save, icon: const Icon(Icons.save_outlined), label: const Text('Save contact')),
    const SizedBox(height: 24),
    FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.red, padding: const EdgeInsets.all(16)), onPressed: _sos, icon: const Icon(Icons.sos), label: const Text('SEND SOS MESSAGE')),
    const SizedBox(height: 8), const Text('SOS opens your SMS app with your current coordinates. Review and press Send yourself; ShareTrip does not silently send messages.', style: TextStyle(fontSize: 12, color: Colors.black54)),
    const SizedBox(height: 18), OutlinedButton.icon(onPressed: _call911, icon: const Icon(Icons.call), label: const Text('Call emergency services (911)')),
    const SizedBox(height: 24), ListTile(leading: const Icon(Icons.report_problem_outlined, color: Colors.deepOrange), title: const Text('Report a safety incident'), subtitle: const Text('Open the incident report form'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SafetyReportScreen()))),
  ]));
}

class SafetyReportScreen extends StatefulWidget {
  const SafetyReportScreen({super.key});
  @override State<SafetyReportScreen> createState() => _SafetyReportScreenState();
}
class _SafetyReportScreenState extends State<SafetyReportScreen> {
  final _details = TextEditingController(); String _type = 'Unsafe driving';
  @override void dispose() { _details.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Safety Incident Report')), body: ListView(padding: const EdgeInsets.all(20), children: [
    const Text('Describe the incident', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), const SizedBox(height: 12),
    DropdownButtonFormField<String>(value: _type, decoration: const InputDecoration(labelText: 'Incident type', border: OutlineInputBorder()), items: const ['Unsafe driving','Harassment or misconduct','Accident or injury','Suspicious activity','Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) { if (v != null) setState(() => _type = v); }),
    const SizedBox(height: 12), TextField(controller: _details, minLines: 5, maxLines: 8, decoration: const InputDecoration(labelText: 'What happened?', alignLabelWithHint: true, border: OutlineInputBorder())), const SizedBox(height: 12),
    const Text('Incident reports are not submitted yet. The reporting screen is restored; we will connect secure submission and admin review after the feature restoration phase.', style: TextStyle(color: Colors.deepOrange, fontSize: 12)),
    const SizedBox(height: 12), FilledButton(onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reporting submission will be enabled after backend integration.'))), child: const Text('Submit report (backend pending)')),
  ]));
}
