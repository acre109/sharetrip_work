import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../widgets/custom_textfield.dart';
import 'driver_password_screen.dart';

class DriverVehicleScreen extends StatefulWidget {
  final String name;
  final String email;
  final String contact;
  final String course;
  final String licenseNumber;

  const DriverVehicleScreen({
    super.key,
    required this.name,
    required this.email,
    required this.contact,
    required this.course,
    required this.licenseNumber,
  });

  @override
  State<DriverVehicleScreen> createState() => _DriverVehicleScreenState();
}

class _DriverVehicleScreenState extends State<DriverVehicleScreen> {
  String? _selectedVehicleType;
  final List<String> _vehicleTypes = [
    'Motorcycle',
    'Tricycle',
    'Shuttle',
  ];

  // Controllers
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _makeModelController = TextEditingController();
  final TextEditingController _seatsController = TextEditingController();
  final TextEditingController _colorController = TextEditingController();

  @override
  void dispose() {
    _plateController.dispose();
    _makeModelController.dispose();
    _seatsController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  void _continueToPassword() {
    if (_selectedVehicleType == null ||
        _plateController.text.trim().isEmpty ||
        _makeModelController.text.trim().isEmpty ||
        _seatsController.text.trim().isEmpty ||
        _colorController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all vehicle details.')),
      );
      return;
    }

    final capacity = int.tryParse(_seatsController.text.trim());
    if (capacity == null || capacity < 1 || capacity > 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vehicle capacity must be between 1 and 10.')),
      );
      return;
    }

    Navigator.push(context, MaterialPageRoute(builder: (_) => DriverPasswordScreen(
      name: widget.name,
      email: widget.email,
      contact: widget.contact,
      course: widget.course,
      licenseNumber: widget.licenseNumber,
      vehicleType: _selectedVehicleType!,
      vehicleCapacity: capacity,
      plateNumber: _plateController.text.trim(),
      makeModel: _makeModelController.text.trim(),
      vehicleColor: _colorController.text.trim(),
    )));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // HEADER SECTION
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 50, left: 24, right: 24, bottom: 30),
              decoration: const BoxDecoration(color: AppColors.headerNavy),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Text('Back', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: AppColors.primaryPurple,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(Icons.directions_car_filled_rounded, color: Colors.white, size: 36),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'STUDENT DRIVER PORTAL',
                              style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'ShareTrip Drive',
                              style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.1),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Share the Ride. Connect with Students.',
                              style: TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_user, color: AppColors.greenAccent, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'School-verified community rides',
                          style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // FORM CONTENT
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),

                  // TITLE & SUBTITLE
                  const Text(
                    'Vehicle details',
                    style: TextStyle(color: AppColors.textDark, fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Add your vehicle and verification documents.',
                    style: TextStyle(color: AppColors.textGrey, fontSize: 14, height: 1.5),
                  ),
                  const SizedBox(height: 24),

                  // PROGRESS BAR (Step 2 of 3 - 67%)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('Step 2 of 3', style: TextStyle(color: AppColors.textDark, fontSize: 12, fontWeight: FontWeight.bold)),
                      Text('67%', style: TextStyle(color: AppColors.primaryPurple, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: 0.67,
                      minHeight: 8,
                      backgroundColor: Colors.grey.shade200,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryPurple),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // INPUT FIELDS
                  _buildLabel('VEHICLE TYPE'),
                  DropdownButtonFormField<String>(
                    value: _selectedVehicleType,
                    decoration: InputDecoration(
                      hintText: 'Select vehicle type',
                      hintStyle: const TextStyle(color: AppColors.hintText, fontSize: 14),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.inputBorder, width: 1.5),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.primaryPurple, width: 1.5),
                      ),
                    ),
                    icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textGrey),
                    items: _vehicleTypes.map((type) {
                      return DropdownMenuItem(
                        value: type,
                        child: Text(type, style: const TextStyle(fontSize: 14)),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedVehicleType = value;
                      });
                    },
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('PLATE NUMBER'),
                  CustomTextField(
                    hint: 'ABC 1234',
                    icon: Icons.confirmation_number_outlined,
                    controller: _plateController,
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('MAKE / MODEL'),
                  CustomTextField(
                    hint: 'Honda Click 160',
                    icon: Icons.directions_car_outlined,
                    controller: _makeModelController,
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('SEATS AVAILABLE'),
                  CustomTextField(
                    hint: '4',
                    icon: Icons.event_seat_outlined,
                    keyboardType: TextInputType.number,
                    controller: _seatsController,
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('COLOR'),
                  CustomTextField(
                    hint: 'Pearl White',
                    icon: Icons.color_lens_outlined,
                    controller: _colorController,
                  ),
                  const SizedBox(height: 20),

                  // DOCUMENT UPLOAD SECTION
                  _buildUploadButton('Driver\'s License', Icons.upload_file),
                  const SizedBox(height: 12),
                  _buildUploadButton('Vehicle Registration (OR/CR)', Icons.upload_file),
                  const SizedBox(height: 12),
                  _buildUploadButton('School ID', Icons.upload_file),

                  const SizedBox(height: 30),

                  // CONTINUE BUTTON
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _continueToPassword,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text('Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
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

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.textGrey, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.0),
      ),
    );
  }

  // Custom Widget para sa mga Upload Buttons
  Widget _buildUploadButton(String title, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.inputBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primaryPurple, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () {
              // Logic para sa file picker dito
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Uploading $title...')),
              );
            },
            child: const Text(
              'Upload',
              style: TextStyle(color: AppColors.primaryPurple, fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}