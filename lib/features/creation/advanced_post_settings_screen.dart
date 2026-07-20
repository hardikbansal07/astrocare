import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';

class AdvancedPostSettingsScreen extends StatefulWidget {
  final String initialCaption;
  final Function(Map<String, dynamic> metadata) onPublish;

  const AdvancedPostSettingsScreen({
    super.key,
    this.initialCaption = '',
    required this.onPublish,
  });

  @override
  State<AdvancedPostSettingsScreen> createState() => _AdvancedPostSettingsScreenState();
}

class _AdvancedPostSettingsScreenState extends State<AdvancedPostSettingsScreen> {
  late TextEditingController _captionController;
  String? _selectedLocation;
  List<String> _collaborators = [];

  // Advanced Privacy Switches
  bool _hideLikesCount = false;
  bool _disableComments = false;
  bool _isAdvancedExpanded = false;

  final List<String> _locationSuggestions = const [
    'Mumbai, Maharashtra',
    'Delhi, India',
    'Bengaluru, Karnataka',
    'Goa, India',
    'New York, USA',
    'London, UK',
  ];

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController(text: widget.initialCaption);
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  void _showLocationPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF14142B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Add Location', style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ..._locationSuggestions.map((loc) => ListTile(
                leading: const Icon(Icons.location_on_outlined, color: Color(0xFF7C3AED)),
                title: Text(loc, style: GoogleFonts.outfit(color: Colors.white)),
                onTap: () {
                  setState(() => _selectedLocation = loc);
                  Navigator.pop(context);
                },
              )),
            ],
          ),
        );
      },
    );
  }

  void _showCollaboratorsPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF14142B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Add Collaborator', style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              TextField(
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search username...',
                  hintStyle: GoogleFonts.outfit(color: Colors.white38),
                  filled: true,
                  fillColor: const Color(0xFF202040),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  prefixIcon: const Icon(Icons.search, color: Colors.white38),
                ),
                onSubmitted: (val) {
                  if (val.trim().isNotEmpty) {
                    setState(() => _collaborators.add(val.trim()));
                    Navigator.pop(context);
                  }
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService().currentUser;
    final username = user?.handle ?? 'user';
    final userAvatar = user?.avatarUrl ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF121216),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121216),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('New Post', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          TextButton(
            onPressed: () {
              widget.onPublish({
                'caption': _captionController.text.trim(),
                'location': _selectedLocation,
                'collaborators': _collaborators,
                'hideLikesCount': _hideLikesCount,
                'disableComments': _disableComments,
              });
            },
            child: Text(
              'Share',
              style: GoogleFonts.outfit(color: const Color(0xFF7C3AED), fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User Header
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFF202040),
                  backgroundImage: userAvatar.startsWith('http') ? NetworkImage(userAvatar) : null,
                  child: userAvatar.isEmpty ? const Icon(Icons.person, color: Colors.white70) : null,
                ),
                const SizedBox(width: 12),
                Text(
                  username.startsWith('@') ? username : '@$username',
                  style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Caption Text Area with Character Counter & Emoji
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1B1B22),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  TextField(
                    controller: _captionController,
                    maxLines: 5,
                    style: GoogleFonts.outfit(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Write a caption...',
                      hintStyle: GoogleFonts.outfit(color: Colors.white38),
                      border: InputBorder.none,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.sentiment_satisfied_alt_rounded, color: Colors.white54),
                        onPressed: () {
                          _captionController.text += ' ✨';
                          setState(() {});
                        },
                      ),
                      Text(
                        '${_captionController.text.length}/2,200',
                        style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Divider(color: Colors.white10),

            // Add Location Row
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on_outlined, color: Colors.white),
              title: Text(
                _selectedLocation ?? 'Add location',
                style: GoogleFonts.outfit(
                  color: _selectedLocation != null ? const Color(0xFF7C3AED) : Colors.white70,
                  fontSize: 15,
                  fontWeight: _selectedLocation != null ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white38),
              onTap: _showLocationPicker,
            ),

            const Divider(color: Colors.white10),

            // Add Collaborators Row
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_add_alt_outlined, color: Colors.white),
              title: Text(
                _collaborators.isNotEmpty ? 'Collaborators: ${_collaborators.join(", ")}' : 'Add collaborators',
                style: GoogleFonts.outfit(
                  color: _collaborators.isNotEmpty ? const Color(0xFF7C3AED) : Colors.white70,
                  fontSize: 15,
                  fontWeight: _collaborators.isNotEmpty ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white38),
              onTap: _showCollaboratorsPicker,
            ),

            const Divider(color: Colors.white10),
            const SizedBox(height: 16),

            // Advanced Settings Accordion Header
            GestureDetector(
              onTap: () => setState(() => _isAdvancedExpanded = !_isAdvancedExpanded),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Advanced settings', style: GoogleFonts.outfit(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  Icon(
                    _isAdvancedExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: Colors.white70,
                  ),
                ],
              ),
            ),

            if (_isAdvancedExpanded) ...[
              const SizedBox(height: 16),

              // Switch 1: Hide Like and View Counts
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Hide like and view counts on this post',
                          style: GoogleFonts.outfit(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Switch(
                        value: _hideLikesCount,
                        activeColor: const Color(0xFF7C3AED),
                        onChanged: (val) => setState(() => _hideLikesCount = val),
                      ),
                    ],
                  ),
                  Text(
                    'Only you will see the total number of likes and views on this post. You can change this later from the post menu.',
                    style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12, height: 1.3),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Switch 2: Turn off commenting
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Turn off commenting',
                          style: GoogleFonts.outfit(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Switch(
                        value: _disableComments,
                        activeColor: const Color(0xFF7C3AED),
                        onChanged: (val) => setState(() => _disableComments = val),
                      ),
                    ],
                  ),
                  Text(
                    'You can change this later from the ... menu at the top of your post.',
                    style: GoogleFonts.outfit(color: Colors.white38, fontSize: 12, height: 1.3),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
