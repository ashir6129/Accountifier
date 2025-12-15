import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import 'auth_service.dart';
import 'cp99_service.dart';
import 'cp100_service.dart';
import 'remittance_service.dart';

/// Reconciliation result status
enum ReconciliationStatus {
  matched,      // Both CP99 and CP100 have matching entries
  cp99Only,    // Entry exists only in CP99 (receipt without payment posting)
  cp100Only,   // Entry exists only in CP100 (payment without receipt)
  mismatch,    // Amounts don't match between CP99 and CP100
}

/// Individual reconciliation item
class ReconciliationItem {
  final String? scrollNo;
  final String? dataNo;
  final DateTime? dataDate;
  final double? cp99Amount;
  final double? cp100Amount;
  final double difference;
  final ReconciliationStatus status;
  final String? bankCode;
  final String? bankName;

  ReconciliationItem({
    this.scrollNo,
    this.dataNo,
    this.dataDate,
    this.cp99Amount,
    this.cp100Amount,
    required this.difference,
    required this.status,
    this.bankCode,
    this.bankName,
  });

  factory ReconciliationItem.fromMap(Map<String, dynamic> map) {
    final status = switch (map['status']) {
      'matched' => ReconciliationStatus.matched,
      'cp99_only' => ReconciliationStatus.cp99Only,
      'cp100_only' => ReconciliationStatus.cp100Only,
      'mismatch' => ReconciliationStatus.mismatch,
      _ => ReconciliationStatus.mismatch,
    };

    return ReconciliationItem(
      scrollNo: map['scroll_no'],
      dataNo: map['data_no'],
      dataDate: map['data_date'] != null ? DateTime.parse(map['data_date']) : null,
      cp99Amount: map['cp99_amount']?.toDouble(),
      cp100Amount: map['cp100_amount']?.toDouble(),
      difference: (map['difference'] ?? 0).toDouble(),
      status: status,
      bankCode: map['bank_code'],
      bankName: map['bank_name'],
    );
  }

  Map<String, dynamic> toExcelMap() => {
    'Scroll No': scrollNo ?? '',
    'Data No': dataNo ?? '',
    'Data Date': dataDate?.toIso8601String().split('T')[0] ?? '',
    'CP-99 Amount': cp99Amount ?? 0,
    'CP-100 Amount': cp100Amount ?? 0,
    'Difference': difference,
    'Status': status.name,
    'Bank Code': bankCode ?? '',
    'Bank Name': bankName ?? '',
  };
}

/// Reconciliation summary
class ReconciliationSummary {
  final int totalItems;
  final int matchedCount;
  final int cp99OnlyCount;
  final int cp100OnlyCount;
  final int mismatchCount;
  final double totalCp99Amount;
  final double totalCp100Amount;
  final double totalDifference;
  final DateTime generatedAt;

  ReconciliationSummary({
    required this.totalItems,
    required this.matchedCount,
    required this.cp99OnlyCount,
    required this.cp100OnlyCount,
    required this.mismatchCount,
    required this.totalCp99Amount,
    required this.totalCp100Amount,
    required this.totalDifference,
    DateTime? generatedAt,
  }) : generatedAt = generatedAt ?? DateTime.now();

  double get matchPercentage => totalItems > 0 ? (matchedCount / totalItems) * 100 : 0;
  bool get hasDiscrepancies => cp99OnlyCount > 0 || cp100OnlyCount > 0 || mismatchCount > 0;
}

/// Remittance reconciliation item
class RemittanceReconciliationItem {
  final String? scrollNo;
  final DateTime? cp99Date;
  final DateTime? remittanceDate;
  final double? cp99Amount;
  final double? remittanceAmount;
  final double difference;
  final bool isMatched;
  final String? bankCode;
  final String? bankName;

