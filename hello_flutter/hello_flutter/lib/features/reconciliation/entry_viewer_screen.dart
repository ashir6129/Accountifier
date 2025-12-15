import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme.dart';
import '../../services/cp99_service.dart';
import '../../services/cp100_service.dart';
import '../../services/remittance_service.dart';
import '../../services/bank_service.dart';

/// Entry type enum
enum EntryType { cp99, cp100, remittance }

/// Entry Viewer Screen
/// Allows viewing all entries with filtering by type, date, and bank
/// Includes PDF export functionality
class EntryViewerScreen extends StatefulWidget {
  const EntryViewerScreen({super.key});

  @override
  State<EntryViewerScreen> createState() => _EntryViewerScreenState();
}

class _EntryViewerScreenState extends State<EntryViewerScreen> {
  // Services
  final CP99Service _cp99Service = CP99Service();
  final CP100Service _cp100Service = CP100Service();
  final RemittanceService _remittanceService = RemittanceService();
  final BankService _bankService = BankService();

  // State
  EntryType _selectedType = EntryType.cp99;
  bool _filterByMonth = true; // true = month, false = day
  DateTime _selectedDate = DateTime.now();
  List<Bank> _banks = [];
  Bank? _selectedBank;
  bool _isLoadingBanks = true;
  bool _isLoadingEntries = false;
  
  // Entries
  List<dynamic> _entries = [];
  
  // Scroll controllers
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _headerScrollController = ScrollController();
  final ScrollController _bodyScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadBanks();
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
    _headerScrollController.dispose();
    _bodyScrollController.dispose();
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

  Future<void> _fetchEntries() async {
    if (_selectedBank == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a bank first')),
      );
      return;
    }

    setState(() => _isLoadingEntries = true);

    try {
      DateTime startDate, endDate;
      
      if (_filterByMonth) {
        // Filter by month
        startDate = DateTime(_selectedDate.year, _selectedDate.month, 1);
        endDate = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
      } else {
        // Filter by specific day
        startDate = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
        endDate = startDate;
      }

      List<dynamic> entries = [];
      
      switch (_selectedType) {
        case EntryType.cp99:
          entries = await _cp99Service.fetchAll(
            filter: CP99Filter(
              startDate: startDate,
              endDate: endDate,
              bankId: _selectedBank!.id,
            ),
          );
          break;
        case EntryType.cp100:
          entries = await _cp100Service.fetchAll(
            filter: CP100Filter(
              startDate: startDate,
              endDate: endDate,
              bankId: _selectedBank!.id,
            ),
          );
          break;
        case EntryType.remittance:
          entries = await _remittanceService.fetchAll(
            filter: RemittanceFilter(
              startDate: startDate,
              endDate: endDate,
              bankId: _selectedBank!.id,
            ),
          );
          break;
      }

      if (mounted) {
        setState(() {
          _entries = entries;
          _isLoadingEntries = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingEntries = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error fetching entries: $e')),
        );
      }
    }
  }

  Future<void> _generatePdf() async {
    if (_entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No entries to export')),
      );
      return;
    }

