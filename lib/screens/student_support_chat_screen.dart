import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import 'safety_management_screen.dart';

/// The previous screen simulated both user messages and automatic staff replies.
/// Until a real support inbox/backend exists, this screen must not imply that a
/// support agent is online or that a message has been delivered.
class StudentSupportChatScreen extends StatelessWidget {
  const StudentSupportChatScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7F8FA),
    appBar: AppBar(title: const Text('ShareTrip Support')),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 32),
        const Icon(Icons.support_agent, size: 64, color: AppColors.primaryPurple),
        const SizedBox(height: 18),
        const Text('Support chat is not connected yet', textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textDark)),
        const SizedBox(height: 10),
        const Text('We have disabled the prototype chat replies so the app will not pretend a support agent received your message. Safety incidents can still be submitted through the incident reporting form.',
          textAlign: TextAlign.center, style: TextStyle(color: AppColors.textGrey, height: 1.5)),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IncidentReportScreen())),
          icon: const Icon(Icons.report_problem_outlined),
          label: const Text('Submit a safety incident report'),
        ),
      ]),
    ),
  );
}
