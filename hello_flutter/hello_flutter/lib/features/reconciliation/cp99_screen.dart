import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:hello_flutter/config.dart';

import '../../widgets/dynamic_table.dart';
import '../../widgets/bank_info_widget.dart';

class CP99Screen extends StatefulWidget {
  const CP99Screen({super.key});

  @override
  State<CP99Screen> createState() => _CP99ScreenState();
}

class _CP99ScreenState extends State<CP99Screen> {
  String selectedBankCode = "";
  String selectedSubdivision = "";
  String selectedBankName = "";
  List<Map<String, dynamic>> cp99Rows = [];
  final String apiBaseUrl = "${Config.apiBaseUrl}/cp99";

  @override
  void initState() {
    super.initState();
    fetchCP99Rows();
  }

  Future<void> fetchCP99Rows() async {
    try {
      final response = await http.get(Uri.parse(apiBaseUrl));
      if (response.statusCode == 200) {
        final List data = json.decode(response.body);
        setState(() {
          cp99Rows = data.map((e) => Map<String, dynamic>.from(e)).toList();
        });
      } else {
        debugPrint("Failed to fetch CP99 rows: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Error fetching CP99 rows: $e");
    }
  }

  Future<void> saveCP99Rows(List<Map<String, dynamic>> rows) async {
    if (selectedBankCode.isEmpty ||
        selectedSubdivision.isEmpty ||
        selectedBankName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Please select Bank Info before saving rows")),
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

      debugPrint("Save response code: ${response.statusCode}");
      debugPrint("Save response body: ${response.body}");

      if (response.statusCode >= 200 && response.statusCode < 300) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Rows saved successfully")),
        );
        fetchCP99Rows();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to save rows: ${response.body}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error saving rows: $e")),
      );
    }
  }

  Future<void> deleteRow(String dataNo) async {
    try {
      final response = await http.delete(Uri.parse("$apiBaseUrl/$dataNo"));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Row deleted")),
        );
        fetchCP99Rows();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Delete failed: ${response.body}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Delete error: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("CP99 Table")),
      body: Column(
        children: [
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
          Expanded(
            child: DynamicTable(
              columns: const [
                ColumnConfig("Data No"),
                ColumnConfig("Data Date", type: ColumnType.date),
                ColumnConfig("Payment Date", type: ColumnType.date),
                ColumnConfig("Receiving", type: ColumnType.date),
                ColumnConfig("Scroll Count", type: ColumnType.number),
                ColumnConfig("Amount", type: ColumnType.number),
                ColumnConfig("Total Amount", type: ColumnType.total),
                ColumnConfig("Remarks"),
              ],
              requiredFields: ["Payment Date", "Receiving", "Amount"],
              initialRows: cp99Rows,
              onSave: saveCP99Rows,
            ),
          ),
        ],
      ),
    );
  }
}
