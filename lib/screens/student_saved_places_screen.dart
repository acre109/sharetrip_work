import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class StudentSavedPlacesScreen extends StatefulWidget {
  const StudentSavedPlacesScreen({super.key});

  @override
  State<StudentSavedPlacesScreen> createState() => _StudentSavedPlacesScreenState();
}

class _StudentSavedPlacesScreenState extends State<StudentSavedPlacesScreen> {
  // Sample data ng Saved Places
  List<Map<String, String>> _savedPlaces = [
    {'id': '1', 'label': 'Home', 'address': 'Bitin, Bay'},
    {'id': '2', 'label': 'School', 'address': 'CMDI Main Campus'},
    {'id': '3', 'label': 'Tranca Terminal', 'address': 'Tranca, Bay'},
  ];

  void _deletePlace(String id) {
    setState(() {
      _savedPlaces.removeWhere((place) => place['id'] == id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Place removed')),
    );
  }

  void _addPlace() {
    // Simpleng dialog para mag-add ng place
    final TextEditingController labelController = TextEditingController();
    final TextEditingController addressController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add New Place'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelController,
                decoration: const InputDecoration(labelText: 'Label (e.g. Home, Gym)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addressController,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (labelController.text.isNotEmpty && addressController.text.isNotEmpty) {
                  setState(() {
                    _savedPlaces.add({
                      'id': DateTime.now().toString(),
                      'label': labelController.text,
                      'address': addressController.text,
                    });
                  });
                  Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryPurple),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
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
            child: ListView.separated(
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
                              place['label']!,
                              style: const TextStyle(color: AppColors.textDark, fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              place['address']!,
                              style: const TextStyle(color: AppColors.textGrey, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      
                      // Edit Button
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, color: AppColors.primaryPurple, size: 20),
                        onPressed: () {
                          // TODO: Edit logic
                        },
                      ),
                      
                      // Delete Button
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red, size: 20),
                        onPressed: () => _deletePlace(place['id']!),
                      ),
                    ],
                  ),
                );
              },
            ),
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