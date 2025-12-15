import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';
import '../core/supabase_config.dart';

/// User role enum
enum UserRole { admin, user }

/// Screen permission model
class ScreenPermission {
  final String screen;
  final bool canAccess;
  final bool canEdit;
  final bool canDelete;

  ScreenPermission({
    required this.screen,
    this.canAccess = false,
    this.canEdit = false,
    this.canDelete = false,
  });

  factory ScreenPermission.fromMap(Map<String, dynamic> map) {
    return ScreenPermission(
      screen: map['screen'] ?? map['screen_name'] ?? '',
      canAccess: map['can_access'] ?? false,
      canEdit: map['can_edit'] ?? false,
      canDelete: map['can_delete'] ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
    'screen': screen,
    'can_access': canAccess,
    'can_edit': canEdit,
    'can_delete': canDelete,
  };
}

/// User model for the application
class AppUser {
  final String id;
  final String email;
  final String displayName;
  final UserRole role;
  final String? adminId; // For users, this is their admin's ID
  final String? adminCode;
  final String? status; // pending, approved, rejected
  final List<ScreenPermission> permissions;

  AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.adminId,
    this.adminCode,
    this.status,
    this.permissions = const [],
  });

  factory AppUser.fromMap(Map<String, dynamic> map, UserRole role, {List<ScreenPermission>? permissions}) {
    return AppUser(
      id: map['id'] ?? '',
      email: map['email'] ?? '',
      displayName: map['display_name'] ?? map['email'] ?? '',
      role: role,
      adminId: map['admin_id'],
      adminCode: map['admin_code'],
      status: map['status'],
      permissions: permissions ?? [],
    );
  }

  bool get isApproved => role == UserRole.admin || status == 'approved';
  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';

  /// Check if user has access to a specific screen
  bool hasPermission(String screenName) {
    if (role == UserRole.admin) return true; // Admin has all permissions
    return permissions.any((p) => p.screen == screenName && p.canAccess);
  }

  /// Check if user can edit on a specific screen
  bool canEdit(String screenName) {
    if (role == UserRole.admin) return true;
    return permissions.any((p) => p.screen == screenName && p.canEdit);
  }

  /// Check if user can delete on a specific screen
  bool canDelete(String screenName) {
    if (role == UserRole.admin) return true;
    return permissions.any((p) => p.screen == screenName && p.canDelete);
  }

  /// Get list of accessible screens
  List<String> get accessibleScreens {
    if (role == UserRole.admin) {
      return ['cp99', 'cp100', 'remittance', 'reconciliation', 
              'comparison', 'audit_log', 'user_management', 'bank_management'];
    }
    return permissions
        .where((p) => p.canAccess)
        .map((p) => p.screen)
        .toList();
  }
}

