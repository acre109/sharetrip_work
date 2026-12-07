import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class StudentNotificationsScreen extends StatefulWidget {
  const StudentNotificationsScreen({super.key});

  @override
  State<StudentNotificationsScreen> createState() => _StudentNotificationsScreenState();
}

class _StudentNotificationsScreenState extends State<StudentNotificationsScreen> {
  // Sample data ng notifications
  List<Map<String, dynamic>> _notifications = [
    {
      'id': '1',
      'title': 'Ride Request Accepted',
      'subtitle': 'Alex Santos accepted your request.',
      'time': '2 min',
      'isRead': false,
    },
    {
      'id': '2',
      'title': 'Driver is arriving',
      'subtitle': 'Your driver is 6 minutes away.',
      'time': '8 min',
      'isRead': false,
    },
    {
      'id': '3',
      'title': 'Lost item update',
      'subtitle': 'A driver responded to your report.',
      'time': '1 hr',
      'isRead': true,
    },
  ];

  int _selectedFilterIndex = 0;
  final List<String> _filters = ['All 8', 'Ride Updates 3', 'Messages 2', 'Reminders 1'];

  int get _unreadCount => _notifications.where((n) => n['isRead'] == false).length;

  void _markAllAsRead() {
    setState(() {
      for (var notif in _notifications) {
        notif['isRead'] = true;
      }
    });
  }

  void _removeNotification(String id) {
    setState(() {
      _notifications.removeWhere((n) => n['id'] == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text(
                    'Notifications',
                    style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  GestureDetector(
                    onTap: _markAllAsRead,
                    child: const Text(
                      'Mark all read',
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$_unreadCount unread notifications',
                style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ==========================================
        // FILTER CHIPS
        // ==========================================
        SizedBox(
          height: 40,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: _filters.length,
            itemBuilder: (context, index) {
              bool isSelected = _selectedFilterIndex == index;
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedFilterIndex = index;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primaryPurple : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected ? AppColors.primaryPurple : AppColors.inputBorder,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        _filters[index],
                        style: TextStyle(
                          color: isSelected ? Colors.white : AppColors.textDark,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 20),

        // ==========================================
        // NOTIFICATIONS LIST
        // ==========================================
        Expanded(
          child: _notifications.isEmpty
              ? const Center(
                  child: Text(
                    'No notifications yet.',
                    style: TextStyle(color: AppColors.textGrey),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: _notifications.length,
                  itemBuilder: (context, index) {
                    final notif = _notifications[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Dismissible(
                        key: Key(notif['id']),
                        direction: DismissDirection.endToStart, // Swipe pakanan
                        onDismissed: (direction) {
                          _removeNotification(notif['id']);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${notif['title']} dismissed')),
                          );
                        },
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.delete_outline, color: Colors.white),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8, offset: const Offset(0, 2)),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Icon Container
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0F1FF), // Light purple
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.notifications_none, color: AppColors.primaryPurple, size: 24),
                              ),
                              const SizedBox(width: 16),
                              
                              // Texts
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          notif['title'],
                                          style: const TextStyle(color: AppColors.textDark, fontSize: 15, fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          notif['time'],
                                          style: const TextStyle(color: AppColors.textGrey, fontSize: 11),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      notif['subtitle'],
                                      style: const TextStyle(color: AppColors.textGrey, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),

                              // Unread Dot
                              if (!notif['isRead'])
                                Padding(
                                  padding: const EdgeInsets.only(left: 8.0),
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primaryPurple,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),

        // ==========================================
        // SWIPE TO DISMISS PROTOTYPE BUTTON
        // ==========================================
        if (_notifications.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: () {
                  // Prototype action: Clear all
                  setState(() {
                    _notifications.clear();
                  });
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryPurple,
                  side: BorderSide(color: AppColors.primaryPurple.withOpacity(0.5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Prototype swipe-to-dismiss', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
      ],
    );
  }
}