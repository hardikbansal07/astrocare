import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/services/api_service.dart';

class CreateCommunityScreen extends StatefulWidget {
  const CreateCommunityScreen({super.key});

  @override
  State<CreateCommunityScreen> createState() => _CreateCommunityScreenState();
}

class _CreateCommunityScreenState extends State<CreateCommunityScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  bool _isLoading = false;

  bool _isPrivate = false;

  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080808),
        elevation: 0,
        title: Text('Create Community', style: _outfit(20, FontWeight.w700, Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF333333)),
                ),
                child: const Icon(Icons.camera_alt, color: Colors.white54, size: 32),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text('Upload Icon', style: _outfit(14, FontWeight.w500, const Color(0xFFB91C1C))),
            ),
            const SizedBox(height: 40),
            Text('Community Name', style: _outfit(14, FontWeight.w500, const Color(0xFF9CA3AF))),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              style: _outfit(16, FontWeight.w500, Colors.white),
              decoration: InputDecoration(
                hintText: 'e.g. Flutter Devs',
                hintStyle: _outfit(16, FontWeight.w500, const Color(0xFF4B5563)),
                filled: true,
                fillColor: const Color(0xFF141414),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 24),
            Text('Description', style: _outfit(14, FontWeight.w500, const Color(0xFF9CA3AF))),
            const SizedBox(height: 8),
            TextField(
              controller: _descController,
              maxLines: 4,
              style: _outfit(16, FontWeight.w500, Colors.white),
              decoration: InputDecoration(
                hintText: 'What is this community about?',
                hintStyle: _outfit(16, FontWeight.w500, const Color(0xFF4B5563)),
                filled: true,
                fillColor: const Color(0xFF141414),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Privacy Settings', style: _outfit(14, FontWeight.w500, const Color(0xFF9CA3AF))),
                    const SizedBox(height: 4),
                    Text(
                      _isPrivate 
                          ? 'Private (Joinable via invite link only)' 
                          : 'Public (Anyone can find and join)',
                      style: _outfit(12, FontWeight.w400, Colors.white54),
                    ),
                  ],
                ),
                Switch(
                  value: _isPrivate,
                  onChanged: (val) {
                    setState(() {
                      _isPrivate = val;
                    });
                  },
                  activeColor: const Color(0xFFB91C1C),
                  activeTrackColor: const Color(0xFFB91C1C).withOpacity(0.3),
                  inactiveThumbColor: Colors.grey,
                  inactiveTrackColor: const Color(0xFF141414),
                ),
              ],
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB91C1C),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isLoading ? null : () async {
                  if (_nameController.text.trim().isEmpty) return;
                  
                  setState(() => _isLoading = true);
                  final success = await ApiService().createCommunity(
                    _nameController.text.trim(),
                    _descController.text.trim(),
                    isPrivate: _isPrivate,
                  );
                  setState(() => _isLoading = false);
                  
                  if (success && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Community created successfully!'), backgroundColor: Colors.green),
                    );
                    Navigator.pop(context, true); // return true to refresh
                  } else if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to create community'), backgroundColor: Colors.red),
                    );
                  }
                },
                child: _isLoading 
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text('Create Community', style: _outfit(16, FontWeight.w700, Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
