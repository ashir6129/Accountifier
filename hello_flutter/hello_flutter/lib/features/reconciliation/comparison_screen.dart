import 'package:flutter/material.dart';

class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({Key? key}) : super(key: key);

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  // Mock data (replace with DB later)
  final List<Map<String, dynamic>> cp99Data = [
    {"date": "2025-08-01", "bank": "HBL", "amount": 1000},
    {"date": "2025-08-02", "bank": "UBL", "amount": 1500},
    {"date": "2025-08-02", "bank": "HBL", "amount": 2000},
  ];

  final List<Map<String, dynamic>> cp100Data = [
    {"date": "2025-08-01", "bank": "HBL", "amount": 700},
    {"date": "2025-08-02", "bank": "UBL", "amount": 1700},
    {"date": "2025-08-02", "bank": "HBL", "amount": 2500},
  ];

  final List<Map<String, dynamic>> remittanceData = [
    {"date": "2025-08-01", "bank": "HBL", "amount": 500},
    {"date": "2025-08-02", "bank": "UBL", "amount": 1200},
    {"date": "2025-08-02", "bank": "HBL", "amount": 1800},
  ];

  // User selections
  String? selectedComparison; // "CP100" or "Remittance"
  String? selectedMode; // "Date-wise" or "Bank-wise"
  String? selectedBank;
  DateTime? selectedDate;

  // Helper to get comparison dataset
  List<Map<String, dynamic>> getOtherData() {
    return selectedComparison == "CP100" ? cp100Data : remittanceData;
  }

  // Comparison logic
  List<Map<String, dynamic>> compareData(
    List<Map<String, dynamic>> cp99,
    List<Map<String, dynamic>> other,
  ) {
    Map<String, Map<String, dynamic>> grouped = {};

    for (var entry in cp99) {
      String key = "${entry['date']}_${entry['bank']}";
      grouped[key] = {
        "date": entry['date'],
        "bank": entry['bank'],
        "cp99": entry['amount'],
        "other": 0,
      };
    }

    for (var entry in other) {
      String key = "${entry['date']}_${entry['bank']}";
      if (grouped.containsKey(key)) {
        grouped[key]!["other"] = entry['amount'];
      } else {
        grouped[key] = {
          "date": entry['date'],
          "bank": entry['bank'],
          "cp99": 0,
          "other": entry['amount'],
        };
      }
    }

    // Apply user choice filter
    return grouped.values.where((row) {
      if (selectedMode == "Date-wise" && selectedDate != null) {
        return row["date"] == _formatDate(selectedDate!);
      }
      if (selectedMode == "Bank-wise" && selectedBank != null) {
        return row["bank"] == selectedBank;
      }
      return true;
    }).map((row) {
      int diff = (row["cp99"] as int) - (row["other"] as int);
      return {
        "date": row["date"],
        "bank": row["bank"],
        "cp99": row["cp99"],
        "other": row["other"],
        "diff": diff,
      };
    }).toList();
  }

  String _formatDate(DateTime date) {
    return "${date.year.toString().padLeft(4, '0')}-"
        "${date.month.toString().padLeft(2, '0')}-"
        "${date.day.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> results = [];

    if (selectedComparison != null &&
        selectedMode != null &&
        ((selectedMode == "Date-wise" && selectedDate != null) ||
            (selectedMode == "Bank-wise" && selectedBank != null))) {
      results = compareData(cp99Data, getOtherData());
    }

    int totalCp99 = results.fold(0, (sum, row) => sum + (row["cp99"] as int));
    int totalOther = results.fold(0, (sum, row) => sum + (row["other"] as int));
    int totalDiff = results.fold(0, (sum, row) => sum + (row["diff"] as int));

    return Scaffold(
      appBar: AppBar(title: const Text("Comparison Statement")),
      body: Column(
        children: [
          // Step 1: Pick Comparison
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: DropdownButtonFormField<String>(
              decoration: const InputDecoration(labelText: "Select Comparison"),
              value: selectedComparison,
              items: const [
                DropdownMenuItem(
                    value: "CP100", child: Text("CP-99 vs CP-100")),
                DropdownMenuItem(
                    value: "Remittance", child: Text("CP-99 vs Remittance")),
              ],
              onChanged: (value) {
                setState(() {
                  selectedComparison = value;
                  selectedMode = null;
                  selectedBank = null;
                  selectedDate = null;
                });
              },
            ),
          ),

          // Step 2: Pick Mode
          if (selectedComparison != null)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: "Select Mode"),
                value: selectedMode,
                items: const [
                  DropdownMenuItem(
                      value: "Date-wise", child: Text("Date-wise")),
                  DropdownMenuItem(
                      value: "Bank-wise", child: Text("Bank-wise")),
                ],
                onChanged: (value) {
                  setState(() {
                    selectedMode = value;
                    selectedBank = null;
                    selectedDate = null;
                  });
                },
              ),
            ),

          // Step 3: Pick Date or Bank depending on mode
          if (selectedMode == "Date-wise")
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: ElevatedButton(
                onPressed: () async {
                  DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime(2025, 8, 1),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() {
                      selectedDate = picked;
                    });
                  }
                },
                child: Text(selectedDate == null
                    ? "Pick a Date"
                    : "Selected: ${_formatDate(selectedDate!)}"),
              ),
            ),

          if (selectedMode == "Bank-wise")
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: "Select Bank"),
                value: selectedBank,
                items: const [
                  DropdownMenuItem(value: "HBL", child: Text("HBL")),
                  DropdownMenuItem(value: "UBL", child: Text("UBL")),
                  DropdownMenuItem(value: "MCB", child: Text("MCB")),
                ],
                onChanged: (value) {
                  setState(() {
                    selectedBank = value;
                  });
                },
              ),
            ),

          const Divider(),

          // Step 4: Show Results
          if (results.isNotEmpty)
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: DataTable(
                        border: TableBorder.all(),
                        columns: [
                          const DataColumn(label: Text("Date")),
                          const DataColumn(label: Text("Bank")),
                          const DataColumn(label: Text("CP-99")),
                          DataColumn(label: Text(selectedComparison!)),
                          const DataColumn(label: Text("Difference")),
                        ],
                        rows: results
                            .map(
                              (row) => DataRow(cells: [
                                DataCell(Text(row["date"].toString())),
                                DataCell(Text(row["bank"].toString())),
                                DataCell(Text(row["cp99"].toString())),
                                DataCell(Text(row["other"].toString())),
                                DataCell(Text(row["diff"].toString())),
                              ]),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    color: Colors.grey.shade200,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Text("Total CP-99: $totalCp99"),
                        Text("Total ${selectedComparison!}: $totalOther"),
                        Text("Total Diff: $totalDiff"),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () {
                      // Hook print function here
                    },
                    child: const Text("Print"),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
