import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../services/bank_service.dart';
import '../../services/remittance_service.dart';
import '../../services/auth_service.dart';
import '../../core/permission_guard.dart';

/// Redesigned Remittance Screen with horizontal table layout
class RemittanceScreen extends StatefulWidget {
  const RemittanceScreen({super.key});

  @override
  State<RemittanceScreen> createState() => _RemittanceScreenState();
}

class _RemittanceScreenState extends State<RemittanceScreen> {
  final BankService _bankService = BankService();
  final RemittanceService _remittanceService = RemittanceService();
  final AuthService _authService = AuthService();
  
  // Bank data
  List<Bank> _banks = [];
  Bank? _selectedBank;
  bool _isLoadingBanks = false;
  
  // Table data
  final List<_EntryRow> _rows = [];
  bool _isSaving = false;
  
  // Totals
  double _progressiveTotal = 0;

  @override
  void initState() {
    super.initState();
    _loadBanks();
    _addRow(); // Start with one row
  }

  Future<void> _loadBanks() async {
    setState(() => _isLoadingBanks = true);
    try {
      final banks = await _bankService.fetchBanks();
      if (mounted) {
        setState(() {
          _banks = banks;
          _isLoadingBanks = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingBanks = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading banks: $e')),
        );
      }
    }
  }

  void _addRow() {
    setState(() {
      _rows.add(_EntryRow(
        remittanceDate: DateTime.now(),
        onUpdate: _calculateTotal,
      ));
      _calculateTotal();
    });
  }

  void _removeRow(int index) {
    if (_rows.length <= 1) return; // Keep at least one row
    setState(() {
      _rows[index].dispose();
      _rows.removeAt(index);
      _calculateTotal();
    });
  }

  void _calculateTotal() {
    double runningTotal = 0;
    for (var row in _rows) {
      runningTotal += row.calculatedAmount;
      row.progressiveTotal = runningTotal;
    }
    setState(() {
      _progressiveTotal = runningTotal;
    });
  }

  bool _validateRows() {
    for (int i = 0; i < _rows.length; i++) {
      final row = _rows[i];
      if (row.amountController.text.isEmpty || row.calculatedAmount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Row ${i + 1}: Amount is required')),
        );
        return false;
      }
    }
    return true;
  }

  Future<void> _saveAllRows() async {
    if (_selectedBank == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a bank first')),
      );
      return;
    }

    if (!_validateRows()) return;

    setState(() => _isSaving = true);

