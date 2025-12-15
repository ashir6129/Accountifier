import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../services/bank_service.dart';
import '../../services/cp99_service.dart';
import '../../services/auth_service.dart';

/// Redesigned CP-99 Screen with horizontal table layout
/// Features: Multi-row entry, runtime calculator for amounts, auto-calculated progressive totals
class CP99Screen extends StatefulWidget {
  const CP99Screen({super.key});

  @override
  State<CP99Screen> createState() => _CP99ScreenState();
}

class _CP99ScreenState extends State<CP99Screen> {
  final BankService _bankService = BankService();
  final CP99Service _cp99Service = CP99Service();
  final AuthService _authService = AuthService();
  // Bank data
  List<Bank> _banks = [];
  Bank? _selectedBank;
  bool _isLoadingBanks = true;
  
  // Table rows - each row is a map of field values
  final List<_EntryRow> _rows = [];
  
  // Scroll controller for horizontal scrolling
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();
  
  // Running progressive total
  double _progressiveTotal = 0;
  
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadBanks();
    _addRow(); // Start with one empty row
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
    for (var row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _loadBanks() async {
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
      }
    }
  }

  void _addRow() {
    setState(() {
      _rows.add(_EntryRow(
        onAmountChanged: _updateProgressiveTotal,
        rowNumber: _rows.length + 1,
      ));
    });
  }

  void _deleteRow(int index) {
    if (_rows.length > 1) {
      setState(() {
        _rows[index].dispose();
        _rows.removeAt(index);
        _renumberRows();
        _updateProgressiveTotal();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('At least one row is required')),
      );
    }
  }

  void _renumberRows() {
    for (int i = 0; i < _rows.length; i++) {
      _rows[i].rowNumber = i + 1;
    }
  }

  void _updateProgressiveTotal() {
    double total = 0;
    for (var row in _rows) {
      total += row.calculatedAmount;
      row.progressiveTotal = total;
    }
    setState(() {
      _progressiveTotal = total;
    });
  }

  bool _validateRows() {
    bool allValid = true;
    for (int i = 0; i < _rows.length; i++) {
      final row = _rows[i];
      if (row.paymentDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Row ${i + 1}: Payment Date is required')),
        );
        allValid = false;
        break;
      }
      if (row.receivingDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Row ${i + 1}: Receiving Date is required')),
        );
        allValid = false;
        break;
      }
      if (row.scrollCount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Row ${i + 1}: Scroll Count is required')),
        );
        allValid = false;
        break;
      }
      if (row.calculatedAmount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Row ${i + 1}: Amount is required')),
        );
        allValid = false;
        break;
      }
    }
    return allValid;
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
        final entry = CP99Entry(
          bankId: _selectedBank!.id,
          dataNo: row.dataNoController.text.trim().isEmpty 
              ? 'AUTO-${DateTime.now().millisecondsSinceEpoch}' 
              : row.dataNoController.text.trim(),
          dataDate: row.dataDate ?? DateTime.now(),
          paymentDate: row.paymentDate!,
          receivingDate: row.receivingDate,
          scrollCount: row.scrollCount,
          amount: row.calculatedAmount,
          totalAmount: row.progressiveTotal,
          remarks: row.remarksController.text.trim().isEmpty 
              ? null 
              : row.remarksController.text.trim(),
          createdBy: _authService.currentUser?.id ?? 'anonymous',
        );
        
        final result = await _cp99Service.create(entry, bankCode: _selectedBank!.bankCode);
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
              content: Text('$savedCount entries saved successfully!'),
              backgroundColor: AppTheme.successColor,
            ),
          );
          // Clear rows after successful save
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
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('CP-99 Receipts'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.save_rounded),
              onPressed: _saveAllRows,
              tooltip: 'Save All',
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Bank Selection Header
            _buildBankSelector(),
            
            // Table (header + rows scroll together horizontally)
            Expanded(
              child: _buildTable(),
            ),
            
            // Bottom Action Bar
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildTable() {
    // Total width of all columns
    const double totalWidth = 40 + 80 + 110 + 120 + 120 + 100 + 150 + 130 + 150 + 50 + 16;
    
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      controller: _horizontalScrollController,
      child: SizedBox(
        width: totalWidth,
        child: Column(
          children: [
            // Fixed Header Row
            Container(
              color: AppTheme.primaryColor.withOpacity(0.1),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Row(
                children: [
                  _headerCell('#', width: 40),
                  _headerCell('Data NO', width: 80),
                  _headerCell('Data Date', width: 110),
                  _headerCell('Payment Date *', width: 120),
                  _headerCell('Receiving *', width: 120),
                  _headerCell('Scroll Count *', width: 100),
                  _headerCell('Amount *', width: 150),
                  _headerCell('Progressive Total', width: 130),
                  _headerCell('Remarks', width: 150),
                  _headerCell('', width: 50), // Delete button column
                ],
              ),
            ),
            
            // Scrollable Body Rows
            Expanded(
              child: ListView.builder(
                controller: _verticalScrollController,
                itemCount: _rows.length,
                itemBuilder: (context, index) {
                  return _buildTableRow(index);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBankSelector() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 500;
    
    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Bank Code Dropdown
              _isLoadingBanks
                  ? const Center(child: CircularProgressIndicator())
                  : DropdownButtonFormField<Bank>(
                      value: _selectedBank,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Bank Code',
                        prefixIcon: const Icon(Icons.account_balance, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      items: _banks.map((bank) => DropdownMenuItem(
                        value: bank,
                        child: Text(bank.bankCode, style: const TextStyle(fontSize: 14)),
                      )).toList(),
                      onChanged: (bank) => setState(() => _selectedBank = bank),
                    ),
              const SizedBox(height: 8),
              // Bank Name and Subdivision in row
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      readOnly: true,
                      controller: TextEditingController(text: _selectedBank?.bankName ?? 'Select bank'),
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
                      controller: TextEditingController(text: _selectedBank?.subdivisionCode ?? '—'),
                      decoration: InputDecoration(
                        labelText: 'Sub Div',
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
              // Bank Code Dropdown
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
                          child: Text(bank.bankCode, style: const TextStyle(fontSize: 14)),
                        )).toList(),
                        onChanged: (bank) => setState(() => _selectedBank = bank),
                      ),
              ),
              const SizedBox(width: 12),
              // Bank Name (auto-filled)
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
              // Subdivision (auto-filled)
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
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildTableRow(int index) {
    final row = _rows[index];
    
    return Container(
      decoration: BoxDecoration(
        color: index % 2 == 0 ? Colors.white : Colors.grey[50],
        border: Border(
          bottom: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        child: Row(
          children: [
            // Row Number
            SizedBox(
              width: 40,
              child: Center(
                child: Text(
                  '${row.rowNumber}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ),
            
              // Data NO (optional)
            _textField(
              width: 80,
              controller: row.dataNoController,
              hint: 'Data NO',
            ),
            
              // Data Date (optional)
            _dateField(
              width: 110,
              value: row.dataDate,
              hint: 'Data Date',
              onChanged: (date) => setState(() => row.dataDate = date),
            ),
            
              // Payment Date (required)
            _dateField(
              width: 120,
              value: row.paymentDate,
              hint: 'Payment Date',
              isRequired: true,
              onChanged: (date) => setState(() => row.paymentDate = date),
            ),
            
              // Receiving Date (required)
            _dateField(
              width: 120,
              value: row.receivingDate,
              hint: 'Receiving',
              isRequired: true,
              onChanged: (date) => setState(() => row.receivingDate = date),
            ),
            
              // Scroll Count (required)
            _numberField(
              width: 100,
              controller: row.scrollCountController,
              hint: 'Scroll Count',
              onChanged: (val) {
                row.scrollCount = int.tryParse(val) ?? 0;
              },
            ),
            
            // Amount with calculator
            _amountCalculatorField(row),
            
            // Progressive Total (auto-calculated, read-only)
            SizedBox(
              width: 130,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.successColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.successColor.withOpacity(0.3)),
                ),
                child: Text(
                  NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2).format(row.progressiveTotal),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.successColor,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ),
            
              // Remarks (optional)
            _textField(
              width: 150,
              controller: row.remarksController,
              hint: 'Remarks',
            ),
            
            // Delete button
            SizedBox(
              width: 50,
              child: IconButton(
                icon: Icon(Icons.delete_outline, color: AppTheme.errorColor, size: 20),
                onPressed: () => _deleteRow(index),
                tooltip: 'Delete Row',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _textField({
    required double width,
    required TextEditingController controller,
    String? hint,
  }) {
    return SizedBox(
      width: width,
      child: TextFormField(
        controller: controller,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          isDense: true,
        ),
      ),
    );
  }

  Widget _numberField({
    required double width,
    required TextEditingController controller,
    String? hint,
    required Function(String) onChanged,
  }) {
    return SizedBox(
      width: width,
      child: TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          isDense: true,
        ),
        onChanged: onChanged,
      ),
    );
  }

  Widget _dateField({
    required double width,
    required DateTime? value,
    String? hint,
    bool isRequired = false,
    required Function(DateTime?) onChanged,
  }) {
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: () async {
          final date = await showDatePicker(
            context: context,
            initialDate: value ?? DateTime.now(),
            firstDate: DateTime(2020),
            lastDate: DateTime(2030),
          );
          onChanged(date);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(
              color: isRequired && value == null ? AppTheme.errorColor : Colors.grey[400]!,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value != null 
                      ? DateFormat('dd/MM/yy').format(value)
                      : hint ?? '',
                  style: TextStyle(
                    fontSize: 12,
                    color: value != null ? AppTheme.textPrimary : Colors.grey[400],
                  ),
                ),
              ),
              Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _amountCalculatorField(_EntryRow row) {
    return SizedBox(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: row.amountController,
            keyboardType: TextInputType.text,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'e.g. 23+45+100',
              hintStyle: TextStyle(color: Colors.grey[400], fontSize: 11),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              isDense: true,
              suffixIcon: Icon(Icons.calculate, size: 16, color: AppTheme.primaryColor),
            ),
            onChanged: (val) {
              row.calculateAmount();
              _updateProgressiveTotal();
            },
          ),
          if (row.calculatedAmount > 0 && row.amountController.text.contains('+'))
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '= Rs. ${NumberFormat('#,##0.##').format(row.calculatedAmount)}',
                style: TextStyle(
                  fontSize: 10,
                  color: AppTheme.successColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 500;
    
    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: isSmallScreen 
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top row: Add button and total
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _addRow,
                      icon: const Icon(Icons.add, size: 16),
                      label: Text('Add (${_rows.length})'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryColor,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Save button
                ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveAllRows,
                  icon: const Icon(Icons.save, size: 18),
                  label: const Text('Save All'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _addRow,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Row'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryColor,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${_rows.length} row(s)',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
                const Spacer(),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveAllRows,
                  icon: const Icon(Icons.save, size: 18),
                  label: const Text('Save All'),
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

/// Internal class to manage each entry row
class _EntryRow {
  int rowNumber;
  final VoidCallback onAmountChanged;
  
  final TextEditingController dataNoController = TextEditingController();
  final TextEditingController scrollCountController = TextEditingController(text: '1');
  final TextEditingController amountController = TextEditingController();
  final TextEditingController remarksController = TextEditingController();
  
  DateTime? dataDate;
  DateTime? paymentDate;
  DateTime? receivingDate;
  int scrollCount = 1;
  double calculatedAmount = 0;
  double progressiveTotal = 0;

  _EntryRow({
    required this.onAmountChanged,
    required this.rowNumber,
  });

  /// Calculate amount from expression like "23+45+100"
  void calculateAmount() {
    final expression = amountController.text.trim();
    if (expression.isEmpty) {
      calculatedAmount = 0;
      return;
    }
    
    try {
      // Split by + and sum
      final parts = expression.split('+');
      double total = 0;
      for (var part in parts) {
        final trimmed = part.trim();
        if (trimmed.isNotEmpty) {
          final num = double.tryParse(trimmed);
          if (num != null) {
            total += num;
          }
        }
      }
      calculatedAmount = total;
    } catch (e) {
      // Try parsing as single number
      calculatedAmount = double.tryParse(expression) ?? 0;
    }
  }

  void dispose() {
    dataNoController.dispose();
    scrollCountController.dispose();
    amountController.dispose();
    remarksController.dispose();
  }
}
