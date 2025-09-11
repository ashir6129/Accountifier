import 'dart:convert';
import 'package:http/http.dart' as http;

class RemittanceService {
  static const String baseUrl = "http://YOUR_BACKEND_URL/api/remittance";

  static Future<List<Map<String, dynamic>>> fetchAll() async {
    final response = await http.get(Uri.parse(baseUrl));
    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(json.decode(response.body));
    } else {
      throw Exception('Failed to fetch Remittance rows');
    }
  }

  static Future<void> saveRows(List<Map<String, String>> rows,
      {required String bankCode,
      required String subdivision,
      required String bankName}) async {
    final enrichedRows = rows.map((row) {
      return {
        ...row,
        "officeCode": bankCode,
        "subDivision": subdivision,
        "bankName": bankName
      };
    }).toList();

    final response = await http.post(
      Uri.parse(baseUrl),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"rows": enrichedRows}),
    );

    if (response.statusCode != 201) {
      throw Exception('Failed to save Remittance rows');
    }
  }

  static Future<void> deleteRow(String id) async {
    final response = await http.delete(Uri.parse("$baseUrl/$id"));
    if (response.statusCode != 200) {
      throw Exception('Failed to delete row');
    }
  }

  static String getPDFUrl() {
    return "$baseUrl/pdf";
  }
}
