import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_colors.dart';

class ShareTripMessagesScreen extends StatefulWidget {
  const ShareTripMessagesScreen({super.key});
  @override State<ShareTripMessagesScreen> createState() => _ShareTripMessagesScreenState();
}
class _ShareTripMessagesScreenState extends State<ShareTripMessagesScreen> {
  bool _loading = true; String? _error; List<Map<String,dynamic>> _rows = [];
  String get _uid => Supabase.instance.client.auth.currentUser!.id;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final rows = await Supabase.instance.client.from('conversations').select().or('student_id.eq.$_uid,driver_id.eq.$_uid').order('updated_at',ascending:false);
      final data = List<Map<String,dynamic>>.from(rows);
      for (final c in data) {
        final other = c['student_id'] == _uid ? c['driver_id'] : c['student_id'];
        final profile = await Supabase.instance.client.from('profiles').select('full_name,role').eq('id',other).maybeSingle();
        c['other_name'] = profile?['full_name'] ?? 'ShareTrip user';
        final last = await Supabase.instance.client.from('messages').select('body,created_at').eq('conversation_id',c['id']).order('created_at',ascending:false).limit(1).maybeSingle();
        c['last_message'] = last?['body'] ?? 'Start a conversation';
      }
      if (mounted) setState(() { _rows=data; _loading=false; _error=null; });
    } catch (e) { if (mounted) setState(() { _loading=false; _error='Unable to load conversations. Apply migration 002_messaging_notifications.sql in Supabase SQL Editor, then refresh.'; }); }
  }
  @override Widget build(BuildContext context) => Column(children: [Container(width:double.infinity,padding:const EdgeInsets.fromLTRB(24,42,24,24),decoration:const BoxDecoration(color:AppColors.headerNavy,borderRadius:BorderRadius.only(bottomLeft:Radius.circular(28),bottomRight:Radius.circular(28))),child:const Align(alignment:Alignment.centerLeft,child:Text('Messages',style:TextStyle(color:Colors.white,fontSize:27,fontWeight:FontWeight.w800)))),Expanded(child:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(_error!,textAlign:TextAlign.center))):_rows.isEmpty?const Center(child:Text('No conversations yet. Messages become available after a ride is assigned.')):RefreshIndicator(onRefresh:_load,child:ListView.separated(padding:const EdgeInsets.all(16),itemCount:_rows.length,separatorBuilder:(_,__)=>const Divider(height:1),itemBuilder:(context,i){final c=_rows[i];return ListTile(leading:const CircleAvatar(child:Icon(Icons.person_outline)),title:Text(c['other_name']?.toString()??'ShareTrip user'),subtitle:Text(c['last_message']?.toString()??'',maxLines:1,overflow:TextOverflow.ellipsis),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ShareTripConversationScreen(conversation:c))).then((_)=>_load()));}))) ]);
}

class ShareTripConversationScreen extends StatefulWidget {
  final Map<String,dynamic> conversation;
  const ShareTripConversationScreen({super.key,required this.conversation});
  @override State<ShareTripConversationScreen> createState()=>_ShareTripConversationScreenState();
}
class _ShareTripConversationScreenState extends State<ShareTripConversationScreen> {
  final _controller=TextEditingController(); final _scroll=ScrollController(); List<Map<String,dynamic>> _messages=[]; bool _loading=true,_sending=false; RealtimeChannel? _channel;
  String get _uid=>Supabase.instance.client.auth.currentUser!.id;
  String get _conversationId=>widget.conversation['id'].toString();
  @override void initState(){super.initState();_load();_channel=Supabase.instance.client.channel('chat-$_conversationId').onPostgresChanges(event:PostgresChangeEvent.insert,schema:'public',table:'messages',filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'conversation_id',value:_conversationId),callback:(_)=>_load()).subscribe();}
  @override void dispose(){_controller.dispose();_scroll.dispose();if(_channel!=null)Supabase.instance.client.removeChannel(_channel!);super.dispose();}
  Future<void> _load() async {try{final rows=await Supabase.instance.client.from('messages').select().eq('conversation_id',_conversationId).order('created_at');if(mounted){setState(()=>_messages=List<Map<String,dynamic>>.from(rows));setState(()=>_loading=false);_toBottom();}}catch(_){if(mounted)setState(()=>_loading=false);}}
  void _toBottom()=>WidgetsBinding.instance.addPostFrameCallback((_){if(_scroll.hasClients)_scroll.jumpTo(_scroll.position.maxScrollExtent);});
  Future<void> _send() async {final body=_controller.text.trim();if(body.isEmpty||_sending)return;setState(()=>_sending=true);try{await Supabase.instance.client.from('messages').insert({'conversation_id':_conversationId,'sender_id':_uid,'body':body});_controller.clear();await Supabase.instance.client.from('conversations').update({'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',_conversationId);await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Message could not be sent. Check your connection and permissions.')));}finally{if(mounted)setState(()=>_sending=false);}}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.conversation['other_name']?.toString()??'Conversation')),body:Column(children:[Expanded(child:_loading?const Center(child:CircularProgressIndicator()):_messages.isEmpty?const Center(child:Text('No messages yet. Say hello.')):ListView.builder(controller:_scroll,padding:const EdgeInsets.all(16),itemCount:_messages.length,itemBuilder:(context,i){final m=_messages[i];final mine=m['sender_id']==_uid;return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(constraints:const BoxConstraints(maxWidth:300),margin:const EdgeInsets.only(bottom:10),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:mine?AppColors.primaryPurple:Colors.white,borderRadius:BorderRadius.circular(14)),child:Text(m['body']?.toString()??'',style:TextStyle(color:mine?Colors.white:AppColors.textDark))));})),SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:TextField(controller:_controller,minLines:1,maxLines:4,decoration:const InputDecoration(hintText:'Write a message',border:OutlineInputBorder()))),const SizedBox(width:8),IconButton(onPressed:_sending?null:_send,icon:const Icon(Icons.send,color:AppColors.primaryPurple))])))]));
}
