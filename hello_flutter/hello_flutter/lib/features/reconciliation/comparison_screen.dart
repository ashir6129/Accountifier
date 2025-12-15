import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme.dart';
import '../../services/reconciliation_service.dart';
import '../../services/bank_service.dart';

/// Comparison / Reconciliation Screen
/// Supports Bank-wise, Date-wise, and Balance-wise comparisons
/// for CP-99 vs CP-100 and CP-99 vs Remittance
class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({super.key});

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  // Services
  final ReconciliationService _reconciliationService = ReconciliationService();
  final BankService _bankService = BankService();

  // State
  ComparisonType _comparisonType = ComparisonType.cp99VsCp100;
  ComparisonMode _comparisonMode = ComparisonMode.bankWise;
  
  // Filter state
  List<Bank> _banks = [];
  Bank? _selectedBank;
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();
  bool _useDateRange = true;  // true = date range, false = single date
  bool _isLoadingBanks = true;
  bool _isLoadingResults = false;
  
  // Results
  List<ComparisonResult> _results = [];
  ComparisonSummary? _summary;
  
  // Scroll controllers
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadBanks();
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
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

  Future<void> _fetchResults() async {
    // Validate inputs
    if (_comparisonMode == ComparisonMode.bankWise && _selectedBank == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a bank first')),
      );
      return;
    }

    setState(() => _isLoadingResults = true);

    try {
      List<ComparisonResult> results;
      
      // For single date mode in bank-wise, set both dates to same
      final effectiveEndDate = (_comparisonMode == ComparisonMode.bankWise && !_useDateRange) 
          ? _startDate 
          : _endDate;
      
      switch (_comparisonMode) {
        case ComparisonMode.bankWise:
          results = await _reconciliationService.compareBankWise(
            comparisonType: _comparisonType,
            bankId: _selectedBank!.id,
            startDate: _startDate,
            endDate: effectiveEndDate,
          );
          break;
        case ComparisonMode.dateWise:
          results = await _reconciliationService.compareDateWise(
            comparisonType: _comparisonType,
            startDate: _startDate,
            endDate: _endDate,
          );
          break;
        case ComparisonMode.balanceWise:
          results = await _reconciliationService.compareBalanceWise(
            comparisonType: _comparisonType,
            startDate: _startDate,
            endDate: _endDate,
          );
          break;
      }

      if (mounted) {
        setState(() {
          _results = results;
          _summary = ComparisonSummary.fromResults(results);
          _isLoadingResults = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingResults = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error fetching results: $e')),
        );
      }
    }
  }

  Future<void> _generatePdf() async {
    if (_results.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No data to export')),
      );
      return;
    }

    final pdf = pw.Document();
    final dateFormat = DateFormat('dd/MM/yyyy');
    final currencyFormat = NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2);
    
    final comparisonLabel = _comparisonType == ComparisonType.cp99VsCp100 
        ? 'CP-99 vs CP-100' : 'CP-99 vs Remittance';
    final modeLabel = switch (_comparisonMode) {
      ComparisonMode.bankWise => 'Bank-wise',
      ComparisonMode.dateWise => 'Date-wise',
      ComparisonMode.balanceWise => 'Balance-wise (Discrepancies Only)',
    };
    final otherLabel = _comparisonType == ComparisonType.cp99VsCp100 ? 'CP-100' : 'Remittance';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Reconciliation Comparison Report',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text('Comparison: $comparisonLabel', style: const pw.TextStyle(fontSize: 10)),
            pw.Text('Mode: $modeLabel', style: const pw.TextStyle(fontSize: 10)),
            pw.Text('Period: ${dateFormat.format(_startDate)} to ${dateFormat.format(_endDate)}', style: const pw.TextStyle(fontSize: 10)),
            if (_selectedBank != null)
              pw.Text('Bank: ${_selectedBank!.bankName} (${_selectedBank!.bankCode})', style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 10),
          ],
        ),
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Bank', 'CP-99 Amount', '$otherLabel Amount', 'Difference', 'Status'],
            data: _results.map((r) => [
              dateFormat.format(r.date),
              r.bankCode ?? 'N/A',
              currencyFormat.format(r.cp99Amount),
              currencyFormat.format(r.otherAmount),
              currencyFormat.format(r.difference),
              r.isBalanced ? 'Balanced' : (r.difference > 0 ? 'Excess' : 'Short'),
            ]).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellHeight: 22,
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'Reconciliation_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Comparison / Reconciliation'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        actions: [
          if (_results.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_rounded),
              onPressed: _generatePdf,
              tooltip: 'Download PDF',
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Filters Section
            _buildFiltersSection(),
            
            // Results Section
            Expanded(
              child: _buildResultsSection(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFiltersSection() {
    return Container(
      padding: const EdgeInsets.all(12),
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
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Comparison Type Selection
            Text(
              'Comparison Type',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ComparisonType>(
                segments: const [
                  ButtonSegment(value: ComparisonType.cp99VsCp100, label: Text('CP-99 vs CP-100')),
                  ButtonSegment(value: ComparisonType.cp99VsRemittance, label: Text('CP-99 vs Remittance')),
                ],
                selected: {_comparisonType},
                onSelectionChanged: (selected) {
                  setState(() {
                    _comparisonType = selected.first;
                    _results = [];
                    _summary = null;
                  });
                },
                style: ButtonStyle(
                  textStyle: WidgetStateProperty.all(
                    const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
            const SizedBox(height: 12),
            
            // Comparison Mode Selection
            Text(
              'Mode',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ComparisonMode>(
                segments: const [
                  ButtonSegment(value: ComparisonMode.bankWise, label: Text('Bank')),
                  ButtonSegment(value: ComparisonMode.dateWise, label: Text('Date')),
                  ButtonSegment(value: ComparisonMode.balanceWise, label: Text('Balance')),
                ],
                selected: {_comparisonMode},
                onSelectionChanged: (selected) {
                  setState(() {
                    _comparisonMode = selected.first;
                    _results = [];
                    _summary = null;
                  });
                },
                style: ButtonStyle(
                  textStyle: WidgetStateProperty.all(
                    const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
            const SizedBox(height: 12),
            
            // Bank Selection (only for Bank-wise mode)
            if (_comparisonMode == ComparisonMode.bankWise) ...[
              _isLoadingBanks
                  ? const Center(child: CircularProgressIndicator())
                  : DropdownButtonFormField<Bank>(
                      value: _selectedBank,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Select Bank Code',
                        prefixIcon: const Icon(Icons.account_balance, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        isDense: true,
                      ),
                      items: _banks.map((bank) => DropdownMenuItem(
                        value: bank,
                        child: Text(
                          bank.bankCode,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      )).toList(),
                      onChanged: (bank) => setState(() => _selectedBank = bank),
                    ),
              // Display selected bank info
              if (_selectedBank != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 18, color: AppTheme.primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_selectedBank!.bankName} | ${_selectedBank!.subdivisionCode}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            
            // Date option: Single date or Date range (NOT for Balance-wise - shows all data)
            if (_comparisonMode != ComparisonMode.balanceWise) ...[
              Row(
                children: [
                  Text(
                    'Date:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  ChoiceChip(
                    label: const Text('Single'),
                    selected: !_useDateRange,
                    onSelected: (selected) {
                      if (selected) setState(() => _useDateRange = false);
                    },
                    visualDensity: VisualDensity.compact,
                    labelStyle: const TextStyle(fontSize: 11),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Range'),
                    selected: _useDateRange,
                    onSelected: (selected) {
                      if (selected) setState(() => _useDateRange = true);
                    },
                    visualDensity: VisualDensity.compact,
                    labelStyle: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (_comparisonMode == ComparisonMode.balanceWise) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Colors.orange[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Shows ALL unbalanced entries (no date filter)',
                        style: TextStyle(fontSize: 11, color: Colors.orange[800]),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            // Date Selection (NOT for Balance-wise mode)
            if (_comparisonMode != ComparisonMode.balanceWise && !_useDateRange) ...[
              // Single date picker
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _startDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => _startDate = picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey[400]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Selected Date', style: TextStyle(fontSize: 10, color: Colors.grey[600])),
                            Text(
                              DateFormat('dd MMM yyyy').format(_startDate),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                    ],
                  ),
                ),
              ),
            ] else if (_comparisonMode != ComparisonMode.balanceWise) ...[
              // Date Range pickers
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _startDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) {
                          setState(() => _startDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[400]!),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('From', style: TextStyle(fontSize: 9, color: Colors.grey[600])),
                                  Text(
                                    DateFormat('dd/MM/yy').format(_startDate),
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.calendar_today, size: 14, color: Colors.grey[600]),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _endDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) {
                          setState(() => _endDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[400]!),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('To', style: TextStyle(fontSize: 9, color: Colors.grey[600])),
                                  Text(
                                    DateFormat('dd/MM/yy').format(_endDate),
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.calendar_today, size: 14, color: Colors.grey[600]),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            
            // Compare Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoadingResults ? null : _fetchResults,
                icon: _isLoadingResults
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.compare_arrows, size: 18),
                label: const Text('Compare'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsSection() {
    if (_isLoadingResults) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_results.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.compare_arrows, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No comparison data',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Select filters and tap "Compare"',
              style: TextStyle(fontSize: 13, color: Colors.grey[500]),
            ),
          ],
        ),
      );
    }

    final dateFormat = DateFormat('dd/MM/yy');
    final currencyFormat = NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2);
    final otherLabel = _comparisonType == ComparisonType.cp99VsCp100 ? 'CP-100' : 'Remittance';

    // Table headers
    final headers = ['Date', 'Bank', 'CP-99', otherLabel, 'Diff', 'Status'];
    
    // Calculate total width - smaller columns to fit mobile
    final double totalWidth = 85.0 * 6 + 16;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Summary bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          color: AppTheme.primaryColor.withOpacity(0.1),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_results.length} rows | ${_summary?.balancedCount ?? 0} balanced | ${_summary?.unbalancedCount ?? 0} unbalanced',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Net: ${currencyFormat.format(_summary?.netDifference ?? 0)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: (_summary?.netDifference ?? 0) == 0 
                            ? AppTheme.successColor 
                            : ((_summary?.netDifference ?? 0) > 0 ? AppTheme.warningColor : AppTheme.errorColor),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _generatePdf,
                icon: const Icon(Icons.download, size: 20),
                tooltip: 'Download PDF',
              ),
            ],
          ),
        ),
        
        // Scrollable Table
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            controller: _horizontalScrollController,
            child: SizedBox(
              width: totalWidth,
              child: Column(
                children: [
                  // Table Header
                  Container(
                    color: AppTheme.primaryColor.withOpacity(0.15),
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                    child: Row(
                      children: headers.map((header) {
                        return Container(
                          width: 85,
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Text(
                            header,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 9,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  
                  // Table Body
                  Expanded(
                    child: ListView.builder(
                      controller: _verticalScrollController,
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final r = _results[index];
                        final statusColor = r.isBalanced 
                            ? AppTheme.successColor 
                            : (r.difference > 0 ? AppTheme.warningColor : AppTheme.errorColor);
                        final statusText = r.isBalanced ? 'OK' : (r.difference > 0 ? '+' : '-');
                        
                        return Container(
                          decoration: BoxDecoration(
                            color: r.isBalanced 
                                ? Colors.white 
                                : (r.difference > 0 
                                    ? Colors.orange.withOpacity(0.05) 
                                    : Colors.red.withOpacity(0.05)),
                            border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                          child: Row(
                            children: [
                              _buildCell(dateFormat.format(r.date), 85),
                              _buildCell(r.bankCode ?? 'N/A', 85),
                              _buildCell(currencyFormat.format(r.cp99Amount), 85),
                              _buildCell(currencyFormat.format(r.otherAmount), 85),
                              _buildCell(
                                currencyFormat.format(r.difference), 
                                85,
                                color: statusColor,
                                bold: true,
                              ),
                              Container(
                                width: 85,
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: statusColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    statusText,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: statusColor,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  
                  // Totals Row
                  Container(
                    color: AppTheme.primaryColor.withOpacity(0.2),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    child: Row(
                      children: [
                        _buildCell('TOTAL', 85, bold: true),
                        _buildCell('', 85),
                        _buildCell(currencyFormat.format(_summary?.totalCp99Amount ?? 0), 85, bold: true),
                        _buildCell(currencyFormat.format(_summary?.totalOtherAmount ?? 0), 85, bold: true),
                        _buildCell(
                          currencyFormat.format(_summary?.netDifference ?? 0), 
                          85, 
                          bold: true,
                          color: (_summary?.netDifference ?? 0) == 0 
                              ? AppTheme.successColor 
                              : ((_summary?.netDifference ?? 0) > 0 ? AppTheme.warningColor : AppTheme.errorColor),
                        ),
                        _buildCell('', 85),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCell(String text, double width, {Color? color, bool bold = false}) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: color ?? AppTheme.textPrimary,
          fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
