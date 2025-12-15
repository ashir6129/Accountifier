import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import 'auth_service.dart';

/// CP99 Entry model
class CP99Entry {
  final String? id;
  final String? bankId;
  final String? userId;
  final String dataNo;
  final DateTime dataDate;
  final DateTime paymentDate;
  final DateTime? receivingDate;
  final int scrollCount;
  final double amount;
  final double? totalAmount;
  final String? remarks;
  final DateTime createdAt;
  final String createdBy;
  final bool isVerified;
  final DateTime? verifiedAt;
  final String? verifiedBy;

  // Additional display fields
  final String? bankName;
  final String? bankCode;
  final String? adminName;
  final String? createdByName;
  final String? updatedByName;
  final String? verifiedByName;

  CP99Entry({
    this.id,
    this.bankId,
    this.userId,
    required this.dataNo,
    required this.dataDate,
    required this.paymentDate,
    this.receivingDate,
    this.scrollCount = 1,
    required this.amount,
    this.totalAmount,
    this.remarks,
    DateTime? createdAt,
    required this.createdBy,
    this.isVerified = false,
    this.verifiedAt,
    this.verifiedBy,
    this.bankName,
    this.bankCode,
    this.adminName,
    this.createdByName,
    this.updatedByName,
    this.verifiedByName,
  }) : createdAt = createdAt ?? DateTime.now();

  factory CP99Entry.fromMap(Map<String, dynamic> map) {
    return CP99Entry(
      id: map['id'],
      bankId: map['bank_id'],
      userId: map['user_id'],
      dataNo: map['data_no'] ?? '',
      dataDate: DateTime.parse(map['data_date']),
      paymentDate: DateTime.parse(map['payment_date']),
      receivingDate: map['receiving_date'] != null 
          ? DateTime.parse(map['receiving_date']) 
          : null,
      scrollCount: map['scroll_count'] ?? 1,
      amount: (map['amount'] ?? 0).toDouble(),
      totalAmount: map['total_amount']?.toDouble(),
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
    'data_no': dataNo,
    'data_date': dataDate.toIso8601String().split('T')[0],
    'payment_date': paymentDate.toIso8601String().split('T')[0],
    'receiving_date': receivingDate?.toIso8601String().split('T')[0],
    'scroll_count': scrollCount,
    'amount': amount,
    'total_amount': totalAmount ?? amount,
    'remarks': remarks,
    'created_by': createdBy,
  };
}

/// Filter options for CP99 queries
class CP99Filter {
  final DateTime? startDate;
  final DateTime? endDate;
  final String? bankId;
  final String? userId;
  final bool? isVerified;
  final String? searchQuery;

  CP99Filter({
    this.startDate,
    this.endDate,
    this.bankId,
    this.userId,
    this.isVerified,
    this.searchQuery,
  });
}

/// CP99 Service - Receipt entries management
class CP99Service {
  static final CP99Service _instance = CP99Service._internal();
  factory CP99Service() => _instance;
  CP99Service._internal();

  SupabaseClient get _supabase => SupabaseConfig.client;
  final AuthService _authService = AuthService();

  String? get _adminId {
    final user = _authService.currentUser;
    if (user == null) return null;
    return user.role == UserRole.admin ? user.id : user.adminId;
  }

  /// Fetch all CP99 entries for the current admin
  Future<List<CP99Entry>> fetchAll({CP99Filter? filter}) async {
    if (_adminId == null) return [];

    try {
      var query = _supabase
          .from('cp99_entries')
          .select('*, banks(bank_code, bank_name)')
          .eq('admin_id', _adminId!);

      // Apply filters
      if (filter != null) {
        if (filter.startDate != null) {
          query = query.gte('payment_date', filter.startDate!.toIso8601String().split('T')[0]);
        }
        if (filter.endDate != null) {
          query = query.lte('payment_date', filter.endDate!.toIso8601String().split('T')[0]);
        }
        if (filter.bankId != null) {
          query = query.eq('bank_id', filter.bankId!);
        }
        if (filter.userId != null) {
          query = query.eq('user_id', filter.userId!);
        }
        if (filter.isVerified != null) {
          query = query.eq('is_verified', filter.isVerified!);
        }
      }

      final data = await query.order('payment_date', ascending: false);
      return (data as List).map((e) => CP99Entry.fromMap(e)).toList();
    } catch (e) {
      debugPrint('Fetch CP99 entries error: $e');
      return [];
    }
  }

  /// Fetch entries by user (for regular users to see their entries)
  Future<List<CP99Entry>> fetchByUser() async {
    final user = _authService.currentUser;
    if (user == null || user.role != UserRole.user) return [];

    try {
      final data = await _supabase
          .from('cp99_entries')
          .select('*, banks(bank_code, bank_name)')
          .eq('user_id', user.id)
          .order('data_date', ascending: false);

      return (data as List).map((e) => CP99Entry.fromMap(e)).toList();
    } catch (e) {
      debugPrint('Fetch user CP99 entries error: $e');
      return [];
    }
  }

