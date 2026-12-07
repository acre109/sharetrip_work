import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../widgets/custom_textfield.dart';
import '../widgets/live_map_view.dart'; // IMPORT PARA SA TOTOONG MAPA

class StudentEditProfileScreen extends StatefulWidget {
  const StudentEditProfileScreen({super.key});

  @override
  State<StudentEditProfileScreen> createState() => _StudentEditProfileScreenState();
}

class _StudentEditProfileScreenState extends State<StudentEditProfileScreen> {
  // Controllers
  final TextEditingController _nameController = TextEditingController(text: 'Andrea Jimenez');
  final TextEditingController _courseController = TextEditingController(text: 'BS Information Technology');
  final TextEditingController _yearController = TextEditingController(text: '3rd Year');
  final TextEditingController _emailController = TextEditingController(text: 'a.jimenez@cmdi.edu.ph');
  final TextEditingController _contactController = TextEditingController(text: '09171234567');
  final TextEditingController _pickupController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _courseController.dispose();
    _yearController.dispose();
    _emailController.dispose();
    _contactController.dispose();
    _pickupController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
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
                    'Edit Profile',
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Update your personal information',
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ==========================================
            // PROFILE PHOTO & CHANGE PHOTO
            // ==========================================
            Center(
              child: Column(
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF0F1FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person_outline, color: AppColors.primaryPurple, size: 50),
                  ),
                  TextButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Image picker coming soon!')),
                      );
                    },
                    child: const Text(
                      'Change Photo',
                      style: TextStyle(color: AppColors.primaryPurple, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),

            // ==========================================
            // FORM FIELDS
            // ==========================================
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Full Name'),
                  CustomTextField(
                    hint: 'Enter full name',
                    icon: Icons.person_outline,
                    controller: _nameController,
                  ),
                  const SizedBox(height: 16),

                  _buildLabel('Course'),
                  CustomTextField(
                    hint: 'Enter course',
                    icon: Icons.school_outlined,
                    controller: _courseController,
                  ),
                  const SizedBox(height: 16),

                  _buildLabel('Year Level'),
                  CustomTextField(
                    hint: 'Enter year level',
                    icon: Icons.calendar_today_outlined,
                    controller: _yearController,
                  ),
                  const SizedBox(height: 16),

                  _buildLabel('Email Address'),
                  CustomTextField(
                    hint: 'Enter email',
                    icon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    controller: _emailController,
                  ),
                  const SizedBox(height: 16),

                  _buildLabel('Contact Number'),
                  CustomTextField(
                    hint: 'Enter contact number',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    controller: _contactController,
                  ),
                  const SizedBox(height: 16),

                  _buildLabel('Saved pickup address'),
                  CustomTextField(
                    hint: 'Set pickup address',
                    icon: Icons.location_on_outlined,
                    controller: _pickupController,
                  ),
                  const SizedBox(height: 16),

                  // ==========================================
                  // TOTOONG MAPA
                  // ==========================================
                  const LiveMapView(height: 180),
                  const SizedBox(height: 30),

                  // ==========================================
                  // ACTION BUTTONS
                  // ==========================================
                  Row(
                    children: [
                      // CANCEL BUTTON
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryPurple,
                              side: BorderSide(color: AppColors.primaryPurple.withOpacity(0.5)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Cancel', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // SAVE BUTTON
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: ElevatedButton(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Profile updated successfully!')),
                              );
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPurple,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Save Changes', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper Widgets
  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.textGrey, fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }
}