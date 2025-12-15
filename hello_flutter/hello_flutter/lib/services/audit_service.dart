import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import 'auth_service.dart';

/// Audit log entry model
class AuditLogEntry {
  final String id;
  final String? adminId;
  final String? userId;
  final String action;
  final String screen;
  final String? recordId;
  final String? recordType;
  final Map<String, dynamic>? oldValues;
  final Map<String, dynamic>? newValues;
  final String? ipAddress;
  final String? userAgent;
  final DateTime timestamp;

  // Display fields
  final String? adminName;
  final String? userName;

  AuditLogEntry({
    required this.id,
    this.adminId,
    this.userId,
    required this.action,
    required this.screen,
    this.recordId,
    this.recordType,
    this.oldValues,
    this.newValues,
    this.ipAddress,
    this.userAgent,
    required this.timestamp,
    this.adminName,
    this.userName,
  });

  factory AuditLogEntry.fromMap(Map<String, dynamic> map) {
    return AuditLogEntry(
      id: map['id'] ?? '',
      adminId: map['admin_id'],
      userId: map['user_id'],
      action: map['action'] ?? '',
      screen: map['screen'] ?? '',
      recordId: map['record_id'],
      recordType: map['record_type'],
      oldValues: map['old_values'] != null 
          ? (map['old_values'] is String 
              ? jsonDecode(map['old_values']) 
              : map['old_values'] as Map<String, dynamic>)
          : null,
      newValues: map['new_values'] != null 
          ? (map['new_values'] is String 
              ? jsonDecode(map['new_values']) 
              : map['new_values'] as Map<String, dynamic>)
          : null,
      ipAddress: map['ip_address'],
      userAgent: map['user_agent'],
      timestamp: DateTime.parse(map['timestamp']),
      adminName: map['admin']?['display_name'],
      userName: map['user']?['display_name'],
    );
  }

  String get performedBy => userName ?? adminName ?? 'System';

  String get actionDisplay {
    switch (action) {
      case 'create': return 'Created';
      case 'update': return 'Updated';
      case 'delete': return 'Deleted';
      case 'view': return 'Viewed';
      case 'export': return 'Exported';
      case 'login': return 'Logged In';
      case 'logout': return 'Logged Out';
      case 'permission_grant': return 'Granted Permission';
      case 'permission_revoke': return 'Revoked Permission';
      case 'verify': return 'Verified';
      case 'unverify': return 'Unverified';
      default: return action;
    }
  }

  String get screenDisplay {
    switch (screen) {
      case 'cp99': return 'CP-99';
      case 'cp100': return 'CP-100';
      case 'remittance': return 'Remittance';
      case 'reconciliation': return 'Reconciliation';
      case 'comparison': return 'Comparison';
      case 'user_management': return 'User Management';
      case 'bank_management': return 'Bank Management';
      case 'audit_log': return 'Audit Log';
      default: return screen;
    }
  }

  Map<String, dynamic> toExcelMap() => {
    'Timestamp': timestamp.toIso8601String(),
    'Action': actionDisplay,
    'Screen': screenDisplay,
    'Performed By': performedBy,
    'Record Type': recordType ?? '',
    'Record ID': recordId ?? '',
    'Changes': newValues != null ? jsonEncode(newValues) : '',
  };
}

/// Filter options for audit log queries
class AuditFilter {
  final DateTime? startDate;
  final DateTime? endDate;
  final String? action;
  final String? screen;
  final String? userId;
  final String? recordType;
  final int? limit;
  final int? offset;

  AuditFilter({
    this.startDate,
    this.endDate,
    this.action,
    this.screen,
    this.userId,
    this.recordType,
    this.limit,
    this.offset,
  });
}

/// Audit Service for viewing and managing audit logs
class AuditService {
  static final AuditService _instance = AuditService._internal();
  factory AuditService() => _instance;
  AuditService._internal();

  SupabaseClient get _supabase => SupabaseConfig.client;
  final AuthService _authService = AuthService();