  /// Create a new CP99 entry
  Future<CP99Entry?> create(CP99Entry entry, {String? bankCode}) async {
    final user = _authService.currentUser;
    if (user == null || _adminId == null) return null;

    try {
      final insertData = entry.toInsertMap(_adminId!);
      // Only set user_id if the current user is a regular user.
      // Admins are not in the 'users' table, so setting user_id for them violates FK.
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
          : user.adminId; // For users, store admin reference

      final data = await _supabase
          .from('cp99_entries')
          .insert(insertData)
          .select('*, banks(bank_code, bank_name)')
          .single();

      // Log the action
      await _authService.logAudit(
        action: 'create',
        screen: 'cp99',
        recordId: data['id'],
        recordType: 'cp99_entry',
        newValues: insertData,
      );

      return CP99Entry.fromMap(data);
    } catch (e) {
      debugPrint('Create CP99 entry error: $e');
      return null;
    }
  }

  /// Create multiple entries at once
  Future<int> createBatch(List<CP99Entry> entries) async {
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
  Future<bool> update(String entryId, CP99Entry entry) async {
    final user = _authService.currentUser;
    if (user == null || _adminId == null) return false;

    try {
      // Get old values for audit
      final oldData = await _supabase
          .from('cp99_entries')
          .select()
          .eq('id', entryId)
          .single();

      final updateData = {
        'bank_id': entry.bankId,
        'data_no': entry.dataNo,
        'data_date': entry.dataDate.toIso8601String().split('T')[0],
        'payment_date': entry.paymentDate.toIso8601String().split('T')[0],
        'receiving_date': entry.receivingDate?.toIso8601String().split('T')[0],
        'scroll_count': entry.scrollCount,
        'amount': entry.amount,
        'total_amount': entry.totalAmount ?? entry.amount,
        'remarks': entry.remarks,
        'updated_at': DateTime.now().toIso8601String(),
        'updated_by': user.id,
      };

      await _supabase
          .from('cp99_entries')
          .update(updateData)
          .eq('id', entryId)
          .eq('admin_id', _adminId!);

      // Log the action
      await _authService.logAudit(
        action: 'update',
        screen: 'cp99',
        recordId: entryId,
        recordType: 'cp99_entry',
        oldValues: oldData,
        newValues: updateData,
      );

      return true;
    } catch (e) {
      debugPrint('Update CP99 entry error: $e');
      return false;
    }
  }

  /// Delete an entry
  Future<bool> delete(String entryId) async {
    if (_adminId == null) return false;

    try {
      // Get old values for audit
      final oldData = await _supabase
          .from('cp99_entries')
          .select()
          .eq('id', entryId)
          .single();

      await _supabase
          .from('cp99_entries')
          .delete()
          .eq('id', entryId)
          .eq('admin_id', _adminId!);

      // Log the action
      await _authService.logAudit(
        action: 'delete',
        screen: 'cp99',
        recordId: entryId,
        recordType: 'cp99_entry',
        oldValues: oldData,
      );

      return true;
    } catch (e) {
      debugPrint('Delete CP99 entry error: $e');
      return false;
    }
  }

  /// Verify an entry (admin only)
  Future<bool> verify(String entryId) async {
    final user = _authService.currentUser;
    if (user?.role != UserRole.admin) return false;

    try {
      await _supabase
          .from('cp99_entries')
          .update({
            'is_verified': true,
            'verified_at': DateTime.now().toIso8601String(),
            'verified_by': user!.id,
          })
          .eq('id', entryId)
          .eq('admin_id', user.id);

      await _authService.logAudit(
        action: 'verify',
        screen: 'cp99',
        recordId: entryId,
        recordType: 'cp99_entry',
      );

      return true;
    } catch (e) {
      debugPrint('Verify CP99 entry error: $e');
      return false;
    }
  }

  /// Unverify an entry (admin only)
  Future<bool> unverify(String entryId) async {
    final user = _authService.currentUser;
    if (user?.role != UserRole.admin) return false;

    try {
      await _supabase
          .from('cp99_entries')
          .update({
            'is_verified': false,
            'verified_at': null,
            'verified_by': null,
          })
          .eq('id', entryId)
          .eq('admin_id', user!.id);

      await _authService.logAudit(
        action: 'unverify',
        screen: 'cp99',
        recordId: entryId,
        recordType: 'cp99_entry',
      );

      return true;
    } catch (e) {
      debugPrint('Unverify CP99 entry error: $e');
      return false;
    }
  }

  /// Get summary statistics
  Future<Map<String, dynamic>> getSummary({CP99Filter? filter}) async {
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
  Future<List<Map<String, dynamic>>> exportToExcel({CP99Filter? filter}) async {
    final entries = await fetchAll(filter: filter);

    return entries.map((e) => {
      'Data No': e.dataNo,
      'Data Date': e.dataDate.toIso8601String().split('T')[0],
      'Payment Date': e.paymentDate.toIso8601String().split('T')[0],
      'Receiving Date': e.receivingDate?.toIso8601String().split('T')[0] ?? '',
      'Scroll Count': e.scrollCount,
      'Amount': e.amount,
      'Total Amount': e.totalAmount ?? e.amount,
      'Bank Code': e.bankCode ?? '',
      'Bank Name': e.bankName ?? '',
      'Remarks': e.remarks ?? '',
      'Verified': e.isVerified ? 'Yes' : 'No',
      'Created At': e.createdAt.toIso8601String(),
    }).toList();
  }
}