/// Authentication Service
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final _storage = const FlutterSecureStorage();
  static const String _userSessionKey = 'user_session';

  AppUser? _currentUser;
  AppUser? get currentUser => _currentUser;

  SupabaseClient get _supabase => SupabaseConfig.client;

  /// Check if user is currently authenticated
  bool get isAuthenticated => _currentUser != null && _currentUser!.isApproved;

  // =====================================================
  // Secure Authentication Code Generation
  // =====================================================

  /// Generate a cryptographically secure 16-character authentication code
  /// Format: XXXX-XXXX-XXXX-XXXX (alphanumeric, excluding confusing chars)
  static String generateSecureAuthCode() {
    // Exclude confusing characters: 0, O, I, l, 1
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    
    String code = '';
    for (int i = 0; i < 16; i++) {
      code += chars[random.nextInt(chars.length)];
    }
    
    // Format as XXXX-XXXX-XXXX-XXXX
    return '${code.substring(0, 4)}-${code.substring(4, 8)}-'
           '${code.substring(8, 12)}-${code.substring(12, 16)}';
  }

  /// Generate a random salt for password hashing
  static String _generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (i) => random.nextInt(256));
    return base64Encode(bytes);
  }

  /// Hash an auth code using SHA-256 with salt
  static String hashAuthCode(String authCode, String salt) {
    // Remove dashes and convert to uppercase for consistency
    final cleanCode = authCode.replaceAll('-', '').toUpperCase();
    final saltedCode = salt + cleanCode + salt;
    final bytes = utf8.encode(saltedCode);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Verify an auth code against a hash
  static bool verifyAuthCode(String authCode, String storedHash, String salt) {
    final computedHash = hashAuthCode(authCode, salt);
    return computedHash == storedHash;
  }

  // =====================================================
  // Admin Authentication (Google OAuth)
  // =====================================================

  /// Sign in with Google for Admin (using Supabase's native OAuth)
  Future<AuthResult> signInAsAdmin() async {
    try {
      debugPrint('Starting Google Sign-In via Supabase...');
      
      // Use Supabase's native Google OAuth
      final response = await _supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'io.supabase.accountifier://login-callback/',
        authScreenLaunchMode: LaunchMode.externalApplication,
      );

      if (!response) {
        return AuthResult.error('Failed to initiate Google sign-in');
      }

      // Wait for the auth state to change
      final completer = await _waitForAuth();
      
      if (completer == null) {
        return AuthResult.error('Sign in was cancelled or timed out');
      }

      // Check if admin exists in database
      final adminData = await _supabase
          .from('admins')
          .select()
          .eq('google_id', completer.id)
          .maybeSingle();

      if (adminData == null) {
        // Create new admin record
        final adminCode = _generateAdminCode();
        final newAdmin = {
          'google_id': completer.id,
          'email': completer.email ?? '',
          'display_name': completer.userMetadata?['full_name'] ?? 
                          completer.userMetadata?['name'] ?? 
                          'Accountifier Admin',
          'admin_code': adminCode,
        };

        final insertedAdmin = await _supabase
            .from('admins')
            .insert(newAdmin)
            .select()
            .single();

        _currentUser = AppUser.fromMap(insertedAdmin, UserRole.admin);
      } else {
        _currentUser = AppUser.fromMap(adminData, UserRole.admin);
      }

      // Log the login
      await _logLogin(
        adminId: _currentUser!.id,
        role: 'admin',
        email: _currentUser!.email,
        status: 'success',
        method: 'google',
      );

      // Save session
      await _saveSession();

      return AuthResult.success(_currentUser!);
    } catch (e) {
      debugPrint('Admin sign in error: $e');
      return AuthResult.error('Sign in failed: ${e.toString()}');
    }
  }

  /// Wait for auth state to change after OAuth redirect
  Future<User?> _waitForAuth() async {
    // Check if already authenticated
    final currentUser = _supabase.auth.currentUser;
    if (currentUser != null) {
      return currentUser;
    }

    // Wait for auth state change (max 60 seconds)
    try {
      await for (final state in _supabase.auth.onAuthStateChange.timeout(
        const Duration(seconds: 60),
        onTimeout: (sink) => sink.close(),
      )) {
        if (state.event == AuthChangeEvent.signedIn && state.session?.user != null) {
          return state.session!.user;
        }
      }
    } catch (e) {
      debugPrint('Auth state wait error: $e');
    }
    
    return _supabase.auth.currentUser;
  }

  // =====================================================
  // User Authentication (Secure Local Code)
  // =====================================================

  /// Sign in as user with secure authentication code
  Future<AuthResult> signInWithAuthCode({
    required String email,
    required String authCode,
    required String adminCode,
  }) async {
    try {
      // Find the admin by admin code
      final adminData = await _supabase
          .from('admins')
          .select()
          .eq('admin_code', adminCode)
          .maybeSingle();

      if (adminData == null) {
        await _logLogin(email: email, role: 'user', status: 'failed', method: 'auth_code');
        return AuthResult.error('Invalid admin code. Please check and try again.');
      }

      // Find the user
      final userData = await _supabase
          .from('users')
          .select()
          .eq('admin_id', adminData['id'])
          .eq('email', email)
          .maybeSingle();

      if (userData == null) {
        await _logLogin(email: email, role: 'user', status: 'failed', method: 'auth_code');
        return AuthResult.error('User not found. Please request access from admin.');
      }

      // Check user status
      final status = userData['status'];
      if (status == 'pending') {
        await _logLogin(email: email, role: 'user', status: 'pending', method: 'auth_code');
        return AuthResult.pending('Your access is pending admin approval.');
      } else if (status == 'rejected') {
        await _logLogin(email: email, role: 'user', status: 'blocked', method: 'auth_code');
        return AuthResult.rejected('Your access was rejected by the admin.');
      }

      // Get and verify auth credentials
      final authCredentials = await _supabase
          .from('user_auth_credentials')
          .select()
          .eq('user_id', userData['id'])
          .eq('is_active', true)
          .maybeSingle();

      if (authCredentials == null) {
        await _logLogin(email: email, role: 'user', status: 'failed', method: 'auth_code');
        return AuthResult.error('Authentication not set up. Please contact admin.');
      }

      // Check if auth code has expired
      if (authCredentials['expires_at'] != null) {
        final expiresAt = DateTime.parse(authCredentials['expires_at']);
        // User requested "Login always" - ignoring expiration check for now, 
        // effectively making the code persistent once generated.
        /* 
        if (DateTime.now().isAfter(expiresAt)) {
          await _logLogin(email: email, role: 'user', status: 'failed', method: 'auth_code');
          return AuthResult.error('Authentication code has expired. Please contact admin.');
        }
        */
      }

      // Verify the auth code
      final isValid = verifyAuthCode(
        authCode,
        authCredentials['auth_code_hash'],
        authCredentials['auth_salt'],
      );

      if (!isValid) {
        await _logLogin(email: email, role: 'user', status: 'failed', method: 'auth_code');
        return AuthResult.error('Invalid authentication code.');
      }

      // Update last used timestamp
      await _supabase
          .from('user_auth_credentials')
          .update({'last_used_at': DateTime.now().toIso8601String()})
          .eq('id', authCredentials['id']);

      // Get user permissions
      final permissionsData = await _supabase
          .from('screen_permissions')
          .select()
          .eq('user_id', userData['id'])
          .eq('can_access', true);

      final permissions = (permissionsData as List)
          .map((p) => ScreenPermission.fromMap(p))
          .toList();

      _currentUser = AppUser.fromMap(
        {...userData, 'admin_id': adminData['id']},
        UserRole.user,
        permissions: permissions,
      );

      // Log successful login
      await _logLogin(
        userId: _currentUser!.id,
        role: 'user',
        email: _currentUser!.email,
        status: 'success',
        method: 'auth_code',
      );

      // Save session
      await _saveSession();

      return AuthResult.success(_currentUser!);
    } catch (e) {
      debugPrint('User sign in error: $e');
      return AuthResult.error('Sign in failed: ${e.toString()}');
    }
  }

  /// Request user access (for regular users)
  Future<AuthResult> requestUserAccess({
    required String email,
    required String name,
    required String adminCode,
    String? phone,
    String? idCardNumber,
    DateTime? dob,
    String? reason,
  }) async {
    try {
      // Find the admin by admin code
      final adminData = await _supabase
          .from('admins')
          .select()
          .eq('admin_code', adminCode)
          .maybeSingle();

      if (adminData == null) {
        return AuthResult.error('Invalid admin code. Please check and try again.');
      }

      // Check if request already exists
      final existingRequest = await _supabase
          .from('access_requests')
          .select()
          .eq('admin_id', adminData['id'])
          .eq('email', email)
          .maybeSingle();

      if (existingRequest != null) {
        final status = existingRequest['status'];
        if (status == 'pending') {
          return AuthResult.pending('Your access request is pending approval.');
        } else if (status == 'rejected') {
          return AuthResult.rejected('Your access request was rejected.');
        } else if (status == 'approved') {
          return AuthResult.error('You already have access. Please sign in with your auth code.');
        }
      }

      // Create access request
      await _supabase.from('access_requests').insert({
        'admin_id': adminData['id'],
        'email': email,
        'name': name,
        'phone': phone,
        'id_card_number': idCardNumber,
        'dob': dob?.toIso8601String(),
        'reason': reason,
        'status': 'pending',
      });

      // Log the access request attempt
      await _logLogin(
        email: email,
        role: 'user',
        status: 'pending',
        method: 'access_request',
      );

      return AuthResult.pending('Access request submitted. Please wait for admin approval.');
    } catch (e) {
      debugPrint('Request access error: $e');
      return AuthResult.error('Failed to submit request: ${e.toString()}');
    }
  }

  /// Sign in as approved user (legacy method - redirects to new method)
  Future<AuthResult> signInAsUser({
    required String email,
    required String adminCode,
  }) async {
    return AuthResult.error(
      'Please use the new secure sign-in with your authentication code.'
    );
  }

  // =====================================================
  // Session Management
  // =====================================================

  /// Save user session to secure storage
  Future<void> _saveSession() async {
    if (_currentUser == null) return;
    
    final sessionData = {
      'user_id': _currentUser!.id,
      'email': _currentUser!.email,
      'role': _currentUser!.role.name,
      'admin_id': _currentUser!.adminId,
      'timestamp': DateTime.now().toIso8601String(),
    };
    
    await _storage.write(
      key: _userSessionKey,
      value: jsonEncode(sessionData),
    );
  }

  /// Clear user session
  Future<void> _clearSession() async {
    await _storage.delete(key: _userSessionKey);
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      if (_currentUser != null) {
        await _logLogout(_currentUser!.id, _currentUser!.role == UserRole.admin);
      }
      await _supabase.auth.signOut();
      await _clearSession();
      _currentUser = null;
    } catch (e) {
      debugPrint('Sign out error: $e');
    }
  }

  /// Check current session
  Future<AppUser?> checkSession() async {
    try {
      final session = _supabase.auth.currentSession;
      if (session != null) {
        final userId = session.user.id;
        
        // Check if user is an admin
        final adminData = await _supabase
            .from('admins')
            .select()
            .eq('google_id', userId)
            .maybeSingle();

        if (adminData != null) {
          _currentUser = AppUser.fromMap(adminData, UserRole.admin);
          return _currentUser;
        }
      }

      // Check secure storage for user session
      final sessionStr = await _storage.read(key: _userSessionKey);
      if (sessionStr != null) {
        final sessionData = jsonDecode(sessionStr);
        final userId = sessionData['user_id'];
        final role = sessionData['role'];
        
        if (role == 'user') {
          // Validate user still exists and is approved
          final userData = await _supabase
              .from('users')
              .select()
              .eq('id', userId)
              .eq('status', 'approved')
              .maybeSingle();
              
          if (userData != null) {
            // Get permissions
            final permissionsData = await _supabase
                .from('screen_permissions')
                .select()
                .eq('user_id', userId)
                .eq('can_access', true);

            final permissions = (permissionsData as List)
                .map((p) => ScreenPermission.fromMap(p))
                .toList();

            _currentUser = AppUser.fromMap(userData, UserRole.user, permissions: permissions);
            return _currentUser;
          }
        } else if (role == 'admin') {
          final adminData = await _supabase
              .from('admins')
              .select()
              .eq('id', userId)
              .maybeSingle();
              
          if (adminData != null) {
            _currentUser = AppUser.fromMap(adminData, UserRole.admin);
            return _currentUser;
          }
        }
        
        // Session invalid, clear it
        await _clearSession();
      }

      return null;
    } catch (e) {
      debugPrint('Session check error: $e');
      return null;
    }
  }

  // =====================================================
  // Logging
  // =====================================================

  /// Log login event
  Future<void> _logLogin({
    String? userId,
    String? adminId,
    required String role,
    required String email,
    required String status,
    required String method,
  }) async {
    try {
      await _supabase.from('login_logs').insert({
        'user_id': userId,
        'admin_id': adminId,
        'role': role,
        'email': email,
        'login_method': method,
        'login_at': DateTime.now().toIso8601String(),
        'login_status': status,
        'platform': defaultTargetPlatform.name,
      });
    } catch (e) {
      debugPrint('Failed to log login: $e');
    }
  }

  /// Log logout event
  Future<void> _logLogout(String? userId, bool isAdmin) async {
    try {
      if (userId != null) {
        final field = isAdmin ? 'admin_id' : 'user_id';
        await _supabase
            .from('login_logs')
            .update({'logout_at': DateTime.now().toIso8601String()})
            .eq(field, userId)
            .filter('logout_at', 'is', 'null');
      }
    } catch (e) {
      debugPrint('Failed to log logout: $e');
    }
  }

  /// Generate unique admin code
  String _generateAdminCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = DateTime.now().millisecondsSinceEpoch;
    String code = '';
    for (int i = 0; i < 8; i++) {
      code += chars[(random + i * 7) % chars.length];
    }
    return 'ACC-$code';
  }

  // =====================================================
  // Admin Management Methods
  // =====================================================

  /// Get pending access requests for current admin
  Future<List<Map<String, dynamic>>> getPendingRequests() async {
    if (_currentUser?.role != UserRole.admin) return [];
    
    try {
      final requests = await _supabase
          .from('access_requests')
          .select()
          .eq('admin_id', _currentUser!.id)
          .eq('status', 'pending')
          .order('created_at', ascending: false);
      
      return List<Map<String, dynamic>>.from(requests);
    } catch (e) {
      debugPrint('Get pending requests error: $e');
      return [];
    }
  }

  /// Approve user access request and create user with auth code
  /// Returns the generated auth code (only shown once to admin)
  Future<Map<String, dynamic>?> approveRequest(String requestId) async {
    if (_currentUser?.role != UserRole.admin) return null;
    
    try {
      // Get the request
      final request = await _supabase
          .from('access_requests')
          .select()
          .eq('id', requestId)
          .single();

      // Generate secure auth code
      final authCode = generateSecureAuthCode();
      final salt = _generateSalt();
      final authCodeHash = hashAuthCode(authCode, salt);

      // Update request status
      await _supabase
          .from('access_requests')
          .update({
            'status': 'approved',
            'processed_at': DateTime.now().toIso8601String(),
            'processed_by': _currentUser!.id,
          })
          .eq('id', requestId);

      // Check if user already exists
      final existingUserResponse = await _supabase
          .from('users')
          .select()
          .eq('email', request['email'])
          .eq('admin_id', _currentUser!.id)
          .maybeSingle();

      Map<String, dynamic> userRecord;

      if (existingUserResponse != null) {
        // UPDATE existing user
        userRecord = await _supabase
            .from('users')
            .update({
              'display_name': request['name'],
              'phone': request['phone'],
              'id_card_number': request['id_card_number'],
              'dob': request['dob'],
              'status': 'approved',
              'approved_at': DateTime.now().toIso8601String(),
              'visible_password': authCode, // Store persistent code
            })
            .eq('id', existingUserResponse['id'])
            .select()
            .single();
            
        // For existing users, we MUST delete old credentials to ensure the new code is the only valid one
        await _supabase.from('user_auth_credentials').delete().eq('user_id', userRecord['id']);
      } else {
        // INSERT new user
        userRecord = await _supabase.from('users').insert({
          'admin_id': _currentUser!.id,
          'email': request['email'],
          'display_name': request['name'],
          'phone': request['phone'],
          'id_card_number': request['id_card_number'],
          'dob': request['dob'],
          'status': 'approved', // Directly approved
          'approved_at': DateTime.now().toIso8601String(),
          'visible_password': authCode,
        }).select().single();
      }

      // Create new auth credentials (always, for both new and existing)
      // Set expiration to 5 minutes from now
      final expiresAt = DateTime.now().add(const Duration(minutes: 5)).toIso8601String();
      
      await _supabase.from('user_auth_credentials').insert({
        'user_id': userRecord['id'],
        'auth_code_hash': authCodeHash,
        'auth_salt': salt,
        'is_active': true,
        'expires_at': expiresAt,
      });

      // Log the action
      await _logAudit(
        action: existingUserResponse != null ? 'update' : 'create', // Distinguish
        screen: 'user_management',
        recordId: userRecord['id'],
        recordType: 'user',
        newValues: {'email': request['email'], 'name': request['name'], 'status': 'approved'},
      );

      return {
        'user': userRecord,
        'auth_code': authCode, 
      };
    } catch (e) {
      debugPrint('Approve request error: $e');
      return null;
    }
  }

  /// Create a new user directly (admin function)
  Future<Map<String, dynamic>?> createUser({
    required String email,
    required String name,
    List<String>? screenPermissions,
  }) async {
    if (_currentUser?.role != UserRole.admin) return null;
    
    try {
      // Generate secure auth code
      final authCode = generateSecureAuthCode();
      final salt = _generateSalt();
      final authCodeHash = hashAuthCode(authCode, salt);

      // Create user record
      final insertedUser = await _supabase.from('users').insert({
        'admin_id': _currentUser!.id,
        'email': email,
        'display_name': name,
        'status': 'approved',
        'approved_at': DateTime.now().toIso8601String(),
        'visible_password': authCode,
      }).select().single();

      // Create new auth credentials (always, for both new and existing)
      // Set expiration to 5 minutes from now
      final expiresAt = DateTime.now().add(const Duration(minutes: 5)).toIso8601String();

      await _supabase.from('user_auth_credentials').insert({
        'user_id': insertedUser['id'],
        'auth_code_hash': authCodeHash,
        'auth_salt': salt,
        'is_active': true,
        'expires_at': expiresAt,
      });

      // Create screen permissions if provided
      if (screenPermissions != null && screenPermissions.isNotEmpty) {
        final permissionRecords = screenPermissions.map((screen) => {
          'user_id': insertedUser['id'],
          'screen_name': screen,
          'can_access': true,
          'can_edit': true,
          'can_delete': false,
          'granted_by': _currentUser!.id,
        }).toList();

        await _supabase.from('screen_permissions').insert(permissionRecords);
      }

      // Log the action
      await _logAudit(
        action: 'create',
        screen: 'user_management',
        recordId: insertedUser['id'],
        recordType: 'user',
        newValues: {'email': email, 'name': name},
      );

      return {
        'user': insertedUser,
        'auth_code': authCode,
      };
    } catch (e) {
      debugPrint('Create user error: $e');
      return null;
    }
  }

  /// Regenerate auth code for a user
  Future<String?> regenerateAuthCode(String userId) async {
    if (_currentUser?.role != UserRole.admin) return null;
    
    try {
      // Generate new secure auth code
      final authCode = generateSecureAuthCode();
      final salt = _generateSalt();
      final authCodeHash = hashAuthCode(authCode, salt);

      // Deactivate old credentials
      await _supabase
          .from('user_auth_credentials')
          .update({'is_active': false})
          .eq('user_id', userId);
          
      // Update visible password on user
      await _supabase
          .from('users')
          .update({'visible_password': authCode})
          .eq('id', userId);

      // Create new credentials
      // Set expiration to 5 minutes from now
      final expiresAt = DateTime.now().add(const Duration(minutes: 5)).toIso8601String();

      await _supabase.from('user_auth_credentials').insert({
        'user_id': userId,
        'auth_code_hash': authCodeHash,
        'auth_salt': salt,
        'is_active': true,
        'expires_at': expiresAt,
      });

      // Log the action
      await _logAudit(
        action: 'update',
        screen: 'user_management',
        recordId: userId,
        recordType: 'user_auth',
        newValues: {'action': 'regenerate_auth_code'},
      );

      return authCode;
    } catch (e) {
      debugPrint('Regenerate auth code error: $e');
      return null;
    }
  }

  /// Reject user access request
  Future<bool> rejectRequest(String requestId) async {
    if (_currentUser?.role != UserRole.admin) return false;
    
    try {
      await _supabase
          .from('access_requests')
          .update({
            'status': 'rejected',
            'processed_at': DateTime.now().toIso8601String(),
            'processed_by': _currentUser!.id,
          })
          .eq('id', requestId);

      return true;
    } catch (e) {
      debugPrint('Reject request error: $e');
      return false;
    }
  }

  /// Get all users for current admin
  Future<List<Map<String, dynamic>>> getUsers() async {
    if (_currentUser?.role != UserRole.admin) return [];
    
    try {
      final users = await _supabase
          .from('users')
          .select()
          .eq('admin_id', _currentUser!.id)
          .order('created_at', ascending: false);
      
      return List<Map<String, dynamic>>.from(users);
    } catch (e) {
      debugPrint('Get users error: $e');
      return [];
    }
  }

  /// Delete user
  Future<bool> deleteUser(String userId) async {
    if (_currentUser?.role != UserRole.admin) return false;
    
    try {
      await _supabase
          .from('users')
          .delete()
          .eq('id', userId)
          .eq('admin_id', _currentUser!.id);
      
      // Log the action
      await _logAudit(
        action: 'delete',
        screen: 'user_management',
        recordId: userId,
        recordType: 'user',
      );
      
      return true;
    } catch (e) {
      debugPrint('Delete user error: $e');
      return false;
    }
  }

  // =====================================================
  // Permission Management
  // =====================================================

  /// Get user permissions
  Future<List<ScreenPermission>> getUserPermissions(String userId) async {
    try {
      final data = await _supabase
          .from('screen_permissions')
          .select()
          .eq('user_id', userId);

      return (data as List).map((p) => ScreenPermission.fromMap(p)).toList();
    } catch (e) {
      debugPrint('Get user permissions error: $e');
      return [];
    }
  }

  /// Grant screen permission to user
  Future<bool> grantPermission({
    required String userId,
    required String screenName,
    bool canEdit = true,
    bool canDelete = false,
  }) async {
    if (_currentUser?.role != UserRole.admin) return false;
    
    try {
      await _supabase.from('screen_permissions').upsert({
        'user_id': userId,
        'screen_name': screenName,
        'can_access': true,
        'can_edit': canEdit,
        'can_delete': canDelete,
        'granted_by': _currentUser!.id,
        'granted_at': DateTime.now().toIso8601String(),
        'revoked_at': null,
      }, onConflict: 'user_id,screen_name');

      // Log the action
      await _logAudit(
        action: 'permission_grant',
        screen: 'user_management',
        recordId: userId,
        recordType: 'permission',
        newValues: {'screen': screenName, 'can_edit': canEdit, 'can_delete': canDelete},
      );

      return true;
    } catch (e) {
      debugPrint('Grant permission error: $e');
      return false;
    }
  }

  /// Update user details
  Future<bool> updateUser({
    required String userId,
    String? name,
    String? phone,
    String? idCardNumber,
    DateTime? dob,
    String? profileImage,
    String? visiblePassword,
  }) async {
    if (_currentUser?.role != UserRole.admin) return false;
    
    try {
      final updates = <String, dynamic>{
        'display_name': name,
        'phone': phone,
        'id_card_number': idCardNumber,
        'dob': dob?.toIso8601String(),
        'profile_image': profileImage,
        'visible_password': visiblePassword,
      };
      
      // Remove nulls
      updates.removeWhere((key, value) => value == null);

      await _supabase
          .from('users')
          .update(updates)
          .eq('id', userId);

      // Log the action
      await _logAudit(
        action: 'update',
        screen: 'user_management',
        recordId: userId,
        recordType: 'user',
        newValues: updates,
      );
      
      return true;
    } catch (e) {
      debugPrint('Update user error: $e');
      return false;
    }
  }

  /// Revoke screen permission from user
  Future<bool> revokePermission({
    required String userId,
    required String screenName,
  }) async {
    if (_currentUser?.role != UserRole.admin) return false;
    
    try {
      await _supabase
          .from('screen_permissions')
          .update({
            'can_access': false,
            'revoked_at': DateTime.now().toIso8601String(),
          })
          .eq('user_id', userId)
          .eq('screen_name', screenName);

      // Log the action
      await _logAudit(
        action: 'permission_revoke',
        screen: 'user_management',
        recordId: userId,
        recordType: 'permission',
        newValues: {'screen': screenName},
      );

      return true;
    } catch (e) {
      debugPrint('Revoke permission error: $e');
      return false;
    }
  }

  // =====================================================
  // Permission Check
  // =====================================================

  /// Check if current user has permission for a screen
  Future<bool> hasPermission(String screenId) async {
    // Admins have access to everything
    if (_currentUser?.role == UserRole.admin) return true;
    if (_currentUser == null) return false;

    try {
      final data = await _supabase
          .from('screen_permissions')
          .select()
          .eq('user_id', _currentUser!.id)
          .eq('screen_name', screenId)
          .maybeSingle();

      if (data == null) return false;
      return data['can_access'] == true;
    } catch (e) {
      debugPrint('Check permission error: $e');
      return false;
    }
  }

  /// Check if current user can edit entries
  Future<bool> canEditEntries() async {
    // Admins can always edit
    if (_currentUser?.role == UserRole.admin) return true;
    if (_currentUser == null) return false;

    try {
      // Check if user has 'entry_update' permission
      final data = await _supabase
          .from('screen_permissions')
          .select()
          .eq('user_id', _currentUser!.id)
          .eq('screen_name', 'entry_update')
          .maybeSingle();

      if (data == null) return false;
      return data['can_access'] == true;
    } catch (e) {
      debugPrint('Check edit entries permission error: $e');
      return false;
    }
  }

  // =====================================================
  // Audit Logging
  // =====================================================

  /// Log an audit action
  Future<void> _logAudit({
    required String action,
    required String screen,
    String? recordId,
    String? recordType,
    Map<String, dynamic>? oldValues,
    Map<String, dynamic>? newValues,
  }) async {
    try {
      await _supabase.from('audit_log').insert({
        'admin_id': _currentUser?.role == UserRole.admin ? _currentUser!.id : null,
        'user_id': _currentUser?.role == UserRole.user ? _currentUser!.id : null,
        'action': action,
        'screen': screen,
        'record_id': recordId,
        'record_type': recordType,
        'old_values': oldValues != null ? jsonEncode(oldValues) : null,
        'new_values': newValues != null ? jsonEncode(newValues) : null,
        'timestamp': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('Failed to log audit: $e');
    }
  }

  /// Public method to log audit (for use by other services)
  Future<void> logAudit({
    required String action,
    required String screen,
    String? recordId,
    String? recordType,
    Map<String, dynamic>? oldValues,
    Map<String, dynamic>? newValues,
  }) async {
    await _logAudit(
      action: action,
      screen: screen,
      recordId: recordId,
      recordType: recordType,
      oldValues: oldValues,
      newValues: newValues,
    );
  }
}

/// Authentication Result
class AuthResult {
  final bool success;
  final AppUser? user;
  final String? message;
  final AuthStatus status;

  AuthResult._({
    required this.success,
    this.user,
    this.message,
    required this.status,
  });

  factory AuthResult.success(AppUser user) => AuthResult._(
    success: true,
    user: user,
    status: AuthStatus.success,
  );

  factory AuthResult.error(String message) => AuthResult._(
    success: false,
    message: message,
    status: AuthStatus.error,
  );

  factory AuthResult.pending(String message) => AuthResult._(
    success: false,
    message: message,
    status: AuthStatus.pending,
  );

  factory AuthResult.rejected(String message) => AuthResult._(
    success: false,
    message: message,
    status: AuthStatus.rejected,
  );

  factory AuthResult.cancelled() => AuthResult._(
    success: false,
    message: 'Sign in cancelled',
    status: AuthStatus.cancelled,
  );
}

enum AuthStatus { success, error, pending, rejected, cancelled }