  /// Fetch audit logs (admin only)
  Future<List<AuditLogEntry>> fetchLogs({AuditFilter? filter}) async {
    if (_authService.currentUser?.role != UserRole.admin) return [];

    try {
      var query = _supabase
          .from('audit_log')
          .select()
          .eq('admin_id', _authService.currentUser!.id);

      // Apply filters
      if (filter != null) {
        if (filter.startDate != null) {
          query = query.gte('timestamp', filter.startDate!.toIso8601String());
        }
        if (filter.endDate != null) {
          query = query.lte('timestamp', filter.endDate!.toIso8601String());
        }
        if (filter.action != null) {
          query = query.eq('action', filter.action!);
        }
        if (filter.screen != null) {
          query = query.eq('screen', filter.screen!);
        }
        if (filter.userId != null) {
          query = query.eq('user_id', filter.userId!);
        }
        if (filter.recordType != null) {
          query = query.eq('record_type', filter.recordType!);
        }
      }
      var builder = query.order('timestamp', ascending: false);

      if (filter?.limit != null) {
        builder = builder.limit(filter!.limit!);
      }

      final data = await builder;
      return (data as List).map((e) => AuditLogEntry.fromMap(e)).toList();
    } catch (e) {
      debugPrint('Fetch audit logs error: $e');
      return [];
    }
  }

  /// Get audit log for a specific record
  Future<List<AuditLogEntry>> getRecordHistory(String recordId) async {
    if (_authService.currentUser?.role != UserRole.admin) return [];

    try {
      final data = await _supabase
          .from('audit_log')
          .select()
          .eq('record_id', recordId)
          .order('timestamp', ascending: false);

      return (data as List).map((e) => AuditLogEntry.fromMap(e)).toList();
    } catch (e) {
      debugPrint('Get record history error: $e');
      return [];
    }
  }

  /// Get recent activity summary
  Future<Map<String, dynamic>> getActivitySummary({int days = 7}) async {
    if (_authService.currentUser?.role != UserRole.admin) return {};

    try {
      final startDate = DateTime.now().subtract(Duration(days: days));
      final logs = await fetchLogs(
        filter: AuditFilter(startDate: startDate),
      );

      // Count by action
      final actionCounts = <String, int>{};
      final screenCounts = <String, int>{};
      final userCounts = <String, int>{};
      final dailyCounts = <String, int>{};

      for (final log in logs) {
        // Action counts
        actionCounts[log.action] = (actionCounts[log.action] ?? 0) + 1;
        
        // Screen counts
        screenCounts[log.screen] = (screenCounts[log.screen] ?? 0) + 1;
        
        // User counts
        if (log.userId != null) {
          userCounts[log.userId!] = (userCounts[log.userId!] ?? 0) + 1;
        }

        // Daily counts
        final dateKey = log.timestamp.toIso8601String().split('T')[0];
        dailyCounts[dateKey] = (dailyCounts[dateKey] ?? 0) + 1;
      }

      return {
        'total_actions': logs.length,
        'by_action': actionCounts,
        'by_screen': screenCounts,
        'by_user': userCounts,
        'by_day': dailyCounts,
        'period_days': days,
      };
    } catch (e) {
      debugPrint('Get activity summary error: $e');
      return {};
    }
  }

  /// Get login history
  Future<List<Map<String, dynamic>>> getLoginHistory({int limit = 50}) async {
    if (_authService.currentUser?.role != UserRole.admin) return [];

    try {
      final data = await _supabase
          .from('login_logs')
          .select()
          .order('login_at', ascending: false)
          .limit(limit);

      return List<Map<String, dynamic>>.from(data);
    } catch (e) {
      debugPrint('Get login history error: $e');
      return [];
    }
  }

  /// Export audit logs to Excel-compatible format
  Future<List<Map<String, dynamic>>> exportToExcel({AuditFilter? filter}) async {
    final logs = await fetchLogs(filter: filter);
    
    await _authService.logAudit(
      action: 'export',
      screen: 'audit_log',
      recordType: 'audit_export',
      newValues: {'items_count': logs.length},
    );

    return logs.map((l) => l.toExcelMap()).toList();
  }

  /// Search audit logs
  Future<List<AuditLogEntry>> search(String query) async {
    if (_authService.currentUser?.role != UserRole.admin) return [];

    try {
      // Search in action, screen, and record_type
      final data = await _supabase
          .from('audit_log')
          .select()
          .eq('admin_id', _authService.currentUser!.id)
          .or('action.ilike.%$query%,screen.ilike.%$query%,record_type.ilike.%$query%')
          .order('timestamp', ascending: false)
          .limit(100);

      return (data as List).map((e) => AuditLogEntry.fromMap(e)).toList();
    } catch (e) {
      debugPrint('Search audit logs error: $e');
      return [];
    }
  }

  /// Get available filter options
  Future<Map<String, List<String>>> getFilterOptions() async {
    return {
      'actions': [
        'create', 'update', 'delete', 'view', 'export',
        'login', 'logout', 'permission_grant', 'permission_revoke',
        'verify', 'unverify',
      ],
      'screens': [
        'cp99', 'cp100', 'remittance', 'reconciliation',
        'comparison', 'user_management', 'bank_management', 'audit_log',
      ],
    };
  }
}
