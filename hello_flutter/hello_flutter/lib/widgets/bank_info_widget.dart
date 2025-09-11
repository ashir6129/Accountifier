import 'package:flutter/material.dart';

class BankInfoWidget extends StatefulWidget {
  final Function(String bankCode, String subdivision, String bankName)
      onChanged;

  const BankInfoWidget({super.key, required this.onChanged});

  @override
  State<BankInfoWidget> createState() => _BankInfoWidgetState();
}

class _BankInfoWidgetState extends State<BankInfoWidget> {
  String? selectedBankCode;
  String? selectedSubdivision;
  String? selectedBankName;

  final TextEditingController bankCodeController = TextEditingController();
  final TextEditingController bankNameController = TextEditingController();
  final TextEditingController subdivisionController = TextEditingController();

  final Map<String, Map<String, String>> bankData = {
    "01953": {"name": "ABL Online", "subdivision": "26911"},
    "01983": {"name": "ABL Online New", "subdivision": "26911"},
    "02101": {"name": "HBL Bank Eidgah", "subdivision": "26911"},
    "02176": {"name": "HBL Bank Ashiana", "subdivision": "26911"},
    "02983": {"name": "HBL Online", "subdivision": "26911"},
    "03131": {"name": "MCB Bank Tank Adda", "subdivision": "26911"},
    "04105": {"name": "NBP Tijarat Ganj", "subdivision": "26911"},
    "05983": {"name": "OMNI/UBL Online", "subdivision": "26911"},
    "11001": {"name": "Allfalah Circular Road", "subdivision": "26911"},
    "20301": {"name": "PO DIKhan City", "subdivision": "26911"},
    "20307": {"name": "GPO DIKhan", "subdivision": "26911"},
    "20342": {"name": "NPO GPO DIKhan", "subdivision": "26911"},
    "20343": {"name": "NPO City Dikhan", "subdivision": "26911"},
    "20355": {"name": "PO Fort Iqbal DIkhan", "subdivision": "26911"},
    "39301": {"name": "Dubai Bank", "subdivision": "26911"},
    "45178": {"name": "Tameer Micro Finance", "subdivision": "26911"},
    "50302": {"name": "Sindh Circular Road", "subdivision": "26911"},
    "03134": {"name": "MCB Bank", "subdivision": "26912"},
    "04106": {"name": "NBP Circular Road", "subdivision": "26912"},
    "04107": {"name": "NBP Parova Road", "subdivision": "26912"},
    "05102": {"name": "UBL Bank Super Market", "subdivision": "26912"},
    "11300": {"name": "Alfalah Tank Adda", "subdivision": "26912"},
    "14301": {"name": "Al Habib Tank Adda", "subdivision": "26912"},
    "17301": {"name": "BOK Tank Adda", "subdivision": "26912"},
    "20351": {"name": "PO Small State Tank Adda", "subdivision": "26912"},
    "02102": {"name": "HBL Bank Parowa", "subdivision": "26913"},
    "02120": {"name": "", "subdivision": "26913"},
    "04104": {"name": "", "subdivision": "26913"},
    "04110": {"name": "NBP Gomal University", "subdivision": "26913"},
    "04114": {"name": "NBP Parowa", "subdivision": "26913"},
    "04115": {"name": "NBP Muryali", "subdivision": "26913"},
    "05131": {"name": "Fateh Mor", "subdivision": "26913"},
    "08131": {"name": "BOP Ramak", "subdivision": "26913"},
    "08132": {"name": "BOP Naivela", "subdivision": "26913"},
    "14913": {"name": "Al-Habib F/M", "subdivision": "26913"},
    "17302": {"name": "BOK Gomal Uni", "subdivision": "26913"},
    "20318": {"name": "PO Parova", "subdivision": "26913"},
    "20319": {"name": "PO Ramak", "subdivision": "26913"},
    "20321": {"name": "PO Gomal University", "subdivision": "26913"},
    "20323": {"name": "PO Muryali", "subdivision": "26913"},
    "20325": {"name": "PO Zaffarabad Colony", "subdivision": "26913"},
    "20347": {"name": "PO Nai Wella DIKhan", "subdivision": "26913"},
    "20358": {"name": "PO Jhok Qureshi", "subdivision": "26913"},
    "44613": {"name": "Habib Metropolitan Bank", "subdivision": "26913"},
    "46300": {"name": "Bank Islami", "subdivision": "26913"},
    "50301": {"name": "Sindh Summit Bank", "subdivision": "26913"},
    "05104": {"name": "UBL Draban", "subdivision": "26914"},
    "20322": {"name": "PO Dera Township", "subdivision": "26914"},
    "20336": {"name": "PO Draban", "subdivision": "26914"},
    "20338": {"name": "PO Chowdwan", "subdivision": "269144"},
  };

  @override
  void dispose() {
    bankCodeController.dispose();
    bankNameController.dispose();
    subdivisionController.dispose();
    super.dispose();
  }

  void _showBankCodeDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          child: Container(
            padding: const EdgeInsets.all(10),
            child: ListView(
              shrinkWrap: true,
              children: bankData.keys.map((code) {
                return ListTile(
                  title: Text(code),
                  onTap: () {
                    setState(() {
                      selectedBankCode = code;
                      selectedBankName = bankData[code]!['name'];
                      selectedSubdivision = bankData[code]!['subdivision'];
                      bankCodeController.text = selectedBankCode!;
                      bankNameController.text = selectedBankName!;
                      subdivisionController.text = selectedSubdivision!;
                    });
                    widget.onChanged(
                      selectedBankCode!,
                      selectedSubdivision!,
                      selectedBankName!,
                    );
                    Navigator.pop(context);
                  },
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Bank Code
            TextFormField(
              controller: bankCodeController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: "Bank Code",
                border: OutlineInputBorder(),
              ),
              onTap: _showBankCodeDialog,
            ),
            const SizedBox(height: 12),

            // Bank Name
            TextFormField(
              controller: bankNameController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: "Bank Name",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            // Subdivision
            TextFormField(
              controller: subdivisionController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: "Subdivision Code",
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
