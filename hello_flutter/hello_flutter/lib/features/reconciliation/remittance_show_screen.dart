import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../widgets/bank_info_widget.dart';
import '../../widgets/print_button_widget.dart';

class RemittanceShowScreen extends StatefulWidget {
  const RemittanceShowScreen({super.key});

  @override
  State<RemittanceShowScreen> createState() => _RemittanceShowScreenState();
}

class _RemittanceShowScreenState extends State<RemittanceShowScreen> {
  // Bank Info
  String? selectedBankCode;
  String? selectedBankName;
  String? selectedSubdivision;

  // Dummy remittance data
  final List<Map<String, dynamic>> allRemittances = [
    {"date": DateTime(2025, 8, 1), "amount": 5000.0},
    {"date": DateTime(2025, 8, 5), "amount": 3000.0},
    {"date": DateTime(2025, 8, 10), "amount": 4500.0},
    {"date": DateTime(2025, 7, 20), "amount": 2000.0},
    {"date": DateTime(2025, 6, 15), "amount": 3500.0},
  ];

  late List<Map<String, dynamic>> filteredRemittances;

  DateTime? singleDate;
  DateTime? fromDate;
  DateTime? toDate;

  double totalAmount = 0;

  @override
  void initState() {
    super.initState();
    filteredRemittances = List.from(allRemittances);
    _recalculateTotal();
  }

  void _recalculateTotal() {
    totalAmount = filteredRemittances.fold(
        0.0, (sum, item) => sum + (item["amount"] as double));
  }

  void _applySingleDateFilter() {
    if (singleDate == null) return;
    filteredRemittances = allRemittances.where((remit) {
      final date = remit["date"] as DateTime;
      return date.year == singleDate!.year &&
          date.month == singleDate!.month &&
          date.day == singleDate!.day;
    }).toList();
    _recalculateTotal();
  }

  void _applyDateRangeFilter() {
    if (fromDate == null || toDate == null) return;
    filteredRemittances = allRemittances.where((remit) {
      final date = remit["date"] as DateTime;
      return date.isAfter(fromDate!.subtract(const Duration(days: 1))) &&
          date.isBefore(toDate!.add(const Duration(days: 1)));
    }).toList();
    _recalculateTotal();
  }

  void _clearFilters() {
    setState(() {
      singleDate = null;
      fromDate = null;
      toDate = null;
      filteredRemittances = List.from(allRemittances);
      _recalculateTotal();
    });
  }

  Future<void> _pickSingleDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: singleDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: "Select a Date",
    );
    if (picked != null) {
      setState(() {
        singleDate = picked;
        fromDate = null;
        toDate = null;
        _applySingleDateFilter();
      });
    }
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final pickedFrom = await showDatePicker(
      context: context,
      initialDate: fromDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: "Select FROM date",
    );
    if (pickedFrom != null) {
      final pickedTo = await showDatePicker(
        context: context,
        initialDate: toDate ?? pickedFrom,
        firstDate: pickedFrom,
        lastDate: DateTime(2100),
        helpText: "Select TO date",
      );
      if (pickedTo != null) {
        setState(() {
          fromDate = pickedFrom;
          toDate = pickedTo;
          singleDate = null;
          _applyDateRangeFilter();
        });
      }
    }
  }

  void _onPrintPressed() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Print button clicked → Will generate PDF")),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat("yyyy-MM-dd");

    return Scaffold(
      appBar: AppBar(title: const Text("Remittance Entries")),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Bank Info
                  BankInfoWidget(
                    onChanged: (bankCode, subdivision, bankName) {
                      setState(() {
                        selectedBankCode = bankCode;
                        selectedSubdivision = subdivision;
                        selectedBankName = bankName;
                        filteredRemittances = List.from(allRemittances);
                        _recalculateTotal();
                        singleDate = null;
                        fromDate = null;
                        toDate = null;
                      });
                    },
                  ),
                  const SizedBox(height: 12),

                  if (selectedBankCode != null && selectedBankCode!.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Filter Buttons
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _pickDateRange(context),
                                child: Text(fromDate != null && toDate != null
                                    ? "Filter: ${dateFormat.format(fromDate!)} → ${dateFormat.format(toDate!)}"
                                    : "Filter by Date"),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _pickSingleDate(context),
                                child: Text(singleDate != null
                                    ? "Date: ${dateFormat.format(singleDate!)}"
                                    : "Pick a Date"),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _clearFilters,
                                child: const Text("Clear Form"),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Print Button
                        PrintButtonWidget(onPressed: _onPrintPressed),

                        const SizedBox(height: 12),

                        // Remittance List
                        Container(
                          constraints: BoxConstraints(
                              maxHeight:
                                  MediaQuery.of(context).size.height * 0.6),
                          child: filteredRemittances.isEmpty
                              ? const Center(
                                  child: Text("No remittances found"))
                              : ListView.separated(
                                  itemCount: filteredRemittances.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 6),
                                  itemBuilder: (context, index) {
                                    final remit = filteredRemittances[index];
                                    return Card(
                                      margin: EdgeInsets.zero,
                                      child: ListTile(
                                        leading: const Icon(Icons.payment),
                                        title:
                                            Text("Amount: ${remit["amount"]}"),
                                        subtitle: Text(
                                            "Date: ${dateFormat.format(remit["date"])}"),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),

          // 👇 Footer Section showing total
          Container(
            width: double.infinity,
            color: const Color.fromARGB(255, 244, 245, 245),
            padding: const EdgeInsets.all(12),
            child: Text(
              "Total Amount: $totalAmount",
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
