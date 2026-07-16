// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:astrocare_app/core/theme/app_colors.dart';

Future<String?> captureWebcamPhoto(BuildContext context) async {
  final viewId = 'webcam-preview-${DateTime.now().millisecondsSinceEpoch}';
  
  final videoElement = html.VideoElement()
    ..autoplay = true
    ..style.width = '100%'
    ..style.height = '100%'
    ..style.objectFit = 'cover'
    ..style.borderRadius = '16px'
    ..setAttribute('playsinline', 'true');

  html.MediaStream? localStream;

  // Register the element view factory
  ui_web.platformViewRegistry.registerViewFactory(
    viewId,
    (int id) => videoElement,
  );

  // Attempt to request webcam access
  try {
    localStream = await html.window.navigator.mediaDevices?.getUserMedia({'video': true});
    videoElement.srcObject = localStream;
  } catch (e) {
    debugPrint('Webcam access error: $e');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cannot access webcam. Please check permissions.', style: GoogleFonts.outfit()),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
    return null;
  }

  // Show dialog
  final result = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return Dialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          width: 420,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Take Profile Photo',
                    style: GoogleFonts.outfit(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 18,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: AppColors.textSecondary),
                    onPressed: () {
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Camera frame
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border, width: 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: HtmlElementView(viewType: viewId),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                      },
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.outfit(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      onPressed: () {
                        try {
                          // Draw frame to canvas
                          final width = videoElement.videoWidth > 0 ? videoElement.videoWidth : 640;
                          final height = videoElement.videoHeight > 0 ? videoElement.videoHeight : 480;
                          
                          // Make it square
                          final size = width < height ? width : height;
                          final startX = (width - size) ~/ 2;
                          final startY = (height - size) ~/ 2;

                          final canvas = html.CanvasElement(width: 400, height: 400);
                          final ctx2d = canvas.context2D;
                          ctx2d.drawImageScaledFromSource(
                            videoElement,
                            startX, startY, size, size,
                            0, 0, 400, 400,
                          );

                          // Export to data URL
                          final dataUrl = canvas.toDataUrl('image/jpeg', 0.85);
                          Navigator.pop(ctx, dataUrl);
                        } catch (err) {
                          debugPrint('Capture error: $err');
                          Navigator.pop(ctx);
                        }
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Capture',
                            style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  // Stop camera tracks to turn off camera light
  localStream?.getTracks().forEach((track) {
    track.stop();
  });

  return result;
}