  RemittanceReconciliationItem({
    this.scrollNo,
    this.cp99Date,
    this.remittanceDate,
    this.cp99Amount,
    this.remittanceAmount,
    required this.difference,
    required this.isMatched,
    this.bankCode,
    this.bankName,
  });
}

/// Reconciliation filter options
class ReconciliationFilter {
  final DateTime startDate;
  final DateTime endDate;
  final String? bankId;
  final bool showOnlyDiscrepancies;

  ReconciliationFilter({
    required this.startDate,
    required this.endDate,
    this.bankId,
    this.showOnlyDiscrepancies = false,
  });
}

/// Comparison type enum
enum ComparisonType { cp99VsCp100, cp99VsRemittance }

/// Comparison mode enum
enum ComparisonMode { bankWise, dateWise, balanceWise }

/// Aggregated comparison result for reconciliation
class ComparisonResult {
  final DateTime date;
  final String? bankId;
  final String? bankCode;
  final String? bankName;
  final String? subdivisionCode;
  final double cp99Amount;
  final double otherAmount;  // CP100 or Remittance amount
  final double difference;
  final bool isBalanced;

  ComparisonResult({
    required this.date,
    this.bankId,
    this.bankCode,
    this.bankName,
    this.subdivisionCode,
    required this.cp99Amount,
    required this.otherAmount,
    required this.difference,
    required this.isBalanced,
  });

  factory ComparisonResult.fromAggregation({
    required DateTime date,
    String? bankId,
    String? bankCode,
    String? bankName,
    String? subdivisionCode,
    required double cp99Amount,
    required double otherAmount,
  }) {
    final diff = cp99Amount - otherAmount;
    return ComparisonResult(
      date: date,
      bankId: bankId,
      bankCode: bankCode,
      bankName: bankName,
      subdivisionCode: subdivisionCode,
      cp99Amount: cp99Amount,
      otherAmount: otherAmount,
      difference: diff,
      isBalanced: diff.abs() < 0.01,
    );
  }
}

/// Comparison summary
class ComparisonSummary {
  final int totalRows;
  final int balancedCount;
  final int unbalancedCount;
  final double totalCp99Amount;
  final double totalOtherAmount;
  final double netDifference;

  ComparisonSummary({
    required this.totalRows,
    required this.balancedCount,
    required this.unbalancedCount,
    required this.totalCp99Amount,
    required this.totalOtherAmount,
    required this.netDifference,
  });

  factory ComparisonSummary.fromResults(List<ComparisonResult> results) {
    int balanced = 0;
    int unbalanced = 0;
    double totalCp99 = 0;
    double totalOther = 0;
    double netDiff = 0;

    for (final r in results) {
      totalCp99 += r.cp99Amount;
      totalOther += r.otherAmount;
      netDiff += r.difference;
      if (r.isBalanced) {
        balanced++;
      } else {
        unbalanced++;
      }
    }

    return ComparisonSummary(
      totalRows: results.length,
      balancedCount: balanced,
      unbalancedCount: unbalanced,
      totalCp99Amount: totalCp99,
      totalOtherAmount: totalOther,
      netDifference: netDiff,
    );
  }
}

/// Reconciliation Service
class ReconciliationService {
  static final ReconciliationService _instance = ReconciliationService._internal();
  factory ReconciliationService() => _instance;
  ReconciliationService._internal();

  SupabaseClient get _supabase => SupabaseConfig.client;
  final AuthService _authService = AuthService();
  final CP99Service _cp99Service = CP99Service();
  final CP100Service _cp100Service = CP100Service();
  final RemittanceService _remittanceService = RemittanceService();

  String? get _adminId {
    final user = _authService.currentUser;
    if (user == null) return null;
    return user.role == UserRole.admin ? user.id : user.adminId;
  }

