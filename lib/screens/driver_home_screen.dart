import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import 'driver_my_trips_screen.dart';
import 'driver_requests_screen.dart';
import 'driver_notifications_screen.dart';
import 'driver_post_ride_screen.dart';
import 'sharetrip_messages_screen.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _currentIndex,
          children: [
            _buildHomeTab(),                          // Index 0: Home
            const DriverMyTripsScreen(),              // Index 1: My Trips
            const DriverRequestsScreen(),             // Index 2: Requests
            const DriverNotificationsScreen(), // Index 3: Notifications
            const DriverPostRideScreen(),             // Index 4: Vehicle profile
            const ShareTripMessagesScreen(),           // Index 5: Messages
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppColors.primaryPurple,
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        selectedFontSize: 10,
        unselectedFontSize: 10,
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'Home'),
          const BottomNavigationBarItem(icon: Icon(Icons.route_outlined), label: 'My Trips'),
          const BottomNavigationBarItem(icon: Icon(Icons.people_outline), label: 'Requests'),
          const BottomNavigationBarItem(icon: Icon(Icons.notifications_none), label: 'Notifications'),
          const BottomNavigationBarItem(icon: Icon(Icons.directions_car_outlined), label: 'Vehicle'),
          const BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: 'Messages'),
        ],
      ),
    );
  }

  // ==========================================
  // HOME TAB CONTENT
  // ==========================================
  Widget _buildHomeTab() {
    return SingleChildScrollView(
      child: Column(
        children: [
          // HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 20, left: 24, right: 24, bottom: 24),
            decoration: const BoxDecoration(
              color: AppColors.headerNavy,
              borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Driver Dashboard', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                    TextButton.icon(
                      onPressed: () => setState(() => _currentIndex = 2),
                      icon: const Icon(Icons.radar, color: Colors.white),
                      label: const Text('Dispatch', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
                Text(
                  'Manage your availability and incoming requests in Driver Dispatch.',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ACTION CARDS (2x2 Grid)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _currentIndex = 2),
                    borderRadius: BorderRadius.circular(16),
                    child: _buildActionCard(icon: Icons.radar, title: 'Driver Dispatch', subtitle: 'Go online', iconColor: AppColors.primaryPurple),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(child: InkWell(onTap: () => setState(() => _currentIndex = 2), child: _buildActionCard(icon: Icons.people_outline, title: 'Ride Requests', subtitle: 'Accept or reject', iconColor: Colors.blue))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Expanded(child: InkWell(onTap: () => setState(() => _currentIndex = 1), child: _buildActionCard(icon: Icons.route_outlined, title: 'My Trips', subtitle: 'Upcoming & active', iconColor: Colors.purple))),
                const SizedBox(width: 16),
                Expanded(child: InkWell(onTap: () => setState(() => _currentIndex = 1), child: _buildActionCard(icon: Icons.history, title: 'Trip History', subtitle: 'Past trips', iconColor: Colors.orange))),
              ],
            ),
          ),

          const SizedBox(height: 20),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.headerNavy, borderRadius: BorderRadius.circular(20)),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('TRIP OVERVIEW', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                SizedBox(height: 10),
                Text('Your accepted trip details will appear in My Trips.', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                SizedBox(height: 6),
                Text('Trips can only start after you arrive and the student confirms boarding.', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _currentIndex = 2),
                icon: const Icon(Icons.radar),
                label: const Text('Open Driver Dispatch'),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // SAFETY BANNER
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFFE8F8F0), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  const Icon(Icons.security, color: Color(0xFF1B8A5A), size: 28),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your Safety Matters', style: TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold)),
                        SizedBox(height: 2),
                        Text('Driver safety tools and guidelines.', style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // ==========================================
  // HELPERS
  // ==========================================
  Widget _buildActionCard({required IconData icon, required String title, required String subtitle, required Color iconColor}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: AppColors.textGrey, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildRequestItem(String name, String details) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: const Color(0xFFF0F1FF), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.person_outline, color: AppColors.primaryPurple, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(details, style: const TextStyle(color: AppColors.textGrey, fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(20)),
            child: const Text('Pending', style: TextStyle(color: Colors.orange, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}