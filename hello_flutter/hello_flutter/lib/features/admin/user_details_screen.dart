import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import '../../core/theme.dart';
import '../../services/auth_service.dart';

class UserDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const UserDetailsScreen({super.key, required this.user});

  @override
  State<UserDetailsScreen> createState() => _UserDetailsScreenState();
}

class _UserDetailsScreenState extends State<UserDetailsScreen> {
  final AuthService _authService = AuthService();
  final ImagePicker _picker = ImagePicker();
  
  List<ScreenPermission> _permissions = [];
  bool _isLoading = true;
  bool _isDeleting = false;
  bool _isUploading = false;
  
  // Local state for immediate updates
  String? _profileImageBase64;
  late Map<String, dynamic> _currentUserData;

  // Define available screens to manage
  final List<Map<String, String>> _manageableScreens = [
    {'id': 'cp99', 'name': 'CP-99 Form'},
    {'id': 'cp100', 'name': 'CP-100 Form'},
    {'id': 'cp102', 'name': 'CP-102 Remittance Report'},
    {'id': 'remittance', 'name': 'Remittance Form'},
    {'id': 'comparison', 'name': 'Comparison Tool'},
    {'id': 'reconciliation', 'name': 'Reconciliation Dashboard'},
    {'id': 'entry_update', 'name': 'Can Update Entries'},
  ];

  @override
  void initState() {
    super.initState();
    _currentUserData = widget.user;
    _profileImageBase64 = widget.user['profile_image'];
    _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    setState(() => _isLoading = true);
    final perms = await _authService.getUserPermissions(widget.user['id']);
    if (mounted) {
      setState(() {
        _permissions = perms;
        _isLoading = false;
      });
    }
  }

