import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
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
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text('Create Community', style: _outfit(20, FontWeight.w700, AppColors.textPrimary)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary),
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
                  color: AppColors.surfaceLight,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF333333)),
                ),
                child: Icon(Icons.camera_alt, color: AppColors.textMuted, size: 32),
              ),
            ),
            SizedBox(height: 12),
            Center(
              child: Text('Upload Icon', style: _outfit(14, FontWeight.w500, const Color(0xFFB91C1C))),
            ),
            SizedBox(height: 40),
            Text('Community Name', style: _outfit(14, FontWeight.w500, AppColors.textSecondary)),
            SizedBox(height: 8),
            TextField(
              controller: _nameController,
              style: _outfit(16, FontWeight.w500, AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'e.g. Flutter Devs',
                hintStyle: _outfit(16, FontWeight.w500, AppColors.textHint),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            SizedBox(height: 24),
            Text('Description', style: _outfit(14, FontWeight.w500, AppColors.textSecondary)),
            SizedBox(height: 8),
            TextField(
              controller: _descController,
              maxLines: 4,
              style: _outfit(16, FontWeight.w500, AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'What is this community about?',
                hintStyle: _outfit(16, FontWeight.w500, AppColors.textHint),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Privacy Settings', style: _outfit(14, FontWeight.w500, AppColors.textSecondary)),
                    SizedBox(height: 4),
                    Text(
                      _isPrivate 
                          ? 'Private (Joinable via invite link only)' 
                          : 'Public (Anyone can find and join)',
                      style: _outfit(12, FontWeight.w400, AppColors.textMuted),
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
                  inactiveTrackColor: AppColors.surface,
                ),
              ],
            ),
            SizedBox(height: 40),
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
                      SnackBar(content: Text('Community created successfully!'), backgroundColor: Colors.green),
                    );
                    Navigator.pop(context, true); // return true to refresh
                  } else if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to create community'), backgroundColor: Colors.red),
                    );
                  }
                },
                child: _isLoading 
                    ? CircularProgressIndicator(color: AppColors.textPrimary)
                    : Text('Create Community', style: _outfit(16, FontWeight.w700, AppColors.textPrimary)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
