import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Account-owned emergency contacts stored in Supabase, not on one device.
class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() => _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _contacts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      setState(() { _loading = false; _error = 'Please sign in first.'; });
      return;
    }
    try {
      final rows = await _client.from('emergency_contacts').select()
          .eq('user_id', user.id).order('is_primary', ascending: false)
          .order('created_at');
      if (!mounted) return;
      setState(() { _contacts = List<Map<String, dynamic>>.from(rows); _error = null; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = 'Could not load emergency contacts: $e'; _loading = false; });
    }
  }

  Future<void> _edit([Map<String, dynamic>? existing]) async {
    final name = TextEditingController(text: existing?['contact_name']?.toString() ?? '');
    final relationship = TextEditingController(text: existing?['relationship']?.toString() ?? '');
    final phone = TextEditingController(text: existing?['phone_number']?.toString() ?? '');
    bool primary = existing?['is_primary'] == true || _contacts.isEmpty;
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(existing == null ? 'Add emergency contact' : 'Edit emergency contact'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Contact name')),
          TextField(controller: relationship, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Relationship (optional)')),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Primary contact'), value: primary, onChanged: (v) => setDialogState(() => primary = v)),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save'))],
      ),
    ));
    if (saved != true) { name.dispose(); relationship.dispose(); phone.dispose(); return; }
    final user = _client.auth.currentUser;
    if (user == null) return;
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
      _message('Enter a contact name and phone number.');
      name.dispose(); relationship.dispose(); phone.dispose(); return;
    }
    try {
      if (primary) {
        await _client.from('emergency_contacts').update({'is_primary': false}).eq('user_id', user.id);
      }
      final values = {
        'user_id': user.id,
        'contact_name': name.text.trim(),
        'relationship': relationship.text.trim().isEmpty ? null : relationship.text.trim(),
        'phone_number': phone.text.trim(),
        'is_primary': primary,
      };
      if (existing == null) {
        await _client.from('emergency_contacts').insert(values);
      } else {
        await _client.from('emergency_contacts').update(values).eq('id', existing['id']).eq('user_id', user.id);
      }
      await _load();
    } catch (e) { _message('Could not save contact: $e'); }
    name.dispose(); relationship.dispose(); phone.dispose();
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    try {
      await _client.from('emergency_contacts').delete().eq('id', item['id']).eq('user_id', _client.auth.currentUser!.id);
      await _load();
    } catch (e) { _message('Could not delete contact: $e'); }
  }

  void _message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Emergency Contacts')),
    floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('Add contact')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : _error != null
      ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
      : _contacts.isEmpty ? const Center(child: Text('No emergency contacts saved yet.'))
      : RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.all(16), itemCount: _contacts.length, itemBuilder: (context, index) {
          final item = _contacts[index];
          return Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.contact_phone_outlined)),
            title: Text(item['contact_name']?.toString() ?? 'Contact'),
            subtitle: Text('${item['phone_number'] ?? ''}${(item['relationship'] ?? '').toString().isEmpty ? '' : ' · ${item['relationship']}'}${item['is_primary'] == true ? ' · Primary' : ''}'),
            trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') _edit(item); if (v == 'delete') _delete(item); }, itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'delete', child: Text('Delete'))]),
          ));
        })),
  );
}

/// Submits incident reports to the authenticated user's own report record.
class IncidentReportScreen extends StatefulWidget {
  const IncidentReportScreen({super.key});
  @override
  State<IncidentReportScreen> createState() => _IncidentReportScreenState();
}

class _IncidentReportScreenState extends State<IncidentReportScreen> {
  final _client = Supabase.instance.client;
  final _details = TextEditingController();
  String _type = 'safety_concern';
  bool _submitting = false;

  @override
  void dispose() { _details.dispose(); super.dispose(); }

  Future<void> _submit() async {
    final user = _client.auth.currentUser;
    final description = _details.text.trim();
    if (user == null) { _message('Please sign in before submitting a report.'); return; }
    if (description.length < 5) { _message('Please provide at least five characters describing the incident.'); return; }
    setState(() => _submitting = true);
    try {
      await _client.from('incident_reports').insert({
        'reporter_id': user.id,
        'incident_type': _type,
        'description': description,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your incident report has been submitted.')));
      Navigator.pop(context);
    } catch (e) {
      _message('Could not submit report: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Safety Incident Report')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Describe the incident', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(value: _type, decoration: const InputDecoration(labelText: 'Incident type', border: OutlineInputBorder()),
        items: const [DropdownMenuItem(value: 'accident', child: Text('Accident or injury')), DropdownMenuItem(value: 'harassment', child: Text('Harassment or misconduct')), DropdownMenuItem(value: 'safety_concern', child: Text('Unsafe or suspicious activity')), DropdownMenuItem(value: 'vehicle_issue', child: Text('Vehicle issue')), DropdownMenuItem(value: 'other', child: Text('Other'))],
        onChanged: (v) { if (v != null) setState(() => _type = v); }),
      const SizedBox(height: 12),
      TextField(controller: _details, minLines: 5, maxLines: 8, maxLength: 5000, decoration: const InputDecoration(labelText: 'What happened?', alignLabelWithHint: true, border: OutlineInputBorder())),
      const SizedBox(height: 8),
      const Text('Reports are visible to you and authorized ShareTrip administrators. For immediate danger, contact emergency services directly.', style: TextStyle(fontSize: 12, color: Colors.black54)),
      const SizedBox(height: 16),
      FilledButton(onPressed: _submitting ? null : _submit, child: _submitting ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Submit report')),
    ]),
  );
}
