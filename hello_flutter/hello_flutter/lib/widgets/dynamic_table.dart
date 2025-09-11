import 'package:flutter/material.dart';

enum ColumnType { text, number, date, total }

class ColumnConfig {
  final String name;
  final ColumnType type;
  const ColumnConfig(this.name, {this.type = ColumnType.text});
}

class DynamicTable extends StatefulWidget {
  final List<ColumnConfig> columns;
  final List<String> requiredFields;
  final Function(List<Map<String, dynamic>>) onSave;
  final List<Map<String, dynamic>>? initialRows;

  const DynamicTable({
    super.key,
    required this.columns,
    required this.requiredFields,
    required this.onSave,
    this.initialRows,
  });

  @override
  State<DynamicTable> createState() => _DynamicTableState();
}

class _DynamicTableState extends State<DynamicTable> {
  final List<Map<String, dynamic>> rows = [];
  final Map<String, TextEditingController> controllers = {};

  @override
  void initState() {
    super.initState();
    if (widget.initialRows != null) {
      for (var row in widget.initialRows!) {
        rows.add(Map<String, dynamic>.from(row));
      }
      for (int i = 0; i < rows.length; i++) {
        for (var col in widget.columns) {
          final key = "${i}_${col.name}";
          controllers[key] =
              TextEditingController(text: rows[i][col.name]?.toString() ?? "");
        }
      }
    }
  }

  void addRow() {
    setState(() {
      final newRow = {for (var col in widget.columns) col.name: ""};
      rows.add(newRow);
      for (var col in widget.columns) {
        final key = "${rows.length - 1}_${col.name}";
        controllers[key] = TextEditingController(text: "");
      }
    });
  }

  void deleteRow(int index) {
    setState(() {
      rows.removeAt(index);
      controllers.clear();
      for (int i = 0; i < rows.length; i++) {
        for (var col in widget.columns) {
          final key = "${i}_${col.name}";
          controllers[key] ??=
              TextEditingController(text: rows[i][col.name]?.toString() ?? "");
        }
      }
    });
  }

  void saveRows() {
    final validRows = <Map<String, dynamic>>[];
    final invalidRows = <String>[];

    for (var row in rows) {
      final missingCols = <String>[];
      for (var col in widget.requiredFields) {
        if ((row[col] ?? "").toString().trim().isEmpty) missingCols.add(col);
      }
      if (missingCols.isEmpty) {
        validRows.add(Map<String, dynamic>.from(row));
      } else {
        invalidRows.add(missingCols.join(", "));
      }
    }

    widget.onSave(validRows);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            "Saved ${validRows.length} rows. Skipped ${invalidRows.length} rows missing: ${invalidRows.join('; ')}"),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Widget _buildDateCell(int rowIndex, ColumnConfig col) {
    final key = "${rowIndex}_${col.name}";
    final controller = controllers[key]!;
    String textValue = controller.text;

    return SizedBox(
      width: 180,
      child: TextFormField(
        controller: controller,
        readOnly: true,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          labelText: col.name,
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        onTap: () async {
          DateTime initialDate = DateTime.now();
          if (textValue.isNotEmpty) {
            try {
              final parts = textValue.split("/");
              if (parts.length == 3) {
                int day = int.parse(parts[0]);
                int month = int.parse(parts[1]);
                int year = 2000 + int.parse(parts[2]);
                initialDate = DateTime(year, month, day);
              }
            } catch (_) {}
          }

          final picked = await showDatePicker(
            context: context,
            initialDate: initialDate,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (picked != null) {
            final formatted =
                "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year.toString().substring(2)}";
            controller.text = formatted;
            setState(() {
              rows[rowIndex][col.name] = formatted;
            });
          }
        },
      ),
    );
  }

  Widget _buildTotalCell(int rowIndex, ColumnConfig col) {
    return SizedBox(
      width: 150,
      child: TextFormField(
        controller: TextEditingController(
            text: rows[rowIndex][col.name]?.toString() ?? "0"),
        readOnly: true,
        decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: col.name,
            fillColor: Colors.grey[200],
            filled: true),
      ),
    );
  }

  Widget _buildAmountCell(int rowIndex, ColumnConfig col) {
    final key = "${rowIndex}_${col.name}";
    final controller = controllers[key]!;

    return SizedBox(
      width: 150,
      child: Focus(
        onFocusChange: (hasFocus) {
          if (!hasFocus) {
            final parts = controller.text.split("+");
            double total = 0;
            for (var p in parts) {
              final n = double.tryParse(p.trim());
              if (n != null) total += n;
            }
            rows[rowIndex]["Total Amount"] = total.toString();
            setState(() {});
          }
        },
        child: TextFormField(
          controller: controller,
          keyboardType: TextInputType.text,
          decoration: InputDecoration(
              border: const OutlineInputBorder(), labelText: col.name),
          onChanged: (val) => rows[rowIndex][col.name] = val,
        ),
      ),
    );
  }

  Widget buildCell(int rowIndex, ColumnConfig col) {
    switch (col.type) {
      case ColumnType.date:
        return _buildDateCell(rowIndex, col);
      case ColumnType.total:
        return _buildTotalCell(rowIndex, col);
      case ColumnType.number:
        if (col.name.toLowerCase() == "amount") {
          return _buildAmountCell(rowIndex, col);
        }
        final key = "${rowIndex}_${col.name}";
        return SizedBox(
          width: 150,
          child: TextFormField(
            controller: controllers[key],
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                border: const OutlineInputBorder(), labelText: col.name),
            onChanged: (val) => rows[rowIndex][col.name] = val,
          ),
        );
      case ColumnType.text:
      default:
        final key = "${rowIndex}_${col.name}";
        return SizedBox(
          width: 150,
          child: TextFormField(
            controller: controllers[key],
            decoration: InputDecoration(
                border: const OutlineInputBorder(), labelText: col.name),
            onChanged: (val) => rows[rowIndex][col.name] = val,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, rowIndex) {
              return Card(
                margin: const EdgeInsets.all(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: widget.columns
                                .map((col) => Padding(
                                      padding: const EdgeInsets.all(6.0),
                                      child: buildCell(rowIndex, col),
                                    ))
                                .toList(),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => deleteRow(rowIndex),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(onPressed: addRow, child: const Text("Add Row")),
            const SizedBox(width: 8),
            ElevatedButton(onPressed: saveRows, child: const Text("Save")),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