  /// Compare CP99 vs CP100 entries
  Future<List<ReconciliationItem>> compareCp99VsCp100({
    required ReconciliationFilter filter,
  }) async {
    if (_adminId == null) return [];

    try {
      // Try using the database function first
      final result = await _supabase.rpc('reconcile_cp99_cp100', params: {
        'p_admin_id': _adminId,
        'p_start_date': filter.startDate.toIso8601String().split('T')[0],
        'p_end_date': filter.endDate.toIso8601String().split('T')[0],
        'p_bank_id': filter.bankId,
      });

      final items = (result as List).map((r) => ReconciliationItem.fromMap(r)).toList();

      // Log the action
      await _authService.logAudit(
        action: 'view',
        screen: 'reconciliation',
        recordType: 'cp99_cp100_comparison',
        newValues: {
          'start_date': filter.startDate.toIso8601String(),
          'end_date': filter.endDate.toIso8601String(),
          'bank_id': filter.bankId,
          'items_count': items.length,
        },
      );

      if (filter.showOnlyDiscrepancies) {
        return items.where((i) => i.status != ReconciliationStatus.matched).toList();
      }

      return items;
    } catch (e) {
      debugPrint('Database function failed, falling back to manual comparison: $e');
      return await _manualCompareCp99VsCp100(filter);
    }
  }

  /// Manual comparison when database function is not available
  Future<List<ReconciliationItem>> _manualCompareCp99VsCp100(
    ReconciliationFilter filter,
  ) async {
    try {
      // Fetch CP99 entries
      final cp99Entries = await _cp99Service.fetchAll(
        filter: CP99Filter(
          startDate: filter.startDate,
          endDate: filter.endDate,
          bankId: filter.bankId,
        ),
      );

      // Fetch CP100 entries
      final cp100Entries = await _cp100Service.fetchAll(
        filter: CP100Filter(
          startDate: filter.startDate,
          endDate: filter.endDate,
          bankId: filter.bankId,
        ),
      );

      // Create maps for matching by dataNo
      final cp99Map = <String, CP99Entry>{};
      for (final entry in cp99Entries) {
        final key = entry.dataNo;
        cp99Map[key] = entry;
      }

      final cp100Map = <String, CP100Entry>{};
      for (final entry in cp100Entries) {
        final key = entry.dataNo;
        cp100Map[key] = entry;
      }

      // Get all unique keys
      final allKeys = {...cp99Map.keys, ...cp100Map.keys};

      // Generate reconciliation items
      final items = <ReconciliationItem>[];
      for (final key in allKeys) {
        final cp99 = cp99Map[key];
        final cp100 = cp100Map[key];

        ReconciliationStatus status;
        double difference;

        if (cp99 != null && cp100 != null) {
          difference = cp99.amount - cp100.amount;
          status = difference.abs() < 0.01 
              ? ReconciliationStatus.matched 
              : ReconciliationStatus.mismatch;
        } else if (cp99 != null) {
          difference = cp99.amount;
          status = ReconciliationStatus.cp99Only;
        } else {
          difference = -(cp100!.amount);
          status = ReconciliationStatus.cp100Only;
        }

        items.add(ReconciliationItem(
          scrollNo: null,
          dataNo: cp99?.dataNo ?? cp100?.dataNo,
          dataDate: cp99?.dataDate ?? cp100?.dataDate,
          cp99Amount: cp99?.amount,
          cp100Amount: cp100?.amount,
          difference: difference,
          status: status,
          bankCode: cp99?.bankCode ?? cp100?.bankCode,
          bankName: cp99?.bankName ?? cp100?.bankName,
        ));
      }

      // Sort by date
      items.sort((a, b) => (b.dataDate ?? DateTime(1900)).compareTo(a.dataDate ?? DateTime(1900)));

      if (filter.showOnlyDiscrepancies) {
        return items.where((i) => i.status != ReconciliationStatus.matched).toList();
      }

      return items;
    } catch (e) {
      debugPrint('Manual comparison error: $e');
      return [];
    }
  }

