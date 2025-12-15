import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme.dart';
import '../../services/remittance_service.dart';
import '../../services/bank_service.dart';

/// CP-102 Report Screen
/// Generates remittance reports grouped by bank code within subdivision
/// Supports monthly, yearly, and date range filtering
class CP102Screen extends StatefulWidget {
  const CP102Screen({super.key});

  @override
  State<CP102Screen> createState() => _CP102ScreenState();
}

enum ReportPeriod { monthly, yearly, dateRange, specificDate }

class _CP102ScreenState extends State<CP102Screen> {
  final RemittanceService _remittanceService = RemittanceService();
  final BankService _bankService = BankService();

  // State
  ReportPeriod _selectedPeriod = ReportPeriod.monthly;
  DateTime _selectedDate = DateTime.now();
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();
  
  List<String> _subdivisions = [];
  String? _selectedSubdivision;
  bool _isLoadingSubdivisions = true;
  bool _isLoadingReport = false;
  
  // Report data
  List<Map<String, dynamic>> _reportData = [];
  double _totalAmount = 0;

  @override
  void initState() {
    super.initState();
    _loadSubdivisions();
  }

  Future<void> _loadSubdivisions() async {
    try {
      final subdivisions = await _bankService.getSubdivisions();
      if (mounted) {
        setState(() {
          _subdivisions = subdivisions;
          _isLoadingSubdivisions = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingSubdivisions = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading subdivisions: $e')),
        );
      }
    }
  }

  Future<void> _generateReport() async {
    if (_selectedSubdivision == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a subdivision')),
      );
      return;
    }

    setState(() => _isLoadingReport = true);

    try {
      // Get date range based on selected period
      DateTime startDate, endDate;
      
      switch (_selectedPeriod) {
        case ReportPeriod.monthly:
          startDate = DateTime(_selectedDate.year, _selectedDate.month, 1);
          endDate = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
          break;
        case ReportPeriod.yearly:
          startDate = DateTime(_selectedDate.year, 1, 1);
          endDate = DateTime(_selectedDate.year, 12, 31);
          break;
        case ReportPeriod.dateRange:
          startDate = _startDate;
          endDate = _endDate;
          break;
        case ReportPeriod.specificDate:
          startDate = _selectedDate;
          endDate = _selectedDate;
          break;
      }

      // Fetch all remittance entries for the date range
      final entries = await _remittanceService.fetchAll(
        filter: RemittanceFilter(
          startDate: startDate,
          endDate: endDate,
        ),
      );

      // Get banks for the selected subdivision
      final banks = await _bankService.fetchBanks();
      final subdivisionBanks = banks
          .where((b) => b.subdivisionCode == _selectedSubdivision)
          .toList();
      
      // Build report data - group by bank code
      Map<String, double> bankAmounts = {};
      
      for (final bank in subdivisionBanks) {
        bankAmounts[bank.bankCode] = 0;
      }
      
      for (final entry in entries) {
        final bank = banks.firstWhere(
          (b) => b.id == entry.bankId,
          orElse: () => Bank(
            id: '', 
            bankCode: 'Unknown', 
            bankName: '', 
            subdivisionCode: '', 
            subdivisionName: '',
            createdAt: DateTime.now(),
          ),
        );
        
        if (bank.subdivisionCode == _selectedSubdivision) {
          bankAmounts[bank.bankCode] = (bankAmounts[bank.bankCode] ?? 0) + entry.amount;
        }
      }
      
      // Convert to list and sort by bank code
      List<Map<String, dynamic>> reportData = [];
      double total = 0;
      
      final sortedBankCodes = bankAmounts.keys.toList()..sort();
      
      for (int i = 0; i < sortedBankCodes.length; i++) {
        final bankCode = sortedBankCodes[i];
        final amount = bankAmounts[bankCode] ?? 0;
        total += amount;
        
        reportData.add({
          'sNo': i + 1,
          'bankCode': bankCode,
          'amount': amount,
        });
      }

      if (mounted) {
        setState(() {
          _reportData = reportData;
          _totalAmount = total;
          _isLoadingReport = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingReport = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating report: $e')),
        );
      }
    }
  }

  Future<void> _exportToPdf() async {
    if (_reportData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No report data to export')),
      );
      return;
    }

    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Header
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 2),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'CP-102 REMITTANCE REPORT',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Sub Division: $_selectedSubdivision',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Period: ${_getPeriodString()}',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 20),
            
            // Table
            pw.Table(
              border: pw.TableBorder.all(width: 1),
              columnWidths: {
                0: const pw.FlexColumnWidth(1),
                1: const pw.FlexColumnWidth(2),
                2: const pw.FlexColumnWidth(2),
              },
              children: [
                // Header row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                  children: [
                    _pdfCell('S.No', isHeader: true),
                    _pdfCell('BRANCH CODE', isHeader: true),
                    _pdfCell('AMOUNT', isHeader: true, alignRight: true),
                  ],
                ),
                // Data rows
                ..._reportData.map((row) => pw.TableRow(
                  children: [
                    _pdfCell('${row['sNo']}'),
                    _pdfCell(row['bankCode']),
                    _pdfCell(
                      row['amount'] > 0 
                          ? NumberFormat('#,##,###').format(row['amount'])
                          : '-',
                      alignRight: true,
                    ),
                  ],
                )),
                // Total row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _pdfCell(''),
                    _pdfCell('SUB DIV: TOTAL', isHeader: true),
                    _pdfCell(
                      NumberFormat('#,##,###').format(_totalAmount),
                      isHeader: true,
                      alignRight: true,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'CP102_${_selectedSubdivision}_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  pw.Widget _pdfCell(String text, {bool isHeader = false, bool alignRight = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      alignment: alignRight ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  String _getPeriodString() {
    switch (_selectedPeriod) {
      case ReportPeriod.monthly:
        return DateFormat('MMMM yyyy').format(_selectedDate);
      case ReportPeriod.yearly:
        return 'Year ${_selectedDate.year}';
      case ReportPeriod.dateRange:
        return '${DateFormat('dd/MM/yyyy').format(_startDate)} to ${DateFormat('dd/MM/yyyy').format(_endDate)}';
      case ReportPeriod.specificDate:
        return DateFormat('dd/MM/yyyy').format(_selectedDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('CP-102 Report'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        actions: [
          if (_reportData.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: _exportToPdf,
              tooltip: 'Export to PDF',
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Filters Section
            _buildFiltersSection(),
            
            // Report Content
            Expanded(
              child: _isLoadingReport
                  ? const Center(child: CircularProgressIndicator())
                  : _reportData.isEmpty
                      ? _buildEmptyState()
                      : _buildReportTable(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFiltersSection() {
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Subdivision Dropdown
          _isLoadingSubdivisions
              ? const Center(child: CircularProgressIndicator())
              : DropdownButtonFormField<String>(
                  value: _selectedSubdivision,
                  decoration: InputDecoration(
                    labelText: 'Sub Division',
                    prefixIcon: const Icon(Icons.location_city, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: _subdivisions.map((sub) => DropdownMenuItem(
                    value: sub,
                    child: Text(sub),
                  )).toList(),
                  onChanged: (val) => setState(() => _selectedSubdivision = val),
                ),
          const SizedBox(height: 12),
          
          // Period Selection
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _periodChip('Monthly', ReportPeriod.monthly),
              _periodChip('Yearly', ReportPeriod.yearly),
              _periodChip('Date Range', ReportPeriod.dateRange),
              _periodChip('Specific Date', ReportPeriod.specificDate),
            ],
          ),
          const SizedBox(height: 12),
          
          // Date Selection based on period
          _buildDateSelector(),
          
          const SizedBox(height: 12),
          
          // Generate Button
          ElevatedButton.icon(
            onPressed: _isLoadingReport ? null : _generateReport,
            icon: const Icon(Icons.analytics),
            label: const Text('Generate Report'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _periodChip(String label, ReportPeriod period) {
    final isSelected = _selectedPeriod == period;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 12)),
      selected: isSelected,
      selectedColor: AppTheme.primaryColor.withOpacity(0.2),
      onSelected: (selected) {
        if (selected) {
          setState(() => _selectedPeriod = period);
        }
      },
    );
  }

  Widget _buildDateSelector() {
    switch (_selectedPeriod) {
      case ReportPeriod.monthly:
        return Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (date != null) {
                    setState(() => _selectedDate = date);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Select Month',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    suffixIcon: const Icon(Icons.calendar_today, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  child: Text(DateFormat('MMMM yyyy').format(_selectedDate)),
                ),
              ),
            ),
          ],
        );
        
      case ReportPeriod.yearly:
        return Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () async {
                  final year = await showDialog<int>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Select Year'),
                      content: SizedBox(
                        width: 300,
                        height: 300,
                        child: YearPicker(
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                          selectedDate: _selectedDate,
                          onChanged: (date) {
                            Navigator.pop(context, date.year);
                          },
                        ),
                      ),
                    ),
                  );
                  if (year != null) {
                    setState(() => _selectedDate = DateTime(year));
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Select Year',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    suffixIcon: const Icon(Icons.calendar_today, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  child: Text('${_selectedDate.year}'),
                ),
              ),
            ),
          ],
        );
        
      case ReportPeriod.dateRange:
        return Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _startDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (date != null) {
                    setState(() => _startDate = date);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'From Date',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    suffixIcon: const Icon(Icons.calendar_today, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  child: Text(DateFormat('dd/MM/yyyy').format(_startDate)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _endDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (date != null) {
                    setState(() => _endDate = date);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'To Date',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    suffixIcon: const Icon(Icons.calendar_today, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  child: Text(DateFormat('dd/MM/yyyy').format(_endDate)),
                ),
              ),
            ),
          ],
        );
        
      case ReportPeriod.specificDate:
        return Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (date != null) {
                    setState(() => _selectedDate = date);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Select Date',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    suffixIcon: const Icon(Icons.calendar_today, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  child: Text(DateFormat('dd/MM/yyyy').format(_selectedDate)),
                ),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.assessment_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            'No report generated yet',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Select a subdivision and period, then click Generate Report',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[400],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildReportTable() {
    return Container(
      margin: const EdgeInsets.all(16),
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
          // Report Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Column(
              children: [
                Text(
                  'SUB DIVISION: $_selectedSubdivision',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _getPeriodString(),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          
          // Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey[200],
            ),
            child: const Row(
              children: [
                SizedBox(width: 50, child: Text('S.No', style: TextStyle(fontWeight: FontWeight.bold))),
                Expanded(child: Text('BRANCH CODE', style: TextStyle(fontWeight: FontWeight.bold))),
                SizedBox(width: 120, child: Text('AMOUNT', style: TextStyle(fontWeight: FontWeight.bold), textAlign: TextAlign.right)),
              ],
            ),
          ),
          
          // Table Body
          Expanded(
            child: ListView.builder(
              itemCount: _reportData.length,
              itemBuilder: (context, index) {
                final row = _reportData[index];
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Colors.grey[200]!),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(width: 50, child: Text('${row['sNo']}')),
                      Expanded(child: Text(row['bankCode'], style: const TextStyle(fontWeight: FontWeight.w500))),
                      SizedBox(
                        width: 120,
                        child: Text(
                          row['amount'] > 0 
                              ? NumberFormat('#,##,###').format(row['amount'])
                              : '-',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: row['amount'] > 0 ? AppTheme.successColor : Colors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          
          // Total Row
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 50),
                const Expanded(
                  child: Text(
                    'SUB DIV: TOTAL',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: Text(
                    NumberFormat('#,##,###').format(_totalAmount),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
