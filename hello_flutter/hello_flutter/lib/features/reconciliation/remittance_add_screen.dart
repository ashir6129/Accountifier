import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:hello_flutter/config.dart';

import '../../widgets/dynamic_table.dart';
import '../../widgets/bank_info_widget.dart';

class RemittanceAddScreen extends StatefulWidget {
  const RemittanceAddScreen({super.key});

  @override
  State<RemittanceAddScreen> createState() => _RemittanceAddScreenState();
}

class _RemittanceAddScreenState extends State<RemittanceAddScreen> {
  String selectedBankCode = "";
  String selectedSubdivision = "";
  String selectedBankName = "";
  List<Map<String, dynamic>> remittanceRows = [];
  final String apiBaseUrl = "${Config.apiBaseUrl}/remittance";

  @override
  void initState() {
    super.initState();
    fetchRemittanceRows();
  }

  /// 🔹 Fetch all rows
  Future<void> fetchRemittanceRows() async {
    try {
      final response = await http.get(Uri.parse(apiBaseUrl));
      if (response.statusCode == 200) {
        final List data = json.decode(response.body);
        setState(() {
          remittanceRows =
              data.map((e) => Map<String, dynamic>.from(e)).toList();
        });
      } else {
        debugPrint("❌ Failed to fetch Remittance rows: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("❌ Error fetching Remittance rows: $e");
    }
  }

  /// 🔹 Save rows (filter out "Amount")
  Future<void> saveRemittanceRows(List<Map<String, dynamic>> rows) async {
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
      // ✅ Only keep Date, Total Amount, Remarks
      final filteredRows = rows.map((row) {
        return {
          "Date": row["Date"],
          "Total Amount": row["Total Amount"],
          "Remarks": row["Remarks"],
        };
      }).toList();

      final payload = {
        "bankCode": selectedBankCode,
        "subdivision": selectedSubdivision,
        "bankName": selectedBankName,
        "rows": filteredRows,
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
        fetchRemittanceRows();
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

  /// 🔹 Delete row
  Future<void> deleteRow(String id) async {
    try {
      final response = await http.delete(Uri.parse("$apiBaseUrl/$id"));
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("🗑️ Row deleted")),
        );
        fetchRemittanceRows();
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
      appBar: AppBar(title: const Text("Remittance Add Screen")),
      body: Column(
        children: [
          /// 🔹 Bank info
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

          /// 🔹 Table
          Expanded(
            child: DynamicTable(
              columns: const [
                ColumnConfig("Date", type: ColumnType.date),
                ColumnConfig("Amount", type: ColumnType.number), // only UI
                ColumnConfig("Total Amount", type: ColumnType.total),
              ],
              requiredFields: ["Date", "Amount"],
              initialRows: remittanceRows,
              onSave: saveRemittanceRows,
            ),
          ),
        ],
      ),
    );
  }
}