  /// Generate reconciliation summary
  ReconciliationSummary generateSummary(List<ReconciliationItem> items) {
    int matchedCount = 0;
    int cp99OnlyCount = 0;
    int cp100OnlyCount = 0;
    int mismatchCount = 0;
    double totalCp99Amount = 0;
    double totalCp100Amount = 0;
    double totalDifference = 0;

    for (final item in items) {
      totalCp99Amount += item.cp99Amount ?? 0;
      totalCp100Amount += item.cp100Amount ?? 0;
      totalDifference += item.difference;

      switch (item.status) {
        case ReconciliationStatus.matched:
          matchedCount++;
          break;
        case ReconciliationStatus.cp99Only:
          cp99OnlyCount++;
          break;
        case ReconciliationStatus.cp100Only:
          cp100OnlyCount++;
          break;
        case ReconciliationStatus.mismatch:
          mismatchCount++;
          break;
      }
    }

    return ReconciliationSummary(
      totalItems: items.length,
      matchedCount: matchedCount,
      cp99OnlyCount: cp99OnlyCount,
      cp100OnlyCount: cp100OnlyCount,
      mismatchCount: mismatchCount,
      totalCp99Amount: totalCp99Amount,
      totalCp100Amount: totalCp100Amount,
      totalDifference: totalDifference,
    );
  }

  /// Compare CP99 with Remittances
  Future<List<RemittanceReconciliationItem>> compareWithRemittances({
    required ReconciliationFilter filter,
  }) async {
    if (_adminId == null) return [];

    try {
      // Fetch CP99 entries
      final cp99Entries = await _cp99Service.fetchAll(
        filter: CP99Filter(
          startDate: filter.startDate,
          endDate: filter.endDate,
          bankId: filter.bankId,
        ),
      );

      // Fetch Remittance entries
      final remittanceEntries = await _remittanceService.fetchAll(
        filter: RemittanceFilter(
          startDate: filter.startDate,
          endDate: filter.endDate,
          bankId: filter.bankId,
        ),
      );

      // Match by dataNo
      final cp99ByData = <String, CP99Entry>{};
      for (final entry in cp99Entries) {
        cp99ByData[entry.dataNo] = entry;
      }

      final remittanceByData = <String, RemittanceEntry>{};
      for (final entry in remittanceEntries) {
        if (entry.dataNo != null) {
          remittanceByData[entry.dataNo!] = entry;
        }
      }

      final allDataNos = {...cp99ByData.keys, ...remittanceByData.keys};

      final items = <RemittanceReconciliationItem>[];
      for (final dataNo in allDataNos) {
        final cp99 = cp99ByData[dataNo];
        final remittance = remittanceByData[dataNo];

        final difference = (cp99?.amount ?? 0) - (remittance?.amount ?? 0);
        final isMatched = cp99 != null && remittance != null && difference.abs() < 0.01;

        items.add(RemittanceReconciliationItem(
          scrollNo: null,
          cp99Date: cp99?.dataDate,
          remittanceDate: remittance?.remittanceDate,
          cp99Amount: cp99?.amount,
          remittanceAmount: remittance?.amount,
          difference: difference,
          isMatched: isMatched,
          bankCode: cp99?.bankCode ?? remittance?.bankCode,
          bankName: cp99?.bankName ?? remittance?.bankName,
        ));
      }

      // Log the action
    await _authService.logAudit(
      action: 'view',
      screen: 'reconciliation',
      recordType: 'cp99_remittance_comparison',
      newValues: {
        'start_date': filter.startDate.toIso8601String(),
        'end_date': filter.endDate.toIso8601String(),
        'items_count': items.length,
      },
    );

    // Sort unmatched items first, then by date
    items.sort((a, b) {
      if (!a.isMatched && b.isMatched) return -1;
      if (a.isMatched && !b.isMatched) return 1;
      return (b.cp99Date ?? DateTime(1900)).compareTo(a.cp99Date ?? DateTime(1900));
    });

    return items;
  } catch (e) {
    debugPrint('Compare with remittances error: $e');
    return [];
  }
  }

