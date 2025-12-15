import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import 'auth_service.dart';

/// Remittance Entry model
class RemittanceEntry {
  final String? id;
  final String? bankId;
  final String? userId;
  final DateTime remittanceDate;
  final String? dataNo;
  final double amount;
  final String? remarks;
  final DateTime createdAt;
  final String createdBy;
  final bool isVerified;
  final DateTime? verifiedAt;
  final String? verifiedBy;

  // Additional display fields
  final String? bankName;
  final String? bankCode;
  final String? subdivisionCode;
  final String? adminName;
  final String? createdByName;
  final String? updatedByName;
  final String? verifiedByName;

  RemittanceEntry({
    this.id,
    this.bankId,
    this.userId,
    required this.remittanceDate,
    this.dataNo,
    required this.amount,
    this.remarks,
    DateTime? createdAt,
    required this.createdBy,
    this.isVerified = false,
    this.verifiedAt,
    this.verifiedBy,
    this.bankName,
    this.bankCode,
    this.subdivisionCode,
    this.adminName,
    this.createdByName,
    this.updatedByName,
    this.verifiedByName,
  }) : createdAt = createdAt ?? DateTime.now();

  factory RemittanceEntry.fromMap(Map<String, dynamic> map) {
    return RemittanceEntry(
      id: map['id'],
      bankId: map['bank_id'],
      userId: map['user_id'],
      remittanceDate: DateTime.parse(map['remittance_date']),
      dataNo: map['data_no'],
      amount: (map['amount'] ?? 0).toDouble(),
      remarks: map['remarks'],
      createdAt: DateTime.parse(map['created_at']),
      createdBy: map['created_by'] ?? '',
      isVerified: map['is_verified'] ?? false,
      verifiedAt: map['verified_at'] != null 
          ? DateTime.parse(map['verified_at']) 
          : null,
      verifiedBy: map['verified_by'],
      bankName: map['bank_name'] ?? map['banks']?['bank_name'],
      bankCode: map['bank_code'] ?? map['banks']?['bank_code'],
      subdivisionCode: map['banks']?['subdivision_code'],
      adminName: map['admin_name'],
      createdByName: map['created_by_name'] ?? map['created_by_user']?['display_name'],
      updatedByName: map['updated_by_name'] ?? map['updated_by_user']?['display_name'],
      verifiedByName: map['verified_by_admin']?['display_name'],
    );
  }

  Map<String, dynamic> toInsertMap(String adminId) => {
    'admin_id': adminId,
    'bank_id': bankId,
    'user_id': userId,
    'remittance_date': remittanceDate.toIso8601String().split('T')[0],
    'data_no': dataNo,
    'amount': amount,
    'remarks': remarks,
    'created_by': createdBy,
  };
}

/// Filter options for Remittance queries
class RemittanceFilter {
  final DateTime? startDate;
  final DateTime? endDate;
  final String? bankId;
  final String? userId;
  final String? remittanceType;
  final bool? isVerified;
  final String? searchQuery;

  RemittanceFilter({
    this.startDate,
    this.endDate,
    this.bankId,
    this.userId,
    this.remittanceType,
    this.isVerified,
    this.searchQuery,
  });
}

/// Remittance Service - Remittance entries management
class RemittanceService {
  static final RemittanceService _instance = RemittanceService._internal();
  factory RemittanceService() => _instance;
  RemittanceService._internal();

  SupabaseClient get _supabase => SupabaseConfig.client;
  final AuthService _authService = AuthService();

  String? get _adminId {
    final user = _authService.currentUser;
    if (user == null) return null;
    return user.role == UserRole.admin ? user.id : user.adminId;
  }

