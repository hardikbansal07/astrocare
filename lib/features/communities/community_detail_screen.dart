import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'voice_room_screen.dart';
import 'community_chat_screen.dart';
import '../../data/services/api_service.dart';
import '../../data/models/models.dart';

class CommunityDetailScreen extends StatefulWidget {
  final Map<String, dynamic>? communityData;

  const CommunityDetailScreen({super.key, this.communityData});

  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen>
    with SingleTickerProviderStateMixin {
  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  List<Map<String, dynamic>> _channels = [];
  List<Map<String, dynamic>> _members = [];
  CommunityModel? _community;
  bool _isLoadingComm = true;
  bool _isLoadingMembers = false;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1 && _members.isEmpty) {
        _loadMembers();
      }
    });
    _loadCommunityDetails();
    _loadChannels();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadCommunityDetails() async {
    final id = widget.communityData?['id'] ?? '';
    if (id.isEmpty) return;

    final list = await ApiService().fetchCommunities();
    CommunityModel? match;
    for (var c in list) {
      if (c.id == id) { match = c; break; }
    }
    if (mounted) setState(() { _community = match; _isLoadingComm = false; });
  }

  Future<void> _loadChannels() async {
    final id = widget.communityData?['id'] ?? '';
    if (id.isEmpty) return;
    final channels = await ApiService().fetchCommunityChannels(id);
    if (mounted) setState(() => _channels = channels);
  }

  Future<void> _loadMembers() async {
    final id = widget.communityData?['id'] ?? '';
    if (id.isEmpty) return;
    if (mounted) setState(() => _isLoadingMembers = true);
    final members = await ApiService().fetchCommunityMembers(id);
    if (mounted) setState(() { _members = members; _isLoadingMembers = false; });
  }

  Future<void> _showCreateChannelDialog(String communityId) async {
    final nameController = TextEditingController();
    String type = 'text';

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceLight,
          title: Text('Create Channel', style: _outfit(20, FontWeight.bold, AppColors.textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Channel Name',
                  hintStyle: TextStyle(color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: RadioListTile<String>(
                    title: Text('Text', style: _outfit(14, FontWeight.normal, AppColors.textPrimary)),
                    value: 'text', groupValue: type,
                    onChanged: (val) => setDialogState(() => type = val!),
                    activeColor: const Color(0xFF7C3AED),
                  )),
                  Expanded(child: RadioListTile<String>(
                    title: Text('Voice', style: _outfit(14, FontWeight.normal, AppColors.textPrimary)),
                    value: 'voice', groupValue: type,
                    onChanged: (val) => setDialogState(() => type = val!),
                    activeColor: const Color(0xFF7C3AED),
                  )),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: TextStyle(color: AppColors.textPrimary))),
            TextButton(
              onPressed: () async {
                if (nameController.text.trim().isEmpty) return;
                final ok = await ApiService().createCommunityChannel(communityId, nameController.text.trim(), type);
                Navigator.pop(ctx, ok);
              },
              child: Text('Create', style: TextStyle(color: Color(0xFF7C3AED))),
            ),
          ],
        ),
      ),
    );
    if (result == true) _loadChannels();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.communityData?['name'] ?? 'Community';
    final ownerId = widget.communityData?['ownerId'] ?? '';
    final id = widget.communityData?['id'] ?? '';
    final isOwner = ownerId == ApiService().currentUser?.id;

    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text(title, style: _outfit(20, FontWeight.w800, AppColors.textPrimary)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.notifications_active_rounded, color: AppColors.textPrimary),
            tooltip: 'Notification Settings',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                backgroundColor: AppColors.surface,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                builder: (ctx) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
                        SizedBox(height: 20),
                        Text('Community Notifications', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 18)),
                        SizedBox(height: 16),
                        ListTile(
                          leading: Icon(Icons.notifications_active_rounded, color: Color(0xFF7C3AED)),
                          title: Text('All Messages', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 16)),
                          onTap: () {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Notifications set to All Messages')));
                          },
                        ),
                        ListTile(
                          leading: Icon(Icons.alternate_email_rounded, color: Color(0xFFB91C1C)),
                          title: Text('Mentions Only', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 16)),
                          onTap: () {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Notifications set to Mentions Only')));
                          },
                        ),
                        ListTile(
                          leading: Icon(Icons.notifications_off_rounded, color: AppColors.textMuted),
                          title: Text('Mute', style: GoogleFonts.outfit(color: AppColors.textPrimary, fontSize: 16)),
                          onTap: () {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Community Muted')));
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          if (_community != null && _community!.inviteCode != null)
            IconButton(
              icon: Icon(Icons.share_rounded, color: AppColors.textPrimary),
              tooltip: 'Copy Invite Link',
              onPressed: () {
                final link = 'https://cerebr00.com/join-community?code=${_community!.inviteCode}';
                Clipboard.setData(ClipboardData(text: link));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('Invite link copied!', style: GoogleFonts.outfit()),
                  backgroundColor: Colors.green,
                ));
              },
            ),
          if (isOwner)
            IconButton(
              icon: Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: AppColors.surfaceLight,
                    title: Text('Delete Community', style: _outfit(20, FontWeight.bold, AppColors.textPrimary)),
                    content: Text('Are you sure?', style: _outfit(16, FontWeight.normal, AppColors.textSecondary)),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: TextStyle(color: AppColors.textPrimary))),
                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Delete', style: TextStyle(color: Colors.red))),
                    ],
                  ),
                );
                if (confirm == true) {
                  final success = await ApiService().deleteCommunity(id);
                  if (success && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Community deleted'), backgroundColor: Colors.green));
                    Navigator.pop(context);
                  } else if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete all channels first.'), backgroundColor: Colors.red));
                  }
                }
              },
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF7C3AED),
          indicatorWeight: 3,
          labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 15),
          unselectedLabelStyle: GoogleFonts.outfit(fontWeight: FontWeight.w400, fontSize: 15),
          labelColor: AppColors.textPrimary,
          unselectedLabelColor: AppColors.textMuted,
          tabs: [Tab(text: 'Channels'), Tab(text: 'Members')],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ── Channels Tab ───────────────────────────────────────────────
          Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                color: AppColors.surface,
                width: double.infinity,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${_channels.length} Channels', style: _outfit(15, FontWeight.w500, AppColors.textSecondary)),
                    if (isOwner)
                      GestureDetector(
                        onTap: () => _showCreateChannelDialog(id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)]),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(children: [
                            Icon(Icons.add, color: AppColors.textPrimary, size: 16),
                            SizedBox(width: 4),
                            Text('New Channel', style: _outfit(13, FontWeight.w600, AppColors.textPrimary)),
                          ]),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: _channels.length,
                  itemBuilder: (context, i) {
                    final ch = _channels[i];
                    final isVoice = ch['channel_type'] == 'voice';
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                      leading: Container(
                        width: 46, height: 46,
                        decoration: BoxDecoration(
                          color: isVoice ? const Color(0x2610B981) : const Color(0x267C3AED),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(isVoice ? Icons.volume_up_rounded : Icons.tag,
                            color: isVoice ? const Color(0xFF10B981) : const Color(0xFF7C3AED), size: 24),
                      ),
                      title: Text(ch['name'], style: _outfit(17, FontWeight.w600, AppColors.textPrimary)),
                      subtitle: Text(isVoice ? 'Voice Channel' : 'Text Channel', style: _outfit(13, FontWeight.w400, AppColors.textMuted)),
                      trailing: isOwner
                          ? PopupMenuButton<String>(
                              icon: Icon(Icons.more_vert, color: AppColors.textHint),
                              color: AppColors.surfaceLight,
                              onSelected: (val) async {
                                if (val == 'delete') {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      backgroundColor: AppColors.surfaceLight,
                                      title: Text('Delete Channel?', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
                                      content: Text('Are you sure you want to delete the channel "${ch['name']}"? This will delete all messages permanently.', style: GoogleFonts.outfit(color: Colors.white70)),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: const TextStyle(color: Colors.white54))),
                                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Delete', style: const TextStyle(color: Colors.red))),
                                      ],
                                    ),
                                  );
                                  if (confirm == true) {
                                    final ok = await ApiService().deleteCommunityChannel(ch['id'].toString());
                                    if (ok) _loadChannels();
                                  }
                                }
                              },
                              itemBuilder: (ctx) => [const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, color: Colors.red, size: 20), SizedBox(width: 8), Text('Delete', style: TextStyle(color: Colors.red))]))],
                            )
                          : Icon(Icons.chevron_right, color: AppColors.textHint),
                      onTap: () {
                        if (isVoice) {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => VoiceRoomScreen(roomName: ch['name'])));
                        } else {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => CommunityChatScreen(
                            channelId: ch['id'].toString(),
                            channelName: ch['name'],
                            communityId: id,
                          )));
                        }
                      },
                    );
                  },
                ),
              ),
            ],
          ),

          // ── Members Tab ────────────────────────────────────────────────
          _isLoadingMembers
              ? Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED)))
              : _members.isEmpty
                  ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.group_outlined, color: AppColors.textHint, size: 64),
                      SizedBox(height: 16),
                      Text('No members yet', style: _outfit(18, FontWeight.w600, AppColors.textMuted)),
                      SizedBox(height: 8),
                      Text('Invite people to join', style: _outfit(14, FontWeight.w400, AppColors.textHint)),
                    ]))
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _members.length,
                      itemBuilder: (context, i) {
                        final m = _members[i];
                        final name = m['name']?.toString() ?? 'Member';
                        final username = m['username']?.toString() ?? '';
                        final role = m['role']?.toString() ?? 'member';
                        final avatar = m['avatar_url']?.toString();
                        final isOwnerMember = role == 'owner';
                        final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                          leading: CircleAvatar(
                            radius: 26,
                            backgroundImage: avatar != null && avatar.length > 1 ? NetworkImage(avatar) : null,
                            backgroundColor: const Color(0xFF7C3AED),
                            child: avatar == null || avatar.length <= 1
                                ? Text(initial, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 18))
                                : null,
                          ),
                          title: Row(children: [
                            Text(name, style: _outfit(16, FontWeight.w600, AppColors.textPrimary)),
                            if (isOwnerMember) ...[
                              SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFB91C1C)]),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text('Owner', style: _outfit(10, FontWeight.w700, AppColors.textPrimary)),
                              ),
                            ],
                          ]),
                          subtitle: Text('@$username', style: _outfit(13, FontWeight.w400, AppColors.textMuted)),
                          trailing: Icon(Icons.chevron_right, color: AppColors.textHint),
                        );
                      },
                    ),
        ],
      ),
    );
  }
}