  /// Export reconciliation to Excel-compatible format
  Future<List<Map<String, dynamic>>> exportToExcel({
    required ReconciliationFilter filter,
  }) async {
    final items = await compareCp99VsCp100(filter: filter);
    
    await _authService.logAudit(
      action: 'export',
      screen: 'reconciliation',
      recordType: 'reconciliation_report',
      newValues: {'items_count': items.length},
    );

    return items.map((i) => i.toExcelMap()).toList();
  }

  /// Get discrepancy report for audit purposes
  Future<Map<String, dynamic>> getDiscrepancyReport({
    required ReconciliationFilter filter,
  }) async {
    final items = await compareCp99VsCp100(filter: filter);
    final summary = generateSummary(items);

    final discrepancies = items.where((i) => i.status != ReconciliationStatus.matched).toList();

    return {
      'summary': {
        'total_items': summary.totalItems,
        'matched_count': summary.matchedCount,
        'match_percentage': summary.matchPercentage.toStringAsFixed(2),
        'cp99_only_count': summary.cp99OnlyCount,
        'cp100_only_count': summary.cp100OnlyCount,
        'mismatch_count': summary.mismatchCount,
        'total_cp99_amount': summary.totalCp99Amount,
        'total_cp100_amount': summary.totalCp100Amount,
        'total_difference': summary.totalDifference,
      },
      'discrepancies': discrepancies.map((d) => d.toExcelMap()).toList(),
      'generated_at': DateTime.now().toIso8601String(),
      'filter': {
        'start_date': filter.startDate.toIso8601String(),
        'end_date': filter.endDate.toIso8601String(),
        'bank_id': filter.bankId,
      },
    };
  }

  // =====================================================
  // New Aggregated Comparison Methods
  // =====================================================

