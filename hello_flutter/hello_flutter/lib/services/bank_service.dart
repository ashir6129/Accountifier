import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';

/// Bank model
class Bank {
  final String id;
  final String bankCode;
  final String bankName;
  final String subdivisionCode;
  final String? subdivisionName;
  final bool isActive;
  final DateTime createdAt;

  Bank({
    required this.id,
    required this.bankCode,
    required this.bankName,
    required this.subdivisionCode,
    this.subdivisionName,
    this.isActive = true,
    required this.createdAt,
  });

  factory Bank.fromMap(Map<String, dynamic> map) {
    return Bank(
      id: map['id'] ?? '',
      bankCode: map['bank_code'] ?? '',
      bankName: map['bank_name'] ?? '',
      subdivisionCode: map['subdivision_code'] ?? '',
      subdivisionName: map['subdivision_name'],
      isActive: map['is_active'] ?? true,
      createdAt: DateTime.tryParse(map['created_at'] ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'bank_code': bankCode,
    'bank_name': bankName,
    'subdivision_code': subdivisionCode,
    'subdivision_name': subdivisionName,
    'is_active': isActive,
  };

  /// Display string for dropdowns
  String get displayName => '$bankCode - $bankName';

  /// Full display with subdivision
  String get fullDisplayName => '$bankCode - $bankName ($subdivisionCode)';
}

/// Bank Service for managing bank reference data
class BankService {
  static final BankService _instance = BankService._internal();
  factory BankService() => _instance;
  BankService._internal();

  SupabaseClient get _supabase => SupabaseConfig.client;

  // Cache for banks
  List<Bank>? _banksCache;
  DateTime? _cacheTimestamp;
  static const Duration _cacheValidity = Duration(minutes: 15);

  /// Clear the cache
  void clearCache() {
    _banksCache = null;
    _cacheTimestamp = null;
  }

  /// Check if cache is valid
  bool get _isCacheValid {
    if (_banksCache == null || _cacheTimestamp == null) return false;
    return DateTime.now().difference(_cacheTimestamp!) < _cacheValidity;
  }

  /// Fetch all active banks
  Future<List<Bank>> fetchBanks({bool forceRefresh = false}) async {
    if (!forceRefresh && _isCacheValid) {
      return _banksCache!;
    }

    try {
      final data = await _supabase
          .from('banks')
          .select()
          .eq('is_active', true)
          .order('bank_name');

      _banksCache = (data as List).map((b) => Bank.fromMap(b)).toList();
      _cacheTimestamp = DateTime.now();
      
      return _banksCache!;
    } catch (e) {
      debugPrint('Fetch banks error: $e');
      return _banksCache ?? [];
    }
  }

  /// Fetch all banks including inactive (admin only)
  Future<List<Bank>> fetchAllBanks() async {
    try {
      final data = await _supabase
          .from('banks')
          .select()
          .order('bank_name');

      return (data as List).map((b) => Bank.fromMap(b)).toList();
    } catch (e) {
      debugPrint('Fetch all banks error: $e');
      return [];
    }
  }

  /// Get bank by ID
  Future<Bank?> getBankById(String bankId) async {
    // Check cache first
    if (_isCacheValid) {
      final cached = _banksCache!.where((b) => b.id == bankId).firstOrNull;
      if (cached != null) return cached;
    }

    try {
      final data = await _supabase
          .from('banks')
          .select()
          .eq('id', bankId)
          .maybeSingle();

      return data != null ? Bank.fromMap(data) : null;
    } catch (e) {
      debugPrint('Get bank by ID error: $e');
      return null;
    }
  }

  /// Get bank by code
  Future<Bank?> getBankByCode(String bankCode) async {
    // Check cache first
    if (_isCacheValid) {
      final cached = _banksCache!.where((b) => b.bankCode == bankCode).firstOrNull;
      if (cached != null) return cached;
    }

    try {
      final data = await _supabase
          .from('banks')
          .select()
          .eq('bank_code', bankCode)
          .maybeSingle();

      return data != null ? Bank.fromMap(data) : null;
    } catch (e) {
      debugPrint('Get bank by code error: $e');
      return null;
    }
  }

  /// Search banks by name or code
  Future<List<Bank>> searchBanks(String query) async {
    if (query.isEmpty) return fetchBanks();

    // Search in cache first if available
    if (_isCacheValid) {
      final queryLower = query.toLowerCase();
      return _banksCache!.where((b) =>
        b.bankCode.toLowerCase().contains(queryLower) ||
        b.bankName.toLowerCase().contains(queryLower) ||
        b.subdivisionCode.toLowerCase().contains(queryLower)
      ).toList();
    }

    try {
      final data = await _supabase
          .from('banks')
          .select()
          .eq('is_active', true)
          .or('bank_code.ilike.%$query%,bank_name.ilike.%$query%,subdivision_code.ilike.%$query%')
          .order('bank_name')
          .limit(20);

      return (data as List).map((b) => Bank.fromMap(b)).toList();
    } catch (e) {
      debugPrint('Search banks error: $e');
      return [];
    }
  }

  /// Get banks by subdivision
  Future<List<Bank>> getBanksBySubdivision(String subdivisionCode) async {
    // Check cache first
    if (_isCacheValid) {
      return _banksCache!.where((b) => b.subdivisionCode == subdivisionCode).toList();
    }

    try {
      final data = await _supabase
          .from('banks')
          .select()
          .eq('subdivision_code', subdivisionCode)
          .eq('is_active', true)
          .order('bank_name');

      return (data as List).map((b) => Bank.fromMap(b)).toList();
    } catch (e) {
      debugPrint('Get banks by subdivision error: $e');
      return [];
    }
  }

  /// Get unique subdivisions
  Future<List<String>> getSubdivisions() async {
    if (_isCacheValid) {
      return _banksCache!.map((b) => b.subdivisionCode).toSet().toList()..sort();
    }

    try {
      final data = await _supabase
          .from('banks')
          .select('subdivision_code')
          .eq('is_active', true);

      final subdivisions = (data as List)
          .map((d) => d['subdivision_code'] as String)
          .toSet()
          .toList();
      subdivisions.sort();
      return subdivisions;
    } catch (e) {
      debugPrint('Get subdivisions error: $e');
      return [];
    }
  }

  // =====================================================
  // Admin Methods
  // =====================================================

  /// Create a new bank
  Future<Bank?> createBank({
    required String bankCode,
    required String bankName,
    required String subdivisionCode,
    String? subdivisionName,
  }) async {
    try {
      final data = await _supabase.from('banks').insert({
        'bank_code': bankCode,
        'bank_name': bankName,
        'subdivision_code': subdivisionCode,
        'subdivision_name': subdivisionName,
        'is_active': true,
      }).select().single();

      clearCache();
      return Bank.fromMap(data);
    } catch (e) {
      debugPrint('Create bank error: $e');
      return null;
    }
  }

  /// Update a bank
  Future<bool> updateBank(String bankId, {
    String? bankCode,
    String? bankName,
    String? subdivisionCode,
    String? subdivisionName,
    bool? isActive,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updated_at': DateTime.now().toIso8601String(),
      };
      
      if (bankCode != null) updates['bank_code'] = bankCode;
      if (bankName != null) updates['bank_name'] = bankName;
      if (subdivisionCode != null) updates['subdivision_code'] = subdivisionCode;
      if (subdivisionName != null) updates['subdivision_name'] = subdivisionName;
      if (isActive != null) updates['is_active'] = isActive;

      await _supabase.from('banks').update(updates).eq('id', bankId);
      clearCache();
      return true;
    } catch (e) {
      debugPrint('Update bank error: $e');
      return false;
    }
  }

  /// Delete a bank (soft delete by setting is_active = false)
  Future<bool> deleteBank(String bankId) async {
    try {
      await _supabase.from('banks').update({
        'is_active': false,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', bankId);
      
      clearCache();
      return true;
    } catch (e) {
      debugPrint('Delete bank error: $e');
      return false;
    }
  }

  /// Import banks from a list (for bulk import)
  Future<int> importBanks(List<Map<String, dynamic>> banks) async {
    int successCount = 0;
    
    for (final bank in banks) {
      try {
        await _supabase.from('banks').upsert({
          'bank_code': bank['bank_code'],
          'bank_name': bank['bank_name'],
          'subdivision_code': bank['subdivision_code'],
          'subdivision_name': bank['subdivision_name'],
          'is_active': true,
        }, onConflict: 'bank_code');
        successCount++;
      } catch (e) {
        debugPrint('Import bank error: $e');
      }
    }
    
    clearCache();
    return successCount;
  }
}