  Future<void> _pickAndUploadImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 70,
      );

      if (image != null) {
        setState(() => _isUploading = true);
        
        final bytes = await image.readAsBytes();
        final base64Image = base64Encode(bytes);

        final success = await _authService.updateUser(
          userId: widget.user['id'],
          profileImage: base64Image,
        );

        if (mounted) {
          setState(() {
            _isUploading = false;
            if (success) {
              _profileImageBase64 = base64Image;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Profile photo updated')),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Failed to update photo')),
              );
            }
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking image: $e')),
        );
      }
    }
  }

  Future<void> _togglePermission(String screenId, bool value) async {
    // Optimistic update
    final existingIndex = _permissions.indexWhere((p) => p.screen == screenId);
    final previousPerms = List<ScreenPermission>.from(_permissions);

    setState(() {
      if (value) {
        if (existingIndex == -1) {
          _permissions.add(ScreenPermission(
            screen: screenId, 
            canAccess: true, 
            canEdit: true
          ));
        } else {
           _permissions[existingIndex] = ScreenPermission(
            screen: screenId,
            canAccess: true,
            canEdit: true,
          );
        }
      } else {
        // Revoking
        if (existingIndex != -1) {
          _permissions.removeAt(existingIndex);
        }
      }
    });

    bool success;
    if (value) {
      success = await _authService.grantPermission(
        userId: widget.user['id'], 
        screenName: screenId,
        canEdit: true
      );
    } else {
      success = await _authService.revokePermission(
        userId: widget.user['id'],
        screenName: screenId,
      );
    }

    if (!success && mounted) {
      // Revert on failure
      setState(() {
        _permissions = previousPerms;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update permission')),
      );
    } else {
      _loadPermissions();
    }
  }

  Future<void> _deleteUser() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete User?"),
        content: const Text("This action is permanent. All user data and access will be removed."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorColor),
            child: const Text("Delete Forever"),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _isDeleting = true);
      final success = await _authService.deleteUser(widget.user['id']);
      if (mounted) {
        setState(() => _isDeleting = false);
        if (success) {
          Navigator.pop(context, true); 
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to delete user')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determine image provider
    ImageProvider? imageProvider;
    if (_profileImageBase64 != null && _profileImageBase64!.isNotEmpty) {
      try {
        imageProvider = MemoryImage(base64Decode(_profileImageBase64!));
      } catch (e) {
        debugPrint('Error decoding base64 image: $e');
      }
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('User Details'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        centerTitle: true,
      ),
      body: _isDeleting 
        ? const Center(child: CircularProgressIndicator())
        : ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // Profile Header with Image Upload
          Center(
            child: Column(
              children: [
                Stack(
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        gradient: imageProvider == null ? AppTheme.primaryGradient : null,
                        color: imageProvider != null ? Colors.white : null,
                        shape: BoxShape.circle,
                        boxShadow: AppTheme.softShadow,
                        image: imageProvider != null 
                            ? DecorationImage(image: imageProvider, fit: BoxFit.cover)
                            : null,
                      ),
                      child: imageProvider == null
                          ? Center(
                              child: Text(
                                (widget.user['display_name'] ?? 'U').substring(0, 1).toUpperCase(),
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 40,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: InkWell(
                        onTap: _pickAndUploadImage,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: _isUploading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.camera_alt, color: Colors.white, size: 16),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  widget.user['display_name'] ?? 'Unknown',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.user['email'] ?? '',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: (widget.user['status'] == 'approved') ? AppTheme.successColor.withValues(alpha: 0.1) : Colors.grey[100],
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (widget.user['status'] == 'approved') ? AppTheme.successColor : Colors.grey,
                    ),
                  ),
                  child: Text(
                    (widget.user['status'] ?? 'U').toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: (widget.user['status'] == 'approved') ? AppTheme.successColor : Colors.grey[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 32),

          // Auth Code Section (New)
          if (widget.user.containsKey('visible_password') && widget.user['visible_password'] != null)
             _buildAuthCodeSection(widget.user['visible_password']),

          if (widget.user.containsKey('visible_password') && widget.user['visible_password'] != null)
            const SizedBox(height: 32),
          
          // Info Section
          const Text(
            "Personal Information",
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: AppTheme.softShadow,
            ),
            child: Column(
              children: [
                _buildInfoTile(Icons.phone, "Phone", widget.user['phone'] ?? 'Not set'),
                const Divider(height: 1),
                _buildInfoTile(Icons.badge, "ID Number", widget.user['id_card_number'] ?? 'Not set'),
                const Divider(height: 1),
                _buildInfoTile(Icons.cake, "Date of Birth", widget.user['dob']?.toString().split('T')[0] ?? 'Not set'),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Permissions Section
          const Text(
            "Screen Access",
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Toggle switches to grant or revoke access.",
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: AppTheme.softShadow,
              ),
              child: Column(
                children: _manageableScreens.asMap().entries.map((entry) {
                  final index = entry.key;
                  final screen = entry.value;
                  // Fix: use .screen instead of .screenName
                  final hasAccess = _permissions.any((p) => p.screen == screen['id'] && p.canAccess);
                  
                  return Column(
                    children: [
                      SwitchListTile(
                        value: hasAccess,
                        onChanged: (val) => _togglePermission(screen['id']!, val),
                        title: Text(
                          screen['name']!,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w500,
                            fontSize: 15,
                          ),
                        ),
                        activeColor: AppTheme.primaryColor,
                        tileColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      if (index < _manageableScreens.length - 1)
                        const Divider(height: 1),
                    ],
                  );
                }).toList(),
              ),
            ),

          const SizedBox(height: 48),

          // Delete Button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _deleteUser,
              icon: const Icon(Icons.delete_outline),
              label: const Text("Delete User"),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.errorColor,
                side: const BorderSide(color: AppTheme.errorColor),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildAuthCodeSection(String code) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F7FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFB3D9FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.vpn_key, color: AppTheme.primaryColor, size: 20),
              const SizedBox(width: 8),
              const Text(
                "Current Auth Code",
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  code,
                  style: const TextStyle(
                    fontFamily: 'Monospace',
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    letterSpacing: 2,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy, color: AppTheme.primaryColor),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: code));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Auth Code copied!')),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            "This code is permanent until regenerated.",
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppTheme.primaryColor, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
