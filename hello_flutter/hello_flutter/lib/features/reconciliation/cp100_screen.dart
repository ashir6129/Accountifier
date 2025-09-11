import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:hello_flutter/config.dart';

import '../../widgets/dynamic_table.dart';
import '../../widgets/bank_info_widget.dart';

class CP100Screen extends StatefulWidget {
  const CP100Screen({super.key});

  @override
  State<CP100Screen> createState() => _CP100ScreenState();
}

class _CP100ScreenState extends State<CP100Screen> {
  String selectedBankCode = "";
  String selectedSubdivision = "";
  String selectedBankName = "";
  List<Map<String, dynamic>> cp100Rows = [];
  final String apiBaseUrl = "${Config.apiBaseUrl}/cp100";

  @override
  void initState() {
    super.initState();
    fetchCP100Rows();
  }

  /// 🔹 Fetch all rows from backend
  Future<void> fetchCP100Rows() async {
    try {
      final response = await http.get(Uri.parse(apiBaseUrl));
      if (response.statusCode == 200) {
        final List data = json.decode(response.body);
        setState(() {
          cp100Rows = data.map((e) => Map<String, dynamic>.from(e)).toList();
        });
      } else {
        debugPrint("❌ Failed to fetch CP100 rows: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("❌ Error fetching CP100 rows: $e");
    }
  }

  /// 🔹 Save rows to backend
  Future<void> saveCP100Rows(List<Map<String, dynamic>> rows) async {
    if (selectedBankCode.isEmpty ||
        selectedSubdivision.isEmpty ||
        selectedBankName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("⚠️ Please select Bank Info before saving rows")),
      );
      return;
    }

    try {
      final payload = {
        "bankCode": selectedBankCode,
        "subdivision": selectedSubdivision,
        "bankName": selectedBankName,
        "rows": rows,
      };

      final response = await http.post(
        Uri.parse(apiBaseUrl),
        headers: {"Content-Type": "application/json"},
        body: json.encode(payload),
      );

      if (response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("✅ Rows saved successfully")),
        );
        fetchCP100Rows();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("❌ Failed to save rows: ${response.body}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ Error saving rows: $e")),
      );
    }
  }

  /// 🔹 Delete one row
  Future<void> deleteRow(String id) async {
    try {
      final response = await http.delete(Uri.parse("$apiBaseUrl/$id"));
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("🗑️ Row deleted")),
        );
        fetchCP100Rows();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("❌ Delete failed: ${response.body}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ Delete error: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("CP100 Table")),
      body: Column(
        children: [
          /// 🔹 Bank info selection
          BankInfoWidget(
            onChanged: (bankCode, subdivision, bankName) {
              setState(() {
                selectedBankCode = bankCode;
                selectedSubdivision = subdivision;
                selectedBankName = bankName;
              });
            },
          ),
          const SizedBox(height: 10),

          /// 🔹 Table UI
          Expanded(
            child: DynamicTable(
              columns: const [
                ColumnConfig("Data No"),
                ColumnConfig("Data Date", type: ColumnType.date),
                ColumnConfig("Payment Date", type: ColumnType.date),
                ColumnConfig("Main Date", type: ColumnType.date),
                ColumnConfig("Scroll Count", type: ColumnType.number),
                ColumnConfig("Amount", type: ColumnType.number),
                ColumnConfig("Total Amount", type: ColumnType.total),
                ColumnConfig("Remarks"),
              ],
              requiredFields: ["Payment Date", "Main Date", "Amount"],
              initialRows: cp100Rows,
              onSave: saveCP100Rows, // ✅ save button triggers API
            ),
          ),
        ],
      ),
    );
  }
}
