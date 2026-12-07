import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';

/// Authenticated notification feed. No sample/demo records are rendered.
class ShareTripNotificationsView extends StatefulWidget {
  const ShareTripNotificationsView({super.key});
  @override
  State<ShareTripNotificationsView> createState() => _ShareTripNotificationsViewState();
}

class _ShareTripNotificationsViewState extends State<ShareTripNotificationsView> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  RealtimeChannel? _channel;
  String? get _uid => Supabase.instance.client.auth.currentUser?.id;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { if (_channel != null) Supabase.instance.client.removeChannel(_channel!); super.dispose(); }

  Future<void> _load() async {
    final uid = _uid;
    if (uid == null) { if (mounted) setState(() { _loading = false; _error = 'Please log in to view notifications.'; }); return; }
    try {
      final rows = await Supabase.instance.client.from('notifications').select().eq('user_id', uid).order('created_at', ascending: false).limit(100);
      if (!mounted) return;
      setState(() { _items = List<Map<String,dynamic>>.from(rows); _loading = false; _error = null; });
      _channel ??= Supabase.instance.client.channel('notifications-$uid').onPostgresChanges(
        event: PostgresChangeEvent.all, schema: 'public', table: 'notifications',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
        callback: (_) => _load(),
      ).subscribe();
    } catch (e) { if (mounted) setState(() { _loading = false; _error = 'Unable to load notifications. Check that migration 002 has been applied.'; }); }
  }

  Future<void> _markRead(Map<String,dynamic> item) async {
    if (item['is_read'] == true) return;
    try { await Supabase.instance.client.from('notifications').update({'is_read': true}).eq('id', item['id']).eq('user_id', _uid!); await _load(); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update notification.'))); }
  }
  Future<void> _markAllRead() async {
    try { await Supabase.instance.client.from('notifications').update({'is_read': true}).eq('user_id', _uid!).eq('is_read', false); await _load(); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update notifications.'))); }
  }
  Future<void> _delete(String id) async {
    try { await Supabase.instance.client.from('notifications').delete().eq('id', id).eq('user_id', _uid!); await _load(); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not dismiss notification.'))); }
  }
  String _time(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final d = DateTime.now().difference(date);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inHours < 1) return '${d.inMinutes} min';
    if (d.inDays < 1) return '${d.inHours} hr';
    if (d.inDays < 7) return '${d.inDays} d';
    return '${date.month}/${date.day}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((e) => e['is_read'] != true).length;
    return Column(children: [
      Container(width: double.infinity, padding: const EdgeInsets.only(top: 50,left: 24,right: 24,bottom: 24), decoration: const BoxDecoration(color: AppColors.headerNavy,borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30),bottomRight: Radius.circular(30))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Notifications',style: TextStyle(color: Colors.white,fontSize: 28,fontWeight: FontWeight.w800)), TextButton(onPressed: unread == 0 ? null : _markAllRead, child: const Text('Mark all read',style: TextStyle(color: Colors.white)))]),
        Text('$unread unread notifications',style: TextStyle(color: Colors.white.withOpacity(.7),fontSize: 13)),
      ])),
      Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(24),child: Text(_error!,textAlign: TextAlign.center,style: const TextStyle(color: AppColors.textGrey)))) : _items.isEmpty ? const Center(child: Text('No notifications yet.',style: TextStyle(color: AppColors.textGrey))) : RefreshIndicator(onRefresh: _load,child: ListView.builder(padding: const EdgeInsets.all(20),itemCount: _items.length,itemBuilder: (context,index) {
        final n = _items[index]; final id = n['id'].toString();
        return Dismissible(key: ValueKey(id),direction: DismissDirection.endToStart,onDismissed: (_) => _delete(id),background: Container(alignment: Alignment.centerRight,padding: const EdgeInsets.only(right: 20),margin: const EdgeInsets.only(bottom: 12),decoration: BoxDecoration(color: Colors.red,borderRadius: BorderRadius.circular(16)),child: const Icon(Icons.delete_outline,color: Colors.white)),child: GestureDetector(onTap: () => _markRead(n),child: Container(margin: const EdgeInsets.only(bottom: 12),padding: const EdgeInsets.all(16),decoration: BoxDecoration(color: Colors.white,borderRadius: BorderRadius.circular(16),boxShadow: [BoxShadow(color: Colors.black.withOpacity(.03),blurRadius: 8,offset: const Offset(0,2))]),child: Row(crossAxisAlignment: CrossAxisAlignment.start,children: [Container(width: 48,height: 48,decoration: BoxDecoration(color: const Color(0xFFF0F1FF),borderRadius: BorderRadius.circular(12)),child: Icon(n['type']=='message'?Icons.chat_bubble_outline:Icons.notifications_none,color: AppColors.primaryPurple)),const SizedBox(width: 14),Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [Row(children: [Expanded(child: Text(n['title']?.toString() ?? 'Notification',style: const TextStyle(fontWeight: FontWeight.bold,color: AppColors.textDark))),Text(_time(n['created_at']),style: const TextStyle(fontSize: 11,color: AppColors.textGrey))]),const SizedBox(height: 5),Text(n['body']?.toString() ?? '',style: const TextStyle(fontSize: 13,color: AppColors.textGrey))])),if (n['is_read'] != true) const Padding(padding: EdgeInsets.only(left: 8,top: 5),child: CircleAvatar(radius: 4,backgroundColor: AppColors.primaryPurple))]))));
      }))),
    ]);
  }
}
