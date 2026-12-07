import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/cmdi_courses.dart';
import '../widgets/custom_textfield.dart';
import '../widgets/live_map_view.dart'; // IMPORT PARA SA TOTOONG MAPA

class StudentEditProfileScreen extends StatefulWidget {
  const StudentEditProfileScreen({super.key});

  @override
  State<StudentEditProfileScreen> createState() => _StudentEditProfileScreenState();
}

class _StudentEditProfileScreenState extends State<StudentEditProfileScreen> {
  // Controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _courseController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _pickupController = TextEditingController();

  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) { if (mounted) setState(() => _loading = false); return; }
    try {
      final row = await client.from('profiles').select('full_name, contact_number, course, year_level, home_pickup_address').eq('id', user.id).maybeSingle();
      if (row != null && mounted) {
        _nameController.text = row['full_name']?.toString() ?? '';
        _contactController.text = row['contact_number']?.toString() ?? '';
        _courseController.text = row['course']?.toString() ?? '';
        _yearController.text = row['year_level']?.toString() ?? '';
        _pickupController.text = row['home_pickup_address']?.toString() ?? '';
        _emailController.text = user.email ?? '';
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not load your profile.')));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _saveProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    if (_nameController.text.trim().isEmpty || !CmdiCourses.all.contains(_courseController.text)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter your name and select a valid CMDI course.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.from('profiles').update({
        'full_name': _nameController.text.trim(),
        'contact_number': _contactController.text.trim(),
        'course': _courseController.text,
        'year_level': _yearController.text.trim(),
        'home_pickup_address': _pickupController.text.trim(),
      }).eq('id', user.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated successfully.')));
        Navigator.pop(context, true);
      }
    } on PostgrestException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save profile: ${e.message}')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save profile. Check your connection.')));
    } finally { if (mounted) setState(() => _saving = false); }
  }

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
      body: _loading ? const Center(child: CircularProgressIndicator()) : SingleChildScrollView(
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
                  DropdownButtonFormField<String>(
                    value: CmdiCourses.all.contains(_courseController.text) ? _courseController.text : null,
                    decoration: const InputDecoration(
                      hintText: 'Select your CMDI course',
                      prefixIcon: Icon(Icons.school_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: CmdiCourses.all.map((course) => DropdownMenuItem(value: course, child: Text(course))).toList(),
                    onChanged: (value) => _courseController.text = value ?? '',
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
                    enabled: false,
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
                            onPressed: _saving ? null : _saveProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPurple,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save Changes', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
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