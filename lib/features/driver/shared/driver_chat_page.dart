import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';

// ==========================================
// DRIVER CONVERSATION PREVIEW
// ==========================================

class DriverConversationPreview {
  final String id;
  final String studentId;
  final String studentName;
  final String rideLabel;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final String? rideId;

  const DriverConversationPreview({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.rideLabel,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.rideId,
  });

  String get timeLabel {
    final date = lastMessageAt;
    if (date == null) return '';

    final local = date.toLocal();
    final now = DateTime.now();
    final sameDay = now.year == local.year &&
        now.month == local.month &&
        now.day == local.day;

    if (sameDay) {
      final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final minute = local.minute.toString().padLeft(2, '0');
      return '$hour:$minute ${local.hour >= 12 ? 'PM' : 'AM'}';
    }

    final yesterday = now.subtract(const Duration(days: 1));
    if (yesterday.year == local.year &&
        yesterday.month == local.month &&
        yesterday.day == local.day) {
      return 'Yesterday';
    }

    const months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[local.month - 1]} ${local.day}';
  }
}

// ==========================================
// DRIVER MESSAGES PAGE
// Shows only conversations assigned to the signed-in driver.
// Conversations are created by the ride-acceptance database trigger.
// ==========================================

class DriverMessagesPage extends StatefulWidget {
  const DriverMessagesPage({super.key});

  @override
  State<DriverMessagesPage> createState() => _DriverMessagesPageState();
}

class _DriverMessagesPageState extends State<DriverMessagesPage> {
  final SupabaseClient _supabase = Supabase.instance.client;

  Stream<List<Map<String, dynamic>>>? _conversationStream;
  String? _streamDriverId;
  String? _previewCacheKey;
  Future<List<DriverConversationPreview>>? _previewFuture;
  bool _checkingRole = true;
  String? _accessError;

