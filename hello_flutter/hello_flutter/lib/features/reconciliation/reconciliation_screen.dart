import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../widgets/box_widget.dart';
import 'cp99_screen.dart';
import 'cp100_screen.dart'; // Fixed import
import 'remittance_screen.dart';
import 'comparison_screen.dart'; // ✅ Import the Comparison Screen

class ReconciliationScreen extends StatelessWidget {
  const ReconciliationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    // Determine columns based on screen width (responsive)
    int crossAxisCount = 1; // mobile default
    if (screenWidth > 1200) {
      crossAxisCount = 3; // desktop
    } else if (screenWidth > 800) {
      crossAxisCount = 2; // tablet
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Reconciliation")),
      body: Padding(
        padding: EdgeInsets.all(screenWidth * 0.05),
        child: GridView.count(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: screenWidth * 0.03,
          mainAxisSpacing: screenHeight * 0.03,
          childAspectRatio: 1.5,
          children: [
            // CP-99 Box → navigate to CP99Screen
            BoxWidget(
              title: "CP-99",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CP99Screen()),
                );
              },
            ),

            // CP-100 Box → navigate to CP100Screen
            BoxWidget(
              title: "CP-100",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CP100Screen()),
                );
              },
            ),

            // Remittance Form → navigate to RemittanceScreen
            BoxWidget(
              title: "Remittance Form",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const RemittanceScreen()),
                );
              },
            ),

            // ✅ Comparison Statement → navigate to ComparisonScreen
            BoxWidget(
              title: "Comparison Statement",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const ComparisonScreen()),
                );
              },
            ),

            // CP-102 → placeholder
            BoxWidget(
              title: "CP-102",
              onTap: () {
                // You can navigate to CP102Screen later
              },
            ),
          ],
        ),
      ),
    );
  }
}
