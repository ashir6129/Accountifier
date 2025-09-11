import 'package:flutter/material.dart';

class BankInfoWidget extends StatefulWidget {
  final Function(String bankCode, String subdivision, String bankName)
      onChanged;

  const BankInfoWidget({super.key, required this.onChanged});

  @override
  State<BankInfoWidget> createState() => _BankInfoWidgetState();
}

class _BankInfoWidgetState extends State<BankInfoWidget> {
  final Map<String, Map<String, String>> bankData = {
    "BK001": {"subdivision": "SUB001", "bankName": "Bank A"},
    "BK002": {"subdivision": "SUB002", "bankName": "Bank B"},
    "BK003": {"subdivision": "SUB003", "bankName": "Bank C"},
  };

  String? selectedBankCode;
  String subdivisionCode = "";
  String bankName = "";

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(12),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            // Bank Code Dropdown
            SizedBox(
              width: 150,
              child: DropdownButtonFormField<String>(
                value: selectedBankCode,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: "Bank Code",
                ),
                items: bankData.keys
                    .map((code) => DropdownMenuItem(
                          value: code,
                          child: Text(code),
                        ))
                    .toList(),
                onChanged: (val) {
                  setState(() {
                    selectedBankCode = val!;
                    subdivisionCode = bankData[val]!["subdivision"]!;
                    bankName = bankData[val]!["bankName"]!;
                  });
                  widget.onChanged(
                      selectedBankCode!, subdivisionCode, bankName);
                },
              ),
            ),
            const SizedBox(width: 12),

            // Subdivision Code (read-only)
            SizedBox(
              width: 180,
              child: TextFormField(
                readOnly: true,
                decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    labelText: "Subdivision Code"),
                controller: TextEditingController(text: subdivisionCode),
              ),
            ),
            const SizedBox(width: 12),

            // Bank Name (read-only)
            SizedBox(
              width: 200,
              child: TextFormField(
                readOnly: true,
                decoration: InputDecoration(
                    border: const OutlineInputBorder(), labelText: "Bank Name"),
                controller: TextEditingController(text: bankName),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
