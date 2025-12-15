import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import 'auth_service.dart';

/// Screen names as constants for type safety
class Screens {
  static const String cp99 = 'cp99';
  static const String cp100 = 'cp100';
  static const String remittance = 'remittance';
  static const String reconciliation = 'reconciliation';
  static const String comparison = 'comparison';
  static const String auditLog = 'audit_log';
  static const String userManagement = 'user_management';
  static const String bankManagement = 'bank_management';

  /// All available screens
  static const List<String> all = [
    cp99,
    cp100,
    remittance,
    reconciliation,
    comparison,
    auditLog,
    userManagement,
    bankManagement,
  ];

  /// Screen display names
  static String displayName(String screen) {
    switch (screen) {
      case cp99:
        return 'CP-99 (Receipts)';
      case cp100:
        return 'CP-100 (Payments)';
      case remittance:
        return 'Remittance';
      case reconciliation:
        return 'Reconciliation';
      case comparison:
        return 'Comparison Report';
      case auditLog:
        return 'Audit Log';
      case userManagement:
        return 'User Management';
      case bankManagement:
        return 'Bank Management';
      default:
        return screen;
    }
  }

  /// Screen icons
  static String icon(String screen) {
    switch (screen) {
      case cp99:
        return '📥';
      case cp100:
        return '📤';
      case remittance:
        return '💰';
      case reconciliation:
        return '📊';
      case comparison:
        return '📋';
      case auditLog:
        return '📝';
      case userManagement:
        return '👥';
      case bankManagement:
        return '🏦';
      default:
        return '📄';
    }
  }

  /// Default screens for new users
  static const List<String> defaultUserScreens = [
    cp99,
    cp100,
    remittance,
    reconciliation,
  ];
}

/// Permission Service for managing screen-level access
class PermissionService {
  static final PermissionService _instance = PermissionService._internal();
  factory PermissionService() => _instance;
  PermissionService._internal();

  SupabaseClient get _supabase => SupabaseConfig.client;
  final AuthService _authService = AuthService();

  /// Get all permissions for a user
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

  /// Get all users with their permissions (for admin matrix view)
  Future<List<Map<String, dynamic>>> getUsersWithPermissions() async {
    if (_authService.currentUser?.role != UserRole.admin) return [];

    try {
      final users = await _supabase
          .from('users')
          .select('*, screen_permissions(*)')
          .eq('admin_id', _authService.currentUser!.id)
          .eq('status', 'approved');

      return List<Map<String, dynamic>>.from(users);
    } catch (e) {
      debugPrint('Get users with permissions error: $e');
      return [];
    }
  }

  /// Check if user has access to a screen
  Future<bool> hasPermission(String userId, String screenName) async {
    try {
      final data = await _supabase
          .from('screen_permissions')
          .select('can_access')
          .eq('user_id', userId)
          .eq('screen_name', screenName)
          .maybeSingle();

      return data?['can_access'] ?? false;
    } catch (e) {
      debugPrint('Check permission error: $e');
      return false;
    }
  }

  /// Grant permission to a user
  Future<bool> grantPermission({
    required String userId,
    required String screenName,
    bool canEdit = true,
    bool canDelete = false,
  }) async {
    if (_authService.currentUser?.role != UserRole.admin) return false;

    try {
      await _supabase.from('screen_permissions').upsert({
        'user_id': userId,
        'screen_name': screenName,
        'can_access': true,
        'can_edit': canEdit,
        'can_delete': canDelete,
        'granted_by': _authService.currentUser!.id,
        'granted_at': DateTime.now().toIso8601String(),
        'revoked_at': null,
      }, onConflict: 'user_id,screen_name');

      await _authService.logAudit(
        action: 'permission_grant',
        screen: 'user_management',
        recordId: userId,
        recordType: 'permission',
        newValues: {
          'screen': screenName,
          'can_edit': canEdit,
          'can_delete': canDelete
        },
      );

      return true;
    } catch (e) {
      debugPrint('Grant permission error: $e');
      return false;
    }
  }

  /// Revoke permission from a user
  Future<bool> revokePermission({
    required String userId,
    required String screenName,
  }) async {
    if (_authService.currentUser?.role != UserRole.admin) return false;

    try {
      await _supabase
          .from('screen_permissions')
          .update({
            'can_access': false,
            'can_edit': false,
            'can_delete': false,
            'revoked_at': DateTime.now().toIso8601String(),
          })
          .eq('user_id', userId)
          .eq('screen_name', screenName);

      await _authService.logAudit(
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

  /// Update permission details
  Future<bool> updatePermission({
    required String userId,
    required String screenName,
    required bool canAccess,
    required bool canEdit,
    required bool canDelete,
  }) async {
    if (_authService.currentUser?.role != UserRole.admin) return false;

    try {
      await _supabase
          .from('screen_permissions')
          .upsert({
            'user_id': userId,
            'screen_name': screenName,
            'can_access': canAccess,
            'can_edit': canEdit,
            'can_delete': canDelete,
            'granted_by': _authService.currentUser!.id,
            'granted_at': DateTime.now().toIso8601String(),
          }, onConflict: 'user_id,screen_name');

      return true;
    } catch (e) {
      debugPrint('Update permission error: $e');
      return false;
    }
  }

  /// Grant default permissions to a new user
  Future<bool> grantDefaultPermissions(String userId) async {
    if (_authService.currentUser?.role != UserRole.admin) return false;

    try {
      final records = Screens.defaultUserScreens.map((screen) => {
        'user_id': userId,
        'screen_name': screen,
        'can_access': true,
        'can_edit': true,
        'can_delete': false,
        'granted_by': _authService.currentUser!.id,
      }).toList();

      await _supabase.from('screen_permissions').insert(records);
      return true;
    } catch (e) {
      debugPrint('Grant default permissions error: $e');
      return false;
    }
  }

  /// Bulk update permissions for a user
  Future<bool> bulkUpdatePermissions(
    String userId,
    Map<String, Map<String, bool>> permissions,
  ) async {
    if (_authService.currentUser?.role != UserRole.admin) return false;

    try {
      final records = permissions.entries.map((entry) => {
        'user_id': userId,
        'screen_name': entry.key,
        'can_access': entry.value['can_access'] ?? false,
        'can_edit': entry.value['can_edit'] ?? false,
        'can_delete': entry.value['can_delete'] ?? false,
        'granted_by': _authService.currentUser!.id,
        'granted_at': DateTime.now().toIso8601String(),
      }).toList();

      // Use upsert to update or insert
      for (final record in records) {
        await _supabase.from('screen_permissions').upsert(
          record,
          onConflict: 'user_id,screen_name',
        );
      }

      return true;
    } catch (e) {
      debugPrint('Bulk update permissions error: $e');
      return false;
    }
  }
}
