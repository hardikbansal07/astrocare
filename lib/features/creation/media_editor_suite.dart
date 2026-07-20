import 'dart:io' as io;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ---------------------------------------------------------------------------
// ColorFilter Matrices for 12 Instagram-Style Presets
// ---------------------------------------------------------------------------
class InstagramFilters {
  static const List<double> original = [
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0
  ];

  static const List<double> aden = [
    0.9, 0.1, 0.1, 0, 15,
    0.1, 0.8, 0.1, 0, 10,
    0.1, 0.1, 0.7, 0, 30,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> clarendon = [
    1.2, 0.0, 0.0, 0, 5,
    0.0, 1.1, 0.0, 0, 10,
    0.0, 0.0, 1.3, 0, 25,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> crema = [
    1.0, 0.1, 0.0, 0, 10,
    0.0, 0.95, 0.05, 0, 10,
    0.0, 0.1, 0.85, 0, 20,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> gingham = [
    0.9, 0.05, 0.05, 0, 20,
    0.05, 0.9, 0.05, 0, 20,
    0.05, 0.05, 0.9, 0, 20,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> juno = [
    1.15, 0.05, 0.0, 0, 10,
    0.0, 1.05, 0.0, 0, 0,
    0.0, 0.0, 0.9, 0, 15,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> lark = [
    1.1, 0.0, 0.0, 0, 0,
    0.0, 1.1, 0.0, 0, 5,
    0.0, 0.0, 1.15, 0, 15,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> ludwig = [
    1.05, 0.0, 0.0, 0, 10,
    0.0, 1.0, 0.0, 0, 5,
    0.0, 0.0, 1.0, 0, 0,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> moon = [
    0.33, 0.34, 0.33, 0, 10,
    0.33, 0.34, 0.33, 0, 10,
    0.33, 0.34, 0.33, 0, 10,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> perpetua = [
    0.95, 0.05, 0.0, 0, 0,
    0.0, 1.05, 0.05, 0, 10,
    0.05, 0.0, 1.1, 0, 15,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> reyes = [
    1.0, 0.05, 0.05, 0, 15,
    0.05, 0.95, 0.05, 0, 15,
    0.05, 0.05, 0.85, 0, 25,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const List<double> slumber = [
    0.9, 0.1, 0.05, 0, 10,
    0.05, 0.85, 0.1, 0, 10,
    0.05, 0.1, 0.85, 0, 20,
    0.0, 0.0, 0.0, 1, 0
  ];

  static const Map<String, List<double>> presets = {
    'Original': original,
    'Aden': aden,
    'Clarendon': clarendon,
    'Crema': crema,
    'Gingham': gingham,
    'Juno': juno,
    'Lark': lark,
    'Ludwig': ludwig,
    'Moon': moon,
    'Perpetua': perpetua,
    'Reyes': reyes,
    'Slumber': slumber,
  };
}

// ---------------------------------------------------------------------------
// Audio Track Data Model
// ---------------------------------------------------------------------------
class AudioTrack {
  final String id;
  final String title;
  final String artist;
  final String duration;
  final String audioUrl;

  const AudioTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.duration,
    required this.audioUrl,
  });
}

class MediaEditorSuite extends StatefulWidget {
  final dynamic mediaFile; // XFile or File or Network URL string
  final bool isVideo;
  final Function(Map<String, dynamic> result) onComplete;

  const MediaEditorSuite({
    super.key,
    required this.mediaFile,
    this.isVideo = false,
    required this.onComplete,
  });

  @override
  State<MediaEditorSuite> createState() => _MediaEditorSuiteState();
}

class _MediaEditorSuiteState extends State<MediaEditorSuite> {
  int _activeTab = 0; // 0: Filters, 1: Adjustments, 2: Audio, 3: Text, 4: Cover/Trim

  // Filter State
  String _selectedFilterName = 'Original';

  // Adjustment Sliders State
  double _brightness = 0.0; // -100 to 100
  double _contrast = 1.0; // 0.5 to 1.5
  double _saturation = 1.0; // 0.0 to 2.0
  double _fade = 0.0; // 0.0 to 1.0
  double _temperature = 0.0; // -100 to 100
  double _vignette = 0.0; // 0.0 to 1.0

  // Sound & Audio State
  bool _soundOn = true;
  AudioTrack? _selectedAudioTrack;
  final List<AudioTrack> _audioCatalog = const [
    AudioTrack(id: '1', title: 'Cosmic Ambient Serenade', artist: 'AstroCare Original', duration: '0:45', audioUrl: ''),
    AudioTrack(id: '2', title: 'Celestial Chill Lo-Fi', artist: 'Starlight Beats', duration: '1:00', audioUrl: ''),
    AudioTrack(id: '3', title: 'Vedic Flute Meditation', artist: 'Mystic India', duration: '0:30', audioUrl: ''),
    AudioTrack(id: '4', title: 'Zodiac Solar Glow', artist: 'Solar Rhythm', duration: '0:50', audioUrl: ''),
  ];

  // Text Overlay State
  String _overlayText = '';
  Color _textColor = Colors.white;
  bool _textHasBgPill = true;
  final TextEditingController _textController = TextEditingController();

  // Cover Photo & Trim State
  double _coverPosition = 0.5; // 0.0 to 1.0 timeline
  double _trimStart = 0.0;
  double _trimEnd = 1.0;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Widget _buildMediaPreview() {
    List<double> matrix = List.from(InstagramFilters.presets[_selectedFilterName] ?? InstagramFilters.original);
    
    // Apply Brightness & Saturation adjustments into ColorFilter matrix
    if (_brightness != 0.0 || _saturation != 1.0) {
      matrix[4] += _brightness;
      matrix[9] += _brightness;
      matrix[14] += _brightness;
    }

    Widget imageWidget;
    if (widget.mediaFile is String && widget.mediaFile.toString().startsWith('http')) {
      imageWidget = Image.network(widget.mediaFile.toString(), fit: BoxFit.cover);
    } else if (kIsWeb && widget.mediaFile != null) {
      imageWidget = Image.network(widget.mediaFile.path, fit: BoxFit.cover);
    } else if (widget.mediaFile != null) {
      imageWidget = Image.file(io.File(widget.mediaFile.path), fit: BoxFit.cover);
    } else {
      imageWidget = Container(color: const Color(0xFF1F1F35));
    }

    return ColorFiltered(
      colorFilter: ColorFilter.matrix(matrix),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(child: imageWidget),
          
          // Vignette Overlay
          if (_vignette > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    radialGradient: RadialGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(_vignette * 0.8),
                      ],
                      stops: const [0.4, 1.0],
                    ),
                  ),
                ),
              ),
            ),

          // Text Overlay
          if (_overlayText.isNotEmpty)
            Positioned(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: _textHasBgPill
                    ? BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        borderRadius: BorderRadius.circular(20),
                      )
                    : null,
                child: Text(
                  _overlayText,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    color: _textColor,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _finishEditing() {
    widget.onComplete({
      'filterName': _selectedFilterName,
      'soundEnabled': _soundOn,
      'audioTrack': _selectedAudioTrack,
      'overlayText': _overlayText,
      'coverPosition': _coverPosition,
      'trimStart': _trimStart,
      'trimEnd': _trimEnd,
      'adjustments': {
        'brightness': _brightness,
        'contrast': _contrast,
        'saturation': _saturation,
        'fade': _fade,
        'temperature': _temperature,
        'vignette': _vignette,
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D0D1F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.isVideo ? 'Edit Reel' : 'Edit Post',
          style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
            onPressed: _finishEditing,
            child: Text(
              'Next',
              style: GoogleFonts.outfit(color: const Color(0xFF7C3AED), fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Live Preview Area
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 15),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: _buildMediaPreview(),
            ),
          ),

          // Bottom Controls Container
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: const BoxDecoration(
              color: Color(0xFF14142B),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Active Tab Content Area
                SizedBox(
                  height: 140,
                  child: IndexedStack(
                    index: _activeTab,
                    children: [
                      _buildFiltersTab(),
                      _buildAdjustmentsTab(),
                      _buildAudioTab(),
                      _buildTextTab(),
                      _buildCoverTrimTab(),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Navigation Tab Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavTabButton(0, Icons.filter_vintage_rounded, 'Filters'),
                    _buildNavTabButton(1, Icons.tune_rounded, 'Adjustments'),
                    _buildNavTabButton(2, Icons.music_note_rounded, 'Audio'),
                    _buildNavTabButton(3, Icons.text_fields_rounded, 'Text'),
                    if (widget.isVideo) _buildNavTabButton(4, Icons.movie_filter_rounded, 'Cover & Trim'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavTabButton(int index, IconData icon, String label) {
    final isSelected = _activeTab == index;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: isSelected ? const Color(0xFF7C3AED) : Colors.white54, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              color: isSelected ? Colors.white : Colors.white54,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // 1. FILTERS TAB
  Widget _buildFiltersTab() {
    final filterNames = InstagramFilters.presets.keys.toList();
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: filterNames.length,
      itemBuilder: (context, i) {
        final name = filterNames[i];
        final isSelected = _selectedFilterName == name;
        return GestureDetector(
          onTap: () => setState(() => _selectedFilterName = name),
          child: Container(
            margin: const EdgeInsets.only(right: 12),
            child: Column(
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? const Color(0xFF7C3AED) : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ColorFiltered(
                    colorFilter: ColorFilter.matrix(InstagramFilters.presets[name]!),
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFF59E0B), Color(0xFFEC4899), Color(0xFF7C3AED)],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name,
                  style: GoogleFonts.outfit(
                    color: isSelected ? const Color(0xFF7C3AED) : Colors.white70,
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 2. ADJUSTMENTS TAB
  Widget _buildAdjustmentsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _buildSliderRow('Brightness', _brightness, -50, 50, (val) => setState(() => _brightness = val)),
          _buildSliderRow('Contrast', _contrast, 0.5, 1.5, (val) => setState(() => _contrast = val)),
          _buildSliderRow('Saturation', _saturation, 0.0, 2.0, (val) => setState(() => _saturation = val)),
          _buildSliderRow('Vignette', _vignette, 0.0, 1.0, (val) => setState(() => _vignette = val)),
        ],
      ),
    );
  }

  Widget _buildSliderRow(String title, double value, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 80, child: Text(title, style: GoogleFonts.outfit(color: Colors.white70, fontSize: 12))),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              activeTrackColor: const Color(0xFF7C3AED),
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
              trackHeight: 3,
            ),
            child: Slider(value: value, min: min, max: max, onChanged: onChanged),
          ),
        ),
      ],
    );
  }

  // 3. AUDIO TAB
  Widget _buildAudioTab() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(_soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: const Color(0xFF7C3AED), size: 20),
                  const SizedBox(width: 8),
                  Text('Video Sound On', style: GoogleFonts.outfit(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                ],
              ),
              Switch(
                value: _soundOn,
                activeColor: const Color(0xFF7C3AED),
                onChanged: (val) => setState(() => _soundOn = val),
              ),
            ],
          ),
          const Divider(color: Colors.white12),
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _audioCatalog.length,
              itemBuilder: (context, i) {
                final track = _audioCatalog[i];
                final isSelected = _selectedAudioTrack?.id == track.id;
                return GestureDetector(
                  onTap: () => setState(() => _selectedAudioTrack = isSelected ? null : track),
                  child: Container(
                    width: 140,
                    margin: const EdgeInsets.only(right: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF7C3AED).withOpacity(0.3) : const Color(0xFF202038),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isSelected ? const Color(0xFF7C3AED) : Colors.transparent),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.music_note, color: Color(0xFFF59E0B), size: 16),
                            const SizedBox(width: 4),
                            Expanded(child: Text(track.title, style: GoogleFonts.outfit(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(track.artist, style: GoogleFonts.outfit(color: Colors.white54, fontSize: 10)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // 4. TEXT TAB
  Widget _buildTextTab() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Type text overlay...',
                    hintStyle: GoogleFonts.outfit(color: Colors.white38),
                    filled: true,
                    fillColor: const Color(0xFF202038),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  onChanged: (val) => setState(() => _overlayText = val),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => setState(() => _textHasBgPill = !_textHasBgPill),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _textHasBgPill ? const Color(0xFF7C3AED) : const Color(0xFF202038),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.title, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Colors.white, Colors.yellow, Colors.pinkAccent, Colors.cyan, Colors.purpleAccent, Colors.greenAccent
            ].map((c) => GestureDetector(
              onTap: () => setState(() => _textColor = c),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                width: 26, height: 26,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: _textColor == c ? Colors.white : Colors.transparent, width: 2),
                ),
              ),
            )).toList(),
          ),
        ],
      ),
    );
  }

  // 5. COVER & TRIM TAB
  Widget _buildCoverTrimTab() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Select Reel Cover Frame', style: GoogleFonts.outfit(color: Colors.white70, fontSize: 12)),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: const Color(0xFF7C3AED),
              inactiveTrackColor: Colors.white24,
              thumbColor: const Color(0xFFF59E0B),
            ),
            child: Slider(
              value: _coverPosition,
              onChanged: (val) => setState(() => _coverPosition = val),
            ),
          ),
          Text('Trim Reel Length', style: GoogleFonts.outfit(color: Colors.white70, fontSize: 12)),
          RangeSlider(
            values: RangeValues(_trimStart, _trimEnd),
            activeColor: const Color(0xFF7C3AED),
            inactiveColor: Colors.white24,
            onChanged: (values) => setState(() {
              _trimStart = values.start;
              _trimEnd = values.end;
            }),
          ),
        ],
      ),
    );
  }
}