  /// Aggregate and compare entries for the given filter and comparison type
  Future<List<ComparisonResult>> compareAggregated({
    required ComparisonType comparisonType,
    required ComparisonMode mode,
    DateTime? startDate,
    DateTime? endDate,
    String? bankId,
  }) async {
    if (_adminId == null) return [];

    try {
      // Fetch CP99 entries
      final cp99Entries = await _cp99Service.fetchAll(
        filter: CP99Filter(
          startDate: startDate,
          endDate: endDate,
          bankId: bankId,
        ),
      );

      // Fetch other entries based on comparison type
      List<dynamic> otherEntries;
      if (comparisonType == ComparisonType.cp99VsCp100) {
        otherEntries = await _cp100Service.fetchAll(
          filter: CP100Filter(
            startDate: startDate,
            endDate: endDate,
            bankId: bankId,
          ),
        );
      } else {
        otherEntries = await _remittanceService.fetchAll(
          filter: RemittanceFilter(
            startDate: startDate,
            endDate: endDate,
            bankId: bankId,
          ),
        );
      }

      // Aggregate CP99 by date and bank
      final cp99Aggregated = <String, Map<String, dynamic>>{};
      for (final entry in cp99Entries) {
        final dateStr = entry.dataDate.toIso8601String().split('T')[0];
        final key = '${dateStr}_${entry.bankId ?? 'unknown'}';
        
        if (!cp99Aggregated.containsKey(key)) {
          cp99Aggregated[key] = {
            'date': entry.dataDate,
            'bankId': entry.bankId,
            'bankCode': entry.bankCode,
            'bankName': entry.bankName,
            'amount': 0.0,
          };
        }
        cp99Aggregated[key]!['amount'] = (cp99Aggregated[key]!['amount'] as double) + entry.amount;
      }

      // Aggregate other entries by date and bank
      final otherAggregated = <String, Map<String, dynamic>>{};
      for (final entry in otherEntries) {
        DateTime entryDate;
        String? entryBankId;
        String? entryBankCode;
        String? entryBankName;
        double entryAmount;

        if (comparisonType == ComparisonType.cp99VsCp100) {
          final e = entry as CP100Entry;
          entryDate = e.dataDate;
          entryBankId = e.bankId;
          entryBankCode = e.bankCode;
          entryBankName = e.bankName;
          entryAmount = e.amount;
        } else {
          final e = entry as RemittanceEntry;
          entryDate = e.remittanceDate;
          entryBankId = e.bankId;
          entryBankCode = e.bankCode;
          entryBankName = e.bankName;
          entryAmount = e.amount;
        }

        final dateStr = entryDate.toIso8601String().split('T')[0];
        final key = '${dateStr}_${entryBankId ?? 'unknown'}';
        
        if (!otherAggregated.containsKey(key)) {
          otherAggregated[key] = {
            'date': entryDate,
            'bankId': entryBankId,
            'bankCode': entryBankCode,
            'bankName': entryBankName,
            'amount': 0.0,
          };
        }
        otherAggregated[key]!['amount'] = (otherAggregated[key]!['amount'] as double) + entryAmount;
      }

      // Merge and create comparison results
      final allKeys = {...cp99Aggregated.keys, ...otherAggregated.keys};
      final results = <ComparisonResult>[];

      for (final key in allKeys) {
        final cp99Data = cp99Aggregated[key];
        final otherData = otherAggregated[key];

        final date = (cp99Data?['date'] ?? otherData?['date']) as DateTime;
        final bankId = (cp99Data?['bankId'] ?? otherData?['bankId']) as String?;
        final bankCode = (cp99Data?['bankCode'] ?? otherData?['bankCode']) as String?;
        final bankName = (cp99Data?['bankName'] ?? otherData?['bankName']) as String?;
        final cp99Amount = (cp99Data?['amount'] ?? 0.0) as double;
        final otherAmount = (otherData?['amount'] ?? 0.0) as double;

        results.add(ComparisonResult.fromAggregation(
          date: date,
          bankId: bankId,
          bankCode: bankCode,
          bankName: bankName,
          cp99Amount: cp99Amount,
          otherAmount: otherAmount,
        ));
      }

      // Sort by date (descending) then by bank code
      results.sort((a, b) {
        final dateCompare = b.date.compareTo(a.date);
        if (dateCompare != 0) return dateCompare;
        return (a.bankCode ?? '').compareTo(b.bankCode ?? '');
      });

      // In balanceWise mode, sort to show unbalanced items first but still show all
      if (mode == ComparisonMode.balanceWise) {
        results.sort((a, b) {
          // Show unbalanced items first
          if (!a.isBalanced && b.isBalanced) return -1;
          if (a.isBalanced && !b.isBalanced) return 1;
          // Then by date
          return b.date.compareTo(a.date);
        });
      }

      return results;
    } catch (e) {
      debugPrint('Compare aggregated error: $e');
      return [];
    }
  }

  /// Bank-wise comparison: compare by specific bank across date range
  Future<List<ComparisonResult>> compareBankWise({
    required ComparisonType comparisonType,
    required String bankId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    return compareAggregated(
      comparisonType: comparisonType,
      mode: ComparisonMode.bankWise,
      startDate: startDate,
      endDate: endDate,
      bankId: bankId,
    );
  }

  /// Date-wise comparison: compare all banks for a date range
  Future<List<ComparisonResult>> compareDateWise({
    required ComparisonType comparisonType,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    return compareAggregated(
      comparisonType: comparisonType,
      mode: ComparisonMode.dateWise,
      startDate: startDate,
      endDate: endDate,
    );
  }

  /// Balance-wise comparison: show only discrepancies
  Future<List<ComparisonResult>> compareBalanceWise({
    required ComparisonType comparisonType,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    return compareAggregated(
      comparisonType: comparisonType,
      mode: ComparisonMode.balanceWise,
      startDate: startDate,
      endDate: endDate,
    );
  }
}