  /// Fetch all remittance entries for the current admin
  Future<List<RemittanceEntry>> fetchAll({RemittanceFilter? filter}) async {
    if (_adminId == null) return [];

    try {
      var query = _supabase
          .from('remittance_entries')
          .select('*, banks(bank_code, bank_name, subdivision_code)')
          .eq('admin_id', _adminId!);

      // Apply filters
      if (filter != null) {
        if (filter.startDate != null) {
          query = query.gte('remittance_date', filter.startDate!.toIso8601String().split('T')[0]);
        }
        if (filter.endDate != null) {
          query = query.lte('remittance_date', filter.endDate!.toIso8601String().split('T')[0]);
        }
        if (filter.bankId != null) {
          query = query.eq('bank_id', filter.bankId!);
        }
        if (filter.userId != null) {
          query = query.eq('user_id', filter.userId!);
        }
        if (filter.remittanceType != null) {
          query = query.eq('remittance_type', filter.remittanceType!);
        }
        if (filter.isVerified != null) {
          query = query.eq('is_verified', filter.isVerified!);
        }
      }

      final data = await query.order('remittance_date', ascending: false);
      return (data as List).map((e) => RemittanceEntry.fromMap(e)).toList();
    } catch (e) {
      debugPrint('Fetch remittance entries error: $e');
      return [];
    }
  }

  /// Fetch entries by user (for regular users to see their own entries only)
  Future<List<RemittanceEntry>> fetchByUser() async {
    final user = _authService.currentUser;
    if (user == null || user.role != UserRole.user) return [];

    try {
      final data = await _supabase
          .from('remittance_entries')
          .select('*, banks(bank_code, bank_name, subdivision_code)')
          .eq('user_id', user.id)
          .order('remittance_date', ascending: false);

      return (data as List).map((e) => RemittanceEntry.fromMap(e)).toList();
    } catch (e) {
      debugPrint('Fetch user remittance entries error: $e');
      return [];
    }
  }

  /// Create a new remittance entry
  Future<RemittanceEntry?> create(RemittanceEntry entry, {String? bankCode}) async {
    final user = _authService.currentUser;
    if (user == null || _adminId == null) return null;

    try {
      final insertData = entry.toInsertMap(_adminId!);
      // Only set user_id if the current user is a regular user.
      if (user.role == UserRole.user) {
        insertData['user_id'] = user.id;
      } else {
        insertData['user_id'] = null;
      }
      insertData['created_by'] = user.id;
      insertData['created_by_name'] = user.displayName;
      
      // Add display fields for database visibility
      if (bankCode != null) {
        insertData['bank_code'] = bankCode;
      }
      // Get admin name from current user's context
      insertData['admin_name'] = user.role == UserRole.admin 
          ? user.displayName 
          : user.adminId;

      final data = await _supabase
          .from('remittance_entries')
          .insert(insertData)
          .select('*, banks(bank_code, bank_name, subdivision_code)')
          .single();

      // Log the action
      await _authService.logAudit(
        action: 'create',
        screen: 'remittance',
        recordId: data['id'],
        recordType: 'remittance_entry',
        newValues: insertData,
      );

      return RemittanceEntry.fromMap(data);
    } catch (e) {
      debugPrint('Create remittance entry error: $e');
      return null;
    }
  }

  /// Create multiple entries at once
  Future<int> createBatch(List<RemittanceEntry> entries) async {
    final user = _authService.currentUser;
    if (user == null || _adminId == null) return 0;

    int successCount = 0;
    for (final entry in entries) {
      final result = await create(entry);
      if (result != null) successCount++;
    }
    return successCount;
  }