  String? get _userId => _supabase.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _initializeInbox();
  }

  Future<void> _initializeInbox() async {
    final userId = _userId;
    if (userId == null) {
      if (!mounted) return;
      setState(() {
        _checkingRole = false;
        _accessError = 'Please sign in with your driver account.';
        _conversationStream = null;
        _streamDriverId = null;
      });
      return;
    }

    try {
      final profile = await _supabase
          .from('profiles')
          .select('id, role')
          .eq('id', userId)
          .maybeSingle();

      if (profile == null ||
          (profile['role'] ?? '').toString().toLowerCase() != 'driver') {
        throw Exception('Driver Messages is available to driver accounts only.');
      }

      if (!mounted) return;
      setState(() {
        _streamDriverId = userId;
        _previewCacheKey = null;
        _previewFuture = null;
        _conversationStream = _supabase
            .from('conversations')
            .stream(primaryKey: ['id'])
            .eq('driver_id', userId)
            .order('updated_at', ascending: false);
        _checkingRole = false;
        _accessError = null;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _checkingRole = false;
        _accessError = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _checkingRole = false;
        _accessError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<List<DriverConversationPreview>> _loadPreviews(
    List<Map<String, dynamic>> conversationRows,
  ) async {
    final driverId = _userId;
    if (driverId == null || conversationRows.isEmpty) {
      return <DriverConversationPreview>[];
    }

    final conversationIds = conversationRows
        .map((row) => (row['id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toList();
    final studentIds = conversationRows
        .map((row) => (row['student_id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final rideIds = conversationRows
        .map((row) => row['ride_id'])
        .where((id) => id != null)
        .map((id) => id.toString())
        .toSet()
        .toList();

    final studentNames = <String, String>{};
    if (studentIds.isNotEmpty) {
      final profileRows = await _supabase
          .from('user_public_profiles')
          .select('id, full_name')
          .inFilter('id', studentIds);

      for (final item in profileRows) {
        final profile = Map<String, dynamic>.from(item);
        final id = (profile['id'] ?? '').toString();
        final name = (profile['full_name'] ?? '').toString().trim();
        if (id.isNotEmpty && name.isNotEmpty) {
          studentNames[id] = name;
        }
      }
    }

    final rideLabels = <String, String>{};
    if (rideIds.isNotEmpty) {
      try {
        final rideRows = await _supabase
            .from('rides')
            .select('id, pickup, destination')
            .inFilter('id', rideIds);

        for (final item in rideRows) {
          final ride = Map<String, dynamic>.from(item);
          final id = (ride['id'] ?? '').toString();
          final pickup = (ride['pickup'] ?? '').toString();
          final destination = (ride['destination'] ?? '').toString();
          rideLabels[id] = pickup.isNotEmpty && destination.isNotEmpty
              ? '$pickup → $destination'
              : 'Ride conversation';
        }
      } catch (error) {
        // Do not block chat if the ride row is no longer visible.
        debugPrint('Driver chat ride lookup failed: $error');
      }
    }

    final latestMessages = <String, Map<String, dynamic>>{};
    final unreadCounts = <String, int>{};

    if (conversationIds.isNotEmpty) {
      final messageRows = await _supabase
          .from('messages')
          .select('id, conversation_id, sender_id, body, created_at, read_at')
          .inFilter('conversation_id', conversationIds)
          .order('created_at', ascending: false)
          .limit(500);

      for (final item in messageRows) {
        final message = Map<String, dynamic>.from(item);
        final conversationId = (message['conversation_id'] ?? '').toString();
        if (conversationId.isEmpty) continue;

        latestMessages.putIfAbsent(conversationId, () => message);

        final isIncoming = (message['sender_id'] ?? '').toString() != driverId;
        if (isIncoming && message['read_at'] == null) {
          unreadCounts[conversationId] =
              (unreadCounts[conversationId] ?? 0) + 1;
        }
      }
    }

    return conversationRows.map((conversation) {
      final id = (conversation['id'] ?? '').toString();
      final studentId = (conversation['student_id'] ?? '').toString();
      final rideId = conversation['ride_id']?.toString();
      final latest = latestMessages[id];

      return DriverConversationPreview(
        id: id,
        studentId: studentId,
        studentName: studentNames[studentId] ?? 'ShareTrip Student',
        rideLabel: rideId == null
            ? 'ShareTrip conversation'
            : rideLabels[rideId] ?? 'Ride conversation',
        lastMessage: (latest?['body'] ?? 'No messages yet').toString(),
        lastMessageAt: DateTime.tryParse(
          (latest?['created_at'] ?? conversation['updated_at'] ?? '').toString(),
        )?.toLocal(),
        unreadCount: unreadCounts[id] ?? 0,
        rideId: rideId,
      );
    }).toList();
  }

  Future<List<DriverConversationPreview>> _getPreviewFuture(
    List<Map<String, dynamic>> rows,
  ) {
    final key = rows
        .map((row) => '${row['id']}:${row['updated_at']}')
        .join('|');

    if (_previewFuture == null || key != _previewCacheKey) {
      _previewCacheKey = key;
      _previewFuture = _loadPreviews(rows);
    }
    return _previewFuture!;
  }

  void _openConversation(DriverConversationPreview conversation) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DriverConversationPage(
          conversationId: conversation.id,
          contactName: conversation.studentName,
          rideLabel: conversation.rideLabel,
        ),
      ),
    );
  }

  String _friendlyError(Object error) {
    if (error is PostgrestException) {
      final lower = error.message.toLowerCase();
      if (lower.contains('permission denied') ||
          lower.contains('row-level security')) {
        return 'Supabase blocked access. Check the driver participant policies for conversations and messages.';
      }
      return error.message;
    }
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;

    if (_checkingRole) {
      return Column(
        children: [
          _buildHeader(),
          const Expanded(
            child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
          ),
        ],
      );
    }

    if (_accessError != null || userId == null) {
      return Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _DriverChatErrorState(
              message: _accessError ?? 'Please sign in again.',
              onRetry: _initializeInbox,
            ),
          ),
        ],
      );
    }

    if (_streamDriverId != userId || _conversationStream == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _initializeInbox();
      });
      return Column(
        children: [
          _buildHeader(),
          const Expanded(
            child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
          ),
        ],
      );
    }

    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _conversationStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _DriverChatErrorState(
                  message: _friendlyError(snapshot.error!),
                  onRetry: _initializeInbox,
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              final rows = snapshot.data ?? <Map<String, dynamic>>[];
              if (rows.isEmpty) {
                return const _DriverChatEmptyState(
                  title: 'No Messages Yet',
                  message:
                      'Messages from students will appear here after you accept their ride requests.',
                  icon: Icons.chat_bubble_outline,
                );
              }

              return FutureBuilder<List<DriverConversationPreview>>(
                future: _getPreviewFuture(rows),
                builder: (context, previewSnapshot) {
                  if (previewSnapshot.hasError) {
                    return _DriverChatErrorState(
                      message: _friendlyError(previewSnapshot.error!),
                      onRetry: _initializeInbox,
                    );
                  }
                  if (!previewSnapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.primary),
                    );
                  }

                  final conversations = previewSnapshot.data!;
                  if (conversations.isEmpty) {
                    return const _DriverChatEmptyState(
                      title: 'No Messages Yet',
                      message: 'Accepted student conversations will appear here.',
                      icon: Icons.chat_bubble_outline,
                    );
                  }

                  return RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () async {
                      _previewCacheKey = null;
                      _previewFuture = null;
                      await _initializeInbox();
                      await Future<void>.delayed(const Duration(milliseconds: 300));
                    },
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: conversations.length,
                      itemBuilder: (context, index) =>
                          _buildConversationCard(conversations[index]),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 25, 20, 22),
      decoration: const BoxDecoration(gradient: AppColors.headerGradient),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Messages',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Chat with students who booked your rides',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationCard(DriverConversationPreview conversation) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        onTap: () => _openConversation(conversation),
        leading: const CircleAvatar(
          radius: 26,
          backgroundColor: Color(0xFFF0EAFF),
          child: Icon(Icons.person, color: AppColors.primary, size: 28),
        ),
        title: Text(
          conversation.studentName,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              conversation.rideLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: AppColors.primary),
            ),
            const SizedBox(height: 5),
            Text(
              conversation.lastMessage,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: conversation.unreadCount > 0
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontSize: 11,
                fontWeight: conversation.unreadCount > 0
                    ? FontWeight.w600
                    : FontWeight.normal,
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              conversation.timeLabel,
              style: const TextStyle(fontSize: 9, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 7),
            if (conversation.unreadCount > 0)
              CircleAvatar(
                radius: 10,
                backgroundColor: AppColors.primary,
                child: Text(
                  conversation.unreadCount > 9
                      ? '9+'
                      : '${conversation.unreadCount}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// DRIVER CONVERSATION SCREEN
// ==========================================

class DriverConversationPage extends StatefulWidget {
  final String conversationId;
  final String contactName;
  final String rideLabel;

  const DriverConversationPage({
    super.key,
    required this.conversationId,
    required this.contactName,
    required this.rideLabel,
  });

  @override
  State<DriverConversationPage> createState() =>
      _DriverConversationPageState();
}

class _DriverConversationPageState extends State<DriverConversationPage> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  StreamSubscription<List<Map<String, dynamic>>>? _messageSubscription;
  List<Map<String, dynamic>> _messages = <Map<String, dynamic>>[];
  final Set<String> _processedUnreadIds = <String>{};
  bool _loading = true;
  bool _sending = false;
  bool _markingRead = false;
  String? _error;

  String? get _userId => _supabase.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _subscribeToMessages();
  }

  void _subscribeToMessages() {
    final userId = _userId;
    if (userId == null) {
      setState(() {
        _loading = false;
        _error = 'Please log in again to open this conversation.';
      });
      return;
    }

    final messageStream = _supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', widget.conversationId)
        .order('created_at', ascending: true);

    _messageSubscription?.cancel();
    setState(() {
      _loading = true;
      _error = null;
    });

    _messageSubscription = messageStream.listen(
      (rows) {
        if (!mounted) return;
        final currentMessages = rows
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        setState(() {
          _messages = currentMessages;
          _loading = false;
          _error = null;
        });
        _markIncomingMessagesRead(currentMessages);
        _scrollToBottom();
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = error is PostgrestException
              ? error.message
              : error.toString();
        });
      },
    );
  }

  Future<void> _markIncomingMessagesRead(
    List<Map<String, dynamic>> messages,
  ) async {
    final userId = _userId;
    if (userId == null || _markingRead) return;

    final unreadIds = messages
        .where((message) =>
            (message['sender_id'] ?? '').toString() != userId &&
            message['read_at'] == null)
        .map((message) => (message['id'] ?? '').toString())
        .where((id) => id.isNotEmpty && !_processedUnreadIds.contains(id))
        .toList();

    if (unreadIds.isEmpty) return;

    _markingRead = true;
    _processedUnreadIds.addAll(unreadIds);

    try {
      await _supabase
          .from('messages')
          .update(<String, dynamic>{
            'read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('conversation_id', widget.conversationId)
          .inFilter('id', unreadIds)
          .neq('sender_id', userId);
    } catch (error) {
      _processedUnreadIds.removeAll(unreadIds);
      debugPrint('Driver chat mark-read failed: $error');
    } finally {
      _markingRead = false;
    }
  }

  Future<void> _sendMessage() async {
    final body = _messageController.text.trim();
    final userId = _userId;

    if (body.isEmpty || _sending) return;
    if (userId == null) {
      _showMessage('Please log in again before sending a message.', error: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _sending = true);

    try {
      await _supabase.from('messages').insert(<String, dynamic>{
        'conversation_id': widget.conversationId,
        'sender_id': userId,
        'body': body,
      });

      if (!mounted) return;
      if (_messageController.text.trim() == body) {
        _messageController.clear();
      }
      _scrollToBottom();
    } on PostgrestException catch (error) {
      if (!mounted) return;
      _showMessage('Unable to send message: ${error.message}', error: true);
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to send message: $error', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? AppColors.danger : null,
        ),
      );
  }

  String _formatMessageTime(dynamic rawValue) {
    final date = DateTime.tryParse((rawValue ?? '').toString())?.toLocal();
    if (date == null) return '';
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${date.hour >= 12 ? 'PM' : 'AM'}';
  }

  Widget _buildMessageBubble(Map<String, dynamic> message) {
    final userId = _userId;
    final isMe = (message['sender_id'] ?? '').toString() == userId;
    final isRead = isMe && message['read_at'] != null;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.74,
        ),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(15),
            topRight: const Radius.circular(15),
            bottomLeft: Radius.circular(isMe ? 15 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 15),
          ),
          border: isMe ? null : Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              (message['body'] ?? '').toString(),
              style: TextStyle(
                color: isMe ? Colors.white : AppColors.textPrimary,
                fontSize: 13,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatMessageTime(message['created_at']),
                  style: TextStyle(
                    color: isMe ? Colors.white70 : AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 5),
                  Icon(
                    isRead ? Icons.done_all : Icons.done,
                    size: 13,
                    color: isRead ? const Color(0xFFBDEBD7) : Colors.white70,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Color(0xFFF0EAFF),
              child: Icon(Icons.person, color: AppColors.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.contactName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text(
                    'ShareTrip student',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
            color: const Color(0xFFF0EAFF),
            child: Row(
              children: [
                const Icon(Icons.directions_car_outlined,
                    size: 15, color: AppColors.primary),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    widget.rideLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(25),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.cloud_off_outlined,
                                  color: AppColors.danger, size: 38),
                              const SizedBox(height: 10),
                              const Text(
                                'Unable to Load Messages',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: _subscribeToMessages,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Try Again'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _messages.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(25),
                              child: Text(
                                'No messages yet. Send a message to start the conversation.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(15, 15, 15, 20),
                            itemCount: _messages.length,
                            itemBuilder: (context, index) =>
                                _buildMessageBubble(_messages[index]),
                          ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      enabled: !_sending,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: 'Type a message...',
                        hintStyle: const TextStyle(fontSize: 12),
                        counterText: '',
                        filled: true,
                        fillColor: const Color(0xFFF3F1F8),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  CircleAvatar(
                    backgroundColor: AppColors.primary,
                    child: IconButton(
                      onPressed: _sending ? null : _sendMessage,
                      tooltip: 'Send message',
                      icon: _sending
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send, color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// EMPTY / ERROR STATES
// ==========================================

class _DriverChatEmptyState extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;

  const _DriverChatEmptyState({
    required this.title,
    required this.message,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 35, vertical: 45),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 75,
              height: 75,
              decoration: BoxDecoration(
                color: const Color(0xFFF0EAFF),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(icon, color: AppColors.primary, size: 35),
            ),
            const SizedBox(height: 15),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DriverChatErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _DriverChatErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined,
                color: AppColors.danger, size: 40),
            const SizedBox(height: 12),
            const Text(
              'Unable to Load Driver Messages',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