    final pdf = pw.Document();
    final headers = _getTableHeaders(includeMetadata: false);
    final rows = _getTableRows(includeMetadata: false);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              _getTitle(),
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Bank: ${_selectedBank?.bankName ?? 'N/A'} (${_selectedBank?.bankCode ?? ''})',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.Text(
              'Period: ${_filterByMonth ? DateFormat('MMMM yyyy').format(_selectedDate) : DateFormat('dd MMM yyyy').format(_selectedDate)}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.Text(
              'Total Amount: ${NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2).format(_getTotalAmount())}',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
          ],
        ),
        build: (context) => [
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: rows,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
            cellStyle: const pw.TextStyle(fontSize: 7),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.grey300,
            ),
            cellHeight: 20,
            cellAlignments: {
              for (int i = 0; i < headers.length; i++) i: pw.Alignment.centerLeft,
            },
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: '${_getTitle()}_${DateFormat('yyyyMMdd').format(_selectedDate)}.pdf',
    );
  }

  /// Calculate total amount from all entries
  double _getTotalAmount() {
    double total = 0.0;
    for (var entry in _entries) {
      switch (_selectedType) {
        case EntryType.cp99:
          final e = entry as CP99Entry;
          total += e.amount;
          break;
        case EntryType.cp100:
          final e = entry as CP100Entry;
          total += e.amount;
          break;
        case EntryType.remittance:
          final e = entry as RemittanceEntry;
          total += e.amount;
          break;
      }
    }
    return total;
  }

  String _getTitle() {
    switch (_selectedType) {
      case EntryType.cp99:
        return 'CP-99 Entries';
      case EntryType.cp100:
        return 'CP-100 Entries';
      case EntryType.remittance:
        return 'Remittance Entries';
    }
  }

  List<String> _getTableHeaders({required bool includeMetadata}) {
    List<String> headers;
    
    switch (_selectedType) {
      case EntryType.cp99:
        headers = ['Data No', 'Data Date', 'Payment Date', 'Receiving Date', 'Scroll Count', 'Amount', 'Total', 'Remarks'];
        break;
      case EntryType.cp100:
        headers = ['Data No', 'Data Date', 'Payment Date', 'Main Date', 'Scroll Count', 'Amount', 'Total', 'Remarks'];
        break;
      case EntryType.remittance:
        headers = ['Data No', 'Remittance Date', 'Amount', 'Bank', 'Remarks'];
        break;
    }
    
    if (includeMetadata) {
      headers.addAll(['Entry By', 'Time']);
    }
    
    return headers;
  }

  List<List<String>> _getTableRows({required bool includeMetadata}) {
    final dateFormat = DateFormat('dd/MM/yy');
    final timeFormat = DateFormat('HH:mm');
    final currencyFormat = NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2);
    
    return _entries.map((entry) {
      List<String> row;
      
      switch (_selectedType) {
        case EntryType.cp99:
          final e = entry as CP99Entry;
          row = [
            e.dataNo,
            dateFormat.format(e.dataDate),
            dateFormat.format(e.paymentDate),
            e.receivingDate != null ? dateFormat.format(e.receivingDate!) : '',
            e.scrollCount.toString(),
            currencyFormat.format(e.amount),
            currencyFormat.format(e.totalAmount ?? e.amount),
            e.remarks ?? '',
          ];
          if (includeMetadata) {
            row.addAll([
              e.createdByName ?? 'Unknown',
              timeFormat.format(e.createdAt),
            ]);
          }
          break;
        case EntryType.cp100:
          final e = entry as CP100Entry;
          row = [
            e.dataNo,
            dateFormat.format(e.dataDate),
            dateFormat.format(e.paymentDate),
            e.receivingDate != null ? dateFormat.format(e.receivingDate!) : '',
            e.scrollCount.toString(),
            currencyFormat.format(e.amount),
            currencyFormat.format(e.totalAmount ?? e.amount),
            e.remarks ?? '',
          ];
          if (includeMetadata) {
            row.addAll([
              e.createdByName ?? 'Unknown',
              timeFormat.format(e.createdAt),
            ]);
          }
          break;
        case EntryType.remittance:
          final e = entry as RemittanceEntry;
          row = [
            e.dataNo ?? '',
            dateFormat.format(e.remittanceDate),
            currencyFormat.format(e.amount),
            e.bankName ?? '',
            e.remarks ?? '',
          ];
          if (includeMetadata) {
            row.addAll([
              e.createdByName ?? 'Unknown',
              timeFormat.format(e.createdAt),
            ]);
          }
          break;
      }
      
      return row;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('View Entries'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        actions: [
          if (_entries.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_rounded),
              onPressed: _generatePdf,
              tooltip: 'Download PDF',
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Filters Section
              _buildFiltersSection(isSmallScreen),
              
              // Results Section
              _buildResultsSection(isSmallScreen),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFiltersSection(bool isSmallScreen) {
    // For CP-99 and CP-100, force month-wise filter only
    final bool isMonthOnlyType = _selectedType == EntryType.cp99 || _selectedType == EntryType.cp100;
    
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Entry Type Selection
          Row(
            children: [
              Text(
                'Entry Type:',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: isSmallScreen ? 13 : 14,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SegmentedButton<EntryType>(
                  segments: const [
                    ButtonSegment(value: EntryType.cp99, label: Text('CP-99')),
                    ButtonSegment(value: EntryType.cp100, label: Text('CP-100')),
                    ButtonSegment(value: EntryType.remittance, label: Text('Remittance')),
                  ],
                  selected: {_selectedType},
                  onSelectionChanged: (selected) {
                    setState(() {
                      _selectedType = selected.first;
                      _entries = [];
                      // Force month filter for CP-99 and CP-100
                      if (selected.first == EntryType.cp99 || selected.first == EntryType.cp100) {
                        _filterByMonth = true;
                      }
                    });
                  },
                  style: ButtonStyle(
                    textStyle: WidgetStateProperty.all(
                      TextStyle(fontSize: isSmallScreen ? 11 : 13),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          // Date Filter - For CP-99/CP-100 only Month, for Remittance both Month and Day
          Row(
            children: [
              Text(
                isMonthOnlyType ? 'Select Month:' : 'Filter By:',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: isSmallScreen ? 13 : 14,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              // Only show Month/Day choice chips for Remittance
              if (!isMonthOnlyType) ...[
                ChoiceChip(
                  label: const Text('Month'),
                  selected: _filterByMonth,
                  onSelected: (selected) {
                    if (selected) setState(() => _filterByMonth = true);
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Day'),
                  selected: !_filterByMonth,
                  onSelected: (selected) {
                    if (selected) setState(() => _filterByMonth = false);
                  },
                ),
                const SizedBox(width: 16),
              ],
              // Date Picker
              Expanded(
                child: InkWell(
                  onTap: () async {
                    // For CP-99/CP-100 or when month filter is selected
                    if (isMonthOnlyType || _filterByMonth) {
                      // Month picker
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                        initialDatePickerMode: DatePickerMode.year,
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                      }
                    } else {
                      // Day picker
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                      }
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[400]!),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          (isMonthOnlyType || _filterByMonth)
                              ? DateFormat('MMMM yyyy').format(_selectedDate)
                              : DateFormat('dd MMM yyyy').format(_selectedDate),
                          style: TextStyle(fontSize: isSmallScreen ? 12 : 14),
                        ),
                        Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          // Bank Selection - Show only Bank Code in dropdown
          Row(
            children: [
              Expanded(
                child: _isLoadingBanks
                    ? const Center(child: CircularProgressIndicator())
                    : DropdownButtonFormField<Bank>(
                        value: _selectedBank,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Select Bank Code',
                          prefixIcon: const Icon(Icons.account_balance, size: 20),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: _banks.map((bank) => DropdownMenuItem(
                          value: bank,
                          child: Text(bank.bankCode, style: TextStyle(fontSize: isSmallScreen ? 12 : 14, fontWeight: FontWeight.w600)),
                        )).toList(),
                        onChanged: (bank) => setState(() => _selectedBank = bank),
                      ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _isLoadingEntries ? null : _fetchEntries,
                icon: _isLoadingEntries
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.search, size: 18),
                label: const Text('View'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                ),
              ),
            ],
          ),
          // Display bank details when a bank is selected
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
                      '${_selectedBank!.bankName} | ${_selectedBank!.subdivisionName ?? _selectedBank!.subdivisionCode}',
                      style: TextStyle(
                        fontSize: isSmallScreen ? 12 : 13,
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
      ),
    );
  }

  Widget _buildResultsSection(bool isSmallScreen) {
    if (_entries.isEmpty) {
      return Container(
        height: 200,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                'No entries to display',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select filters and tap "View" to see entries',
                style: TextStyle(fontSize: 13, color: Colors.grey[500]),
              ),
            ],
          ),
        ),
      );
    }

    final headers = _getTableHeaders(includeMetadata: true);
    final rows = _getTableRows(includeMetadata: true);

    // Calculate total width for horizontal scroll
    final double totalWidth = headers.asMap().entries.fold(0.0, (sum, entry) {
      final isMetadata = entry.key >= headers.length - 2;
      return sum + (isMetadata ? 100.0 : 110.0);
    }) + 16; // Add padding

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Summary bar with total amount
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: AppTheme.primaryColor.withOpacity(0.1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_entries.length} entries found',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _generatePdf,
                    icon: const Icon(Icons.download, size: 16),
                    label: const Text('Download PDF'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Total Amount on its own line to prevent overflow
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.successColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.successColor.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Text(
                      'Total Amount: ',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2).format(_getTotalAmount()),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: AppTheme.successColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        
        // Scrollable Table - Header and Body scroll together horizontally
        SizedBox(
          height: 400, // Fixed height for the table area
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            controller: _horizontalScrollController,
            child: SizedBox(
              width: totalWidth,
              child: Column(
                children: [
                  // Table Header (scrolls with body horizontally)
                  Container(
                    color: AppTheme.primaryColor.withOpacity(0.15),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    child: Row(
                      children: headers.asMap().entries.map((entry) {
                        final isMetadata = entry.key >= headers.length - 2;
                        return Container(
                          width: isMetadata ? 100 : 110,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            entry.value,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: isMetadata ? AppTheme.infoColor : AppTheme.textPrimary,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  
                  // Table Body (scrolls vertically within the horizontal scroll)
                  Expanded(
                    child: ListView.builder(
                      controller: _verticalScrollController,
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        return Container(
                          decoration: BoxDecoration(
                            color: index % 2 == 0 ? Colors.white : Colors.grey[50],
                            border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                          child: Row(
                            children: row.asMap().entries.map((entry) {
                              final isMetadata = entry.key >= row.length - 2;
                              return Container(
                                width: isMetadata ? 100 : 110,
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  entry.value,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isMetadata ? AppTheme.textSecondary : AppTheme.textPrimary,
                                    fontStyle: isMetadata ? FontStyle.italic : FontStyle.normal,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                          ),
                        );
                      },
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
}