  /// Update an existing entry
  Future<bool> update(String entryId, RemittanceEntry entry) async {
    final user = _authService.currentUser;
    if (user == null || _adminId == null) return false;

    try {
      // Get old values for audit
      final oldData = await _supabase
          .from('remittance_entries')
          .select()
          .eq('id', entryId)
          .single();

      final updateData = {
        'bank_id': entry.bankId,
        'remittance_date': entry.remittanceDate.toIso8601String().split('T')[0],
        'data_no': entry.dataNo,
        'amount': entry.amount,
        'remarks': entry.remarks,
        'updated_at': DateTime.now().toIso8601String(),
        'updated_by': user.id,
      };

      await _supabase
          .from('remittance_entries')
          .update(updateData)
          .eq('id', entryId)
          .eq('admin_id', _adminId!);

      // Log the action
      await _authService.logAudit(
        action: 'update',
        screen: 'remittance',
        recordId: entryId,
        recordType: 'remittance_entry',
        oldValues: oldData,
        newValues: updateData,
      );

      return true;
    } catch (e) {
      debugPrint('Update remittance entry error: $e');
      return false;
    }
  }

  /// Delete an entry
  Future<bool> delete(String entryId) async {
    if (_adminId == null) return false;

    try {
      // Get old values for audit
      final oldData = await _supabase
          .from('remittance_entries')
          .select()
          .eq('id', entryId)
          .single();

      await _supabase
          .from('remittance_entries')
          .delete()
          .eq('id', entryId)
          .eq('admin_id', _adminId!);

      // Log the action
      await _authService.logAudit(
        action: 'delete',
        screen: 'remittance',
        recordId: entryId,
        recordType: 'remittance_entry',
        oldValues: oldData,
      );

      return true;
    } catch (e) {
      debugPrint('Delete remittance entry error: $e');
      return false;
    }
  }

  /// Verify an entry (admin only)
  Future<bool> verify(String entryId) async {
    final user = _authService.currentUser;
    if (user?.role != UserRole.admin) return false;

    try {
      await _supabase
          .from('remittance_entries')
          .update({
            'is_verified': true,
            'verified_at': DateTime.now().toIso8601String(),
            'verified_by': user!.id,
          })
          .eq('id', entryId)
          .eq('admin_id', user.id);

      await _authService.logAudit(
        action: 'verify',
        screen: 'remittance',
        recordId: entryId,
        recordType: 'remittance_entry',
      );

      return true;
    } catch (e) {
      debugPrint('Verify remittance entry error: $e');
      return false;
    }
  }

  /// Unverify an entry (admin only)
  Future<bool> unverify(String entryId) async {
    final user = _authService.currentUser;
    if (user?.role != UserRole.admin) return false;

    try {
      await _supabase
          .from('remittance_entries')
          .update({
            'is_verified': false,
            'verified_at': null,
            'verified_by': null,
          })
          .eq('id', entryId)
          .eq('admin_id', user!.id);

      await _authService.logAudit(
        action: 'unverify',
        screen: 'remittance',
        recordId: entryId,
        recordType: 'remittance_entry',
      );

      return true;
    } catch (e) {
      debugPrint('Unverify remittance entry error: $e');
      return false;
    }
  }

  /// Get summary statistics
  Future<Map<String, dynamic>> getSummary({RemittanceFilter? filter}) async {
    final entries = await fetchAll(filter: filter);

    double totalAmount = 0;
    int totalCount = entries.length;
    int verifiedCount = 0;

    for (final entry in entries) {
      totalAmount += entry.amount;
      if (entry.isVerified) verifiedCount++;
    }

    return {
      'total_count': totalCount,
      'total_amount': totalAmount,
      'verified_count': verifiedCount,
      'unverified_count': totalCount - verifiedCount,
    };
  }

  /// Export entries to a format compatible with Excel
  Future<List<Map<String, dynamic>>> exportToExcel({RemittanceFilter? filter}) async {
    final entries = await fetchAll(filter: filter);

    return entries.map((e) => {
      'Remittance Date': e.remittanceDate.toIso8601String().split('T')[0],
      'Data No': e.dataNo ?? '',
      'Amount': e.amount,
      'Bank Code': e.bankCode ?? '',
      'Bank Name': e.bankName ?? '',
      'Remarks': e.remarks ?? '',
      'Verified': e.isVerified ? 'Yes' : 'No',
      'Created At': e.createdAt.toIso8601String(),
    }).toList();
  }
}
