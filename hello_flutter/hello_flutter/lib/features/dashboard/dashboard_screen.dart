import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../widgets/box_widget.dart';
import '../reconciliation/reconciliation_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    // Determine columns based on screen width (responsive)
    int crossAxisCount = 1;
    if (screenWidth > 1200) {
      crossAxisCount = 3; // desktop
    } else if (screenWidth > 800) {
      crossAxisCount = 2; // tablet
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text("Accountifer Dashboard"),
        centerTitle: true,
      ),
      body: Padding(
        padding: EdgeInsets.all(screenWidth * 0.05),
        child: GridView.count(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: screenHeight * 0.03,
          crossAxisSpacing: screenWidth * 0.03,
          childAspectRatio: 3.5,
          children: [
            // Reconciliation Box → navigates to Reconciliation screen
            BoxWidget(
              title: "Reconciliation",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ReconciliationScreen(),
                  ),
                );
              },
            ),

            // CP-91 Box → placeholder for now
            BoxWidget(
              title: "CP-91",
              onTap: () {
                // TODO: implement CP-91
              },
            ),

            // WWF Box → placeholder for now
            BoxWidget(
              title: "WWF",
              onTap: () {
                // TODO: implement WWF
              },
            ),
          ],
        ),
      ),
    );
  }
}
