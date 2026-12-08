import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StudentSavedPlacesScreen extends StatefulWidget {
  const StudentSavedPlacesScreen({super.key});

  @override
  State<StudentSavedPlacesScreen> createState() => _StudentSavedPlacesScreenState();
}

class _StudentSavedPlacesScreenState extends State<StudentSavedPlacesScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _savedPlaces = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _loadPlaces(); }

  Future<void> _loadPlaces() async {
    final user = _client.auth.currentUser;
    if (user == null) { setState(() { _loading = false; _error = 'Please sign in to view saved places.'; }); return; }
    try {
      final rows = await _client.from('saved_places').select().eq('user_id', user.id).order('created_at');
      if (mounted) setState(() { _savedPlaces = List<Map<String, dynamic>>.from(rows); _loading = false; _error = null; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'Could not load saved places: $e'; });
    }
  }

  Future<void> _deletePlace(String id) async {
    try {
      await _client.from('saved_places').delete().eq('id', id).eq('user_id', _client.auth.currentUser!.id);
      await _loadPlaces();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Place removed')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not remove place: $e')));
    }
  }

  Future<void> _editPlace(Map<String, dynamic> place) async {
    final label = TextEditingController(text: place['label']?.toString() ?? '');
    final address = TextEditingController(text: place['address']?.toString() ?? '');
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Edit saved place'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: label, decoration: const InputDecoration(labelText: 'Label')),
        TextField(controller: address, decoration: const InputDecoration(labelText: 'Address')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save'))],
    ));
    if (saved == true && label.text.trim().isNotEmpty && address.text.trim().isNotEmpty) {
      try {
        await _client.from('saved_places').update({'label': label.text.trim(), 'address': address.text.trim()})
            .eq('id', place['id']).eq('user_id', _client.auth.currentUser!.id);
        await _loadPlaces();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update place: $e')));
      }
    }
    label.dispose();
    address.dispose();
  }

  Future<void> _addPlace() async {
    final labelController = TextEditingController();
    final addressController = TextEditingController();
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Add New Place'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: labelController, decoration: const InputDecoration(labelText: 'Label (e.g. Home, School)')),
        const SizedBox(height: 10),
        TextField(controller: addressController, decoration: const InputDecoration(labelText: 'Address')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Add'))],
    ));
    if (saved == true) {
      final user = _client.auth.currentUser;
      if (user == null || labelController.text.trim().isEmpty || addressController.text.trim().isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter both a label and address.')));
      } else {
        try {
          await _client.from('saved_places').insert({'user_id': user.id, 'label': labelController.text.trim(), 'address': addressController.text.trim()});
          await _loadPlaces();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save place: $e')));
        }
      }
    }
    labelController.dispose();
    addressController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: Column(
        children: [
          // ==========================================
          // HEADER
          // ==========================================
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 24),
            decoration: const BoxDecoration(
              color: AppColors.headerNavy,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Saved Places',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Quick access to frequent destinations',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ==========================================
          // LIST OF SAVED PLACES
          // ==========================================
          Expanded(
            child: _loading ? const Center(child: CircularProgressIndicator()) : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
              : _savedPlaces.isEmpty ? const Center(child: Text('No saved places yet.'))
              : RefreshIndicator(onRefresh: _loadPlaces, child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: _savedPlaces.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final place = _savedPlaces[index];
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Location Icon
                      const Icon(Icons.location_on_outlined, color: AppColors.primaryPurple, size: 24),
                      const SizedBox(width: 12),
                      
                      // Texts
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              place['label']?.toString() ?? 'Place',
                              style: const TextStyle(color: AppColors.textDark, fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              place['address']?.toString() ?? '',
                              style: const TextStyle(color: AppColors.textGrey, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      
                      // Edit Button
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, color: AppColors.primaryPurple, size: 20),
                        onPressed: () => _editPlace(place),
                      ),
                      
                      // Delete Button
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red, size: 20),
                        onPressed: () => _deletePlace(place['id'].toString()),
                      ),
                    ],
                  ),
                );
              },
            )),
          ),

          // ==========================================
          // ADD PLACE BUTTON
          // ==========================================
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _addPlace,
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text('Add place', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPurple,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}