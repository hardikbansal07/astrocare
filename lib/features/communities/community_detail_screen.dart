import 'package:flutter/material.dart';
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

class _CommunityDetailScreenState extends State<CommunityDetailScreen> {
  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  List<Map<String, dynamic>> _channels = [];
  CommunityModel? _community;
  bool _isLoadingComm = true;

  @override
  void initState() {
    super.initState();
    _loadCommunityDetails();
    _loadChannels();
  }

  Future<void> _loadCommunityDetails() async {
    final id = widget.communityData?['id'] ?? '';
    if (id.isEmpty) return;
    
    final list = await ApiService().fetchCommunities();
    // Use firstWhere or find element
    CommunityModel? match;
    for (var c in list) {
      if (c.id == id) {
        match = c;
        break;
      }
    }
    if (mounted) {
      setState(() {
        _community = match;
        _isLoadingComm = false;
      });
    }
  }

  Future<void> _loadChannels() async {
    final id = widget.communityData?['id'] ?? '';
    if (id.isEmpty) return;
    
    final channels = await ApiService().fetchCommunityChannels(id);
    if (mounted) {
      setState(() {
        _channels = channels;
      });
    }
  }

  Future<void> _showCreateChannelDialog(String communityId) async {
    final nameController = TextEditingController();
    String type = 'text';

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: Text('Create Channel', style: _outfit(20, FontWeight.bold, Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Channel Name',
                  hintStyle: const TextStyle(color: Colors.white54),
                  filled: true,
                  fillColor: const Color(0xFF141414),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: RadioListTile<String>(
                      title: Text('Text', style: _outfit(14, FontWeight.normal, Colors.white)),
                      value: 'text',
                      groupValue: type,
                      onChanged: (val) => setDialogState(() => type = val!),
                      activeColor: const Color(0xFF7C3AED),
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<String>(
                      title: Text('Voice', style: _outfit(14, FontWeight.normal, Colors.white)),
                      value: 'voice',
                      groupValue: type,
                      onChanged: (val) => setDialogState(() => type = val!),
                      activeColor: const Color(0xFF7C3AED),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel', style: TextStyle(color: Colors.white))),
            TextButton(
              onPressed: () async {
                if (nameController.text.trim().isEmpty) return;
                final success = await ApiService().createCommunityChannel(communityId, nameController.text.trim(), type);
                Navigator.pop(ctx, success);
              },
              child: const Text('Create', style: TextStyle(color: Color(0xFF7C3AED))),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      _loadChannels();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.communityData?['name'] ?? 'Community';
    final ownerId = widget.communityData?['ownerId'] ?? '';
    final id = widget.communityData?['id'] ?? '';
    final isOwner = ownerId == ApiService().currentUser?.id;

    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141414),
        elevation: 0,
        title: Text(title, style: _outfit(20, FontWeight.w800, Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_community != null && _community!.inviteCode != null)
            IconButton(
              icon: const Icon(Icons.share_rounded, color: Colors.white),
              tooltip: 'Copy Invite Link',
              onPressed: () {
                final link = 'https://astrocare.app/join-community?code=${_community!.inviteCode}';
                Clipboard.setData(ClipboardData(text: link));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Invite link copied: $link'),
                    backgroundColor: Colors.green,
                  ),
                );
              },
            ),
          if (isOwner)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: const Color(0xFF1E1E1E),
                    title: Text('Delete Community', style: _outfit(20, FontWeight.bold, Colors.white)),
                    content: Text('Are you sure you want to delete this community?', style: _outfit(16, FontWeight.normal, Colors.white70)),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel', style: TextStyle(color: Colors.white))),
                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
                    ],
                  ),
                );
                
                if (confirm == true) {
                  final success = await ApiService().deleteCommunity(id);
                  if (success && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Community deleted'), backgroundColor: Colors.green));
                    Navigator.pop(context);
                  } else if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to delete. Please delete all channels first.'), backgroundColor: Colors.red));
                  }
                }
              },
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            color: const Color(0xFF141414),
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Welcome to $title!', style: _outfit(16, FontWeight.w500, const Color(0xFF9CA3AF))),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Channels', style: _outfit(22, FontWeight.w800, Colors.white)),
                    if (isOwner)
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline, color: Color(0xFF7C3AED)),
                        onPressed: () => _showCreateChannelDialog(id),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: _channels.length,
              itemBuilder: (context, index) {
                final ch = _channels[index];
                final isVoice = ch['channel_type'] == 'voice';
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  leading: Icon(
                    isVoice ? Icons.volume_up_rounded : Icons.tag,
                    color: isVoice ? const Color(0xFF10B981) : const Color(0xFF9CA3AF),
                    size: 28,
                  ),
                  title: Text(ch['name'], style: _outfit(18, FontWeight.w600, Colors.white)),
                  subtitle: Text(isVoice ? 'Voice Channel' : 'Text Channel', style: _outfit(13, FontWeight.w400, const Color(0xFF6B7280))),
                  trailing: isOwner
                      ? PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert, color: Color(0xFF4B5563)),
                          color: const Color(0xFF1E1E1E),
                          onSelected: (val) async {
                            if (val == 'delete') {
                              final success = await ApiService().deleteCommunityChannel(ch['id'].toString());
                              if (success) _loadChannels();
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete, color: Colors.red, size: 20),
                                  SizedBox(width: 8),
                                  Text('Delete Channel', style: TextStyle(color: Colors.red)),
                                ],
                              ),
                            )
                          ],
                        )
                      : const Icon(Icons.chevron_right, color: Color(0xFF4B5563)),
                  onTap: () {
                    if (isVoice) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VoiceRoomScreen(roomName: ch['name']),
                        ),
                      );
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CommunityChatScreen(
                            channelId: ch['id'].toString(),
                            channelName: ch['name'],
                            communityId: id,
                          ),
                        ),
                      );
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
