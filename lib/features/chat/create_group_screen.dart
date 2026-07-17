import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/api_service.dart';
import '../../data/models/models.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final TextEditingController _nameController = TextEditingController();
  final List<String> _selectedUserIds = [];
  List<UserModel> _allAvailableUsers = [];
  List<UserModel> _searchResults = [];
  bool _isLoading = false;
  bool _isSearchingApi = false;
  bool _isCreating = false;
  String _searchQuery = '';
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _loadInitialUsers();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialUsers() async {
    setState(() => _isLoading = true);
    try {
      final matches = await ApiService().fetchMatches();
      final chatRooms = await ApiService().fetchChatRooms();
      
      final List<UserModel> list = [];
      // Add matches
      for (final m in matches) {
        if (!list.any((u) => u.id == m.user.id)) {
          list.add(m.user);
        }
      }
      // Add chat room contacts
      for (final room in chatRooms) {
        for (final p in room.participants) {
          if (!list.any((u) => u.id == p.id)) {
            list.add(p);
          }
        }
      }

      setState(() {
        _allAvailableUsers = list;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
    });

    _debounceTimer?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearchingApi = false;
      });
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      if (mounted) setState(() => _isSearchingApi = true);
      try {
        final apiResults = await ApiService().searchUsers(query);
        if (mounted) {
          setState(() {
            _searchResults = apiResults;
            _isSearchingApi = false;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _isSearchingApi = false);
      }
    });
  }

  TextStyle _outfit(double size, FontWeight weight, Color color) =>
      GoogleFonts.outfit(fontSize: size, fontWeight: weight, color: color);

  Future<void> _handleCreateGroup() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please enter a group name', style: _outfit(14, FontWeight.w500, Colors.white)),
          backgroundColor: AppColors.accentRed,
        ),
      );
      return;
    }
    if (_selectedUserIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please select at least 1 member', style: _outfit(14, FontWeight.w500, Colors.white)),
          backgroundColor: AppColors.accentRed,
        ),
      );
      return;
    }

    setState(() => _isCreating = true);
    try {
      final group = await ApiService().createGroup(name, _selectedUserIds);
      if (group != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Group "$name" created successfully!', style: _outfit(14, FontWeight.w500, Colors.white)),
              backgroundColor: AppColors.onlineGreen,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        throw Exception('Group creation returned null');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create group: $e', style: _outfit(14, FontWeight.w500, Colors.white)),
            backgroundColor: AppColors.accentRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Filter local users by query
    final localFiltered = _allAvailableUsers.where((u) {
      final q = _searchQuery.toLowerCase();
      return u.name.toLowerCase().contains(q) || u.handle.toLowerCase().contains(q);
    }).toList();

    // Merge both lists, ensuring uniqueness by ID
    final Set<String> uniqueIds = {};
    final List<UserModel> finalDisplayList = [];

    for (final u in localFiltered) {
      if (uniqueIds.add(u.id)) {
        finalDisplayList.add(u);
      }
    }
    for (final u in _searchResults) {
      if (uniqueIds.add(u.id)) {
        finalDisplayList.add(u);
      }
    }

    return Scaffold(
      drawerEnableOpenDragGesture: false,
      endDrawerEnableOpenDragGesture: false,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Create New Group', style: _outfit(22, FontWeight.w700, AppColors.textPrimary)),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 15),
                    // Group Name Input
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.surface,
                          child: Icon(Icons.groups_rounded, color: AppColors.textSecondary, size: 28),
                        ),
                        SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _nameController,
                            style: _outfit(16, FontWeight.w500, AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Group Name',
                              labelStyle: _outfit(14, FontWeight.w400, AppColors.textSecondary),
                              hintText: 'Enter group name...',
                              hintStyle: _outfit(14, FontWeight.w400, AppColors.textMuted),
                              floatingLabelStyle: _outfit(14, FontWeight.w600, AppColors.accentPurple),
                              focusedBorder: UnderlineInputBorder(
                                borderSide: BorderSide(color: AppColors.accentPurple, width: 2),
                              ),
                              enabledBorder: UnderlineInputBorder(
                                borderSide: BorderSide(color: AppColors.border, width: 1),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 35),
                    Text(
                      'Select Group Members',
                      style: _outfit(16, FontWeight.w700, AppColors.textPrimary),
                    ),
                    SizedBox(height: 10),
                    // Search bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border, width: 1),
                      ),
                      child: TextField(
                        style: _outfit(14, FontWeight.w500, AppColors.textPrimary),
                        decoration: InputDecoration(
                          icon: Icon(Icons.search_rounded, color: AppColors.textSecondary, size: 20),
                          hintText: 'Search friends...',
                          hintStyle: _outfit(14, FontWeight.w400, AppColors.textMuted),
                          border: InputBorder.none,
                        ),
                        onChanged: _onSearchChanged,
                      ),
                    ),
                    SizedBox(height: 20),
                    if (_isLoading)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentPurple),
                          ),
                        ),
                      )
                    else if (finalDisplayList.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Text(
                            _isSearchingApi ? 'Searching...' : 'No users found.',
                            style: _outfit(14, FontWeight.w400, AppColors.textSecondary),
                          ),
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: finalDisplayList.length,
                        itemBuilder: (context, index) {
                          final user = finalDisplayList[index];
                          final isSelected = _selectedUserIds.contains(user.id);
                          final initials = user.name.isNotEmpty
                              ? user.name[0].toUpperCase()
                              : '?';
                          
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isSelected) {
                                  _selectedUserIds.remove(user.id);
                                } else {
                                  _selectedUserIds.add(user.id);
                                }
                              });
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isSelected ? AppColors.accentPurple : AppColors.border,
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: AppColors.border,
                                    child: Text(
                                      initials,
                                      style: _outfit(16, FontWeight.w700, AppColors.textPrimary),
                                    ),
                                  ),
                                  SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user.name,
                                          style: _outfit(15, FontWeight.w600, AppColors.textPrimary),
                                        ),
                                        SizedBox(height: 3),
                                        Text(
                                          user.handle,
                                          style: _outfit(12, FontWeight.w400, AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Checkbox(
                                    value: isSelected,
                                    activeColor: AppColors.accentPurple,
                                    onChanged: (val) {
                                      setState(() {
                                        if (val == true) {
                                          _selectedUserIds.add(user.id);
                                        } else {
                                          _selectedUserIds.remove(user.id);
                                        }
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
            // Bottom Action Button
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.background,
                border: Border(top: BorderSide(color: AppColors.border, width: 1)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isCreating ? null : _handleCreateGroup,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.accentPurple, AppColors.accentRed],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Container(
                      alignment: Alignment.center,
                      child: _isCreating
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              'Create Group (${_selectedUserIds.length} Selected)',
                              style: _outfit(16, FontWeight.w700, Colors.white),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