    try {
      int savedCount = 0;
      int failedCount = 0;

      for (var row in _rows) {
        // Parse amount expression just in case
        row.parseAmount();
        
        final entry = RemittanceEntry(
          bankId: _selectedBank!.id,
          remittanceDate: row.remittanceDate,
          amount: row.calculatedAmount,
          createdBy: _authService.currentUser?.id ?? 'anonymous',
        );

        final result = await _remittanceService.create(entry, bankCode: _selectedBank!.bankCode);
        if (result != null) {
          savedCount++;
        } else {
          failedCount++;
        }
      }
      
      if (mounted) {
        if (failedCount == 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$savedCount remittance entries saved successfully!'),
              backgroundColor: AppTheme.successColor,
            ),
          );
          // Clear rows
          setState(() {
            for (var row in _rows) {
              row.dispose();
            }
            _rows.clear();
            _addRow();
            _progressiveTotal = 0;
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Saved $savedCount, failed $failedCount entries'),
              backgroundColor: AppTheme.warningColor,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PermissionGuard(
      screenName: 'remittance',
      child: Scaffold(
        backgroundColor: Colors.grey[50], // Light background
        appBar: AppBar(
          title: const Text('Remittance Entry', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black87,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Column(
          children: [
            // Bank Selector Header
            _buildBankSelector(),
            
            // Main Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Scrollable Table Area
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Header Row
                                  _buildHeaderRow(),
                                  const SizedBox(height: 8),
                                  // Data Rows
                                  ..._rows.asMap().entries.map((entry) {
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 8.0),
                                      child: _buildTableRow(entry.key, entry.value),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      
                      // Footer (Totals & Actions)
                      _buildBottomBar(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBankSelector() {
    final isSmallScreen = MediaQuery.of(context).size.width < 600;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: isSmallScreen
        ? Column(
            children: [
              // Bank Code
              _isLoadingBanks
                  ? const Center(child: CircularProgressIndicator())
                  : DropdownButtonFormField<Bank>(
                      value: _selectedBank,
                      decoration: InputDecoration(
                        labelText: 'Bank Code',
                        prefixIcon: const Icon(Icons.account_balance, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      items: _banks.map((bank) => DropdownMenuItem(
                        value: bank,
                        child: Text(bank.bankCode),
                      )).toList(),
                      onChanged: (bank) => setState(() => _selectedBank = bank),
                    ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      readOnly: true,
                      controller: TextEditingController(text: _selectedBank?.bankName ?? ''),
                      decoration: InputDecoration(
                        labelText: 'Bank Name',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        filled: true,
                        fillColor: Colors.grey[100],
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        isDense: true,
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      readOnly: true,
                      controller: TextEditingController(text: _selectedBank?.subdivisionCode ?? ''),
                      decoration: InputDecoration(
                        labelText: 'Sub Division',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        filled: true,
                        fillColor: Colors.grey[100],
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        isDense: true,
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                flex: 2,
                child: _isLoadingBanks
                    ? const Center(child: CircularProgressIndicator())
                    : DropdownButtonFormField<Bank>(
                        value: _selectedBank,
                        decoration: InputDecoration(
                          labelText: 'Bank Code',
                          prefixIcon: const Icon(Icons.account_balance, size: 20),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: _banks.map((bank) => DropdownMenuItem(
                          value: bank,
                          child: Text(bank.bankCode),
                        )).toList(),
                        onChanged: (bank) => setState(() => _selectedBank = bank),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: TextFormField(
                  readOnly: true,
                  controller: TextEditingController(text: _selectedBank?.bankName ?? ''),
                  decoration: InputDecoration(
                    labelText: 'Bank Name',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[100],
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextFormField(
                  readOnly: true,
                  controller: TextEditingController(text: _selectedBank?.subdivisionCode ?? ''),
                  decoration: InputDecoration(
                    labelText: 'Sub Division',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[100],
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ),
            ],
          ),
    );
  }

  Widget _buildHeaderRow() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _headerCell('#', width: 40),
          _headerCell('Payment Date *', width: 150),
          _headerCell('Amount *', width: 180),
          _headerCell('Total Amount', width: 150),
          const SizedBox(width: 50), // Delete action
        ],
      ),
    );
  }

  Widget _headerCell(String text, {required double width}) {
    final isRequired = text.contains('*');
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 12,
          color: isRequired ? AppTheme.primaryColor : AppTheme.textPrimary,
        ),
      ),
    );
  }

  Widget _buildTableRow(int index, _EntryRow row) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.withOpacity(0.2))),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Index
          SizedBox(
            width: 40,
            child: Padding(
              padding: const EdgeInsets.only(top: 15),
              child: Text('${index + 1}', style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
          ),
          
          // Payment Date
          _dateField(
            width: 140,
            value: row.remittanceDate,
            hint: 'Payment Date',
            onChanged: (date) => setState(() => row.remittanceDate = date),
          ),
          
          // Amount (Runtime Calculator)
          _amountCalculatorField(row),
          
          // Progressive/Total Amount (auto-calculated, read-only)
          Container(
            width: 140,
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: AppTheme.successColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.successColor.withOpacity(0.3)),
            ),
            child: Text(
              NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2).format(row.progressiveTotal),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppTheme.successColor,
                fontSize: 14,
              ),
            ),
          ),
          
          // Delete
          SizedBox(
            width: 40,
            child: IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () => _removeRow(index),
              tooltip: 'Remove',
            ),
          ),
        ],
      ),
    );
  }

  Widget _textField({
    required double width,
    required TextEditingController controller,
    String? hint,
  }) {
    return Container(
      width: width,
      margin: const EdgeInsets.only(right: 10),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          isDense: true,
        ),
      ),
    );
  }

  Widget _dateField({
    required double width,
    required DateTime value,
    required Function(DateTime) onChanged,
    String? hint,
  }) {
    return Container(
      width: width,
      margin: const EdgeInsets.only(right: 10),
      child: InkWell(
        onTap: () async {
          final date = await showDatePicker(
            context: context,
            initialDate: value,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (date != null) onChanged(date);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            suffixIcon: const Icon(Icons.calendar_today, size: 16),
            isDense: true,
          ),
          child: Text(
            DateFormat('dd/MM/yyyy').format(value),
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ),
    );
  }

  Widget _amountCalculatorField(_EntryRow row) {
    return Container(
      width: 140,
      margin: const EdgeInsets.only(right: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: row.amountController,
            decoration: InputDecoration(
              hintText: 'Amount',
              prefixText: 'Rs. ',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              isDense: true,
            ),
            onChanged: (val) => row.parseAmount(),
            keyboardType: TextInputType.text, // Allow + - * /
          ),
          if (row.expressionError != null)
             Text(row.expressionError!, style: const TextStyle(color: Colors.red, fontSize: 10))
          else if (row.calculatedAmount != 0 && row.amountController.text != row.calculatedAmount.toString())
             Text('= ${row.calculatedAmount}', style: TextStyle(color: AppTheme.primaryColor, fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _dropdownField({
    required double width,
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
  }) {
    return Container(
      width: width,
      margin: const EdgeInsets.only(right: 10),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          isDense: true,
        ),
        items: items.map((e) => DropdownMenuItem(
          value: e,
          child: Text(e.toUpperCase(), style: const TextStyle(fontSize: 12)),
        )).toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.withOpacity(0.1))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            OutlinedButton.icon(
              onPressed: _addRow,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Row'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            const SizedBox(width: 12),
            Text('${_rows.length} row(s)', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
            const SizedBox(width: 24), // Spacer
            
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Text('Total: ', style: TextStyle(fontWeight: FontWeight.w500)),
                  Text(
                    NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2).format(_progressiveTotal),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blue),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            
            ElevatedButton.icon(
              onPressed: _isSaving ? null : _saveAllRows,
              icon: const Icon(Icons.save, size: 18),
              label: Text(_isSaving ? 'Saving...' : 'Save All'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Helper class to manage row state
class _EntryRow {
  final TextEditingController amountController = TextEditingController();
  
  DateTime remittanceDate;
  double calculatedAmount = 0;
  double progressiveTotal = 0;
  String? expressionError;
  final VoidCallback onUpdate;

  _EntryRow({
    required this.remittanceDate,
    required this.onUpdate,
  });

  void parseAmount() {
    final text = amountController.text.trim();
    if (text.isEmpty) {
      calculatedAmount = 0;
      expressionError = null;
      onUpdate();
      return;
    }

    try {
      // Basic expression parser (supports +)
      if (RegExp(r'^[0-9+\-*/.\s]+$').hasMatch(text)) {
        if (text.contains('+')) {
           final parts = text.split('+');
           double sum = 0;
           for (var p in parts) {
             sum += double.tryParse(p.trim()) ?? 0;
           }
           calculatedAmount = sum;
        } else {
           calculatedAmount = double.tryParse(text) ?? 0;
        }
        expressionError = null;
      } else {
        expressionError = 'Invalid chars';
        calculatedAmount = 0;
      }
    } catch (e) {
      expressionError = 'Error';
      calculatedAmount = 0;
    }
    onUpdate();
  }

  void dispose() {
    amountController.dispose();
  }
}
