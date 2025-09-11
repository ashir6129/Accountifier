import 'package:flutter/material.dart';
import 'remittance_add_screen.dart';
import 'remittance_show_screen.dart';
import '../../widgets/box_widget.dart';

class RemittanceScreen extends StatelessWidget {
  const RemittanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    int crossAxisCount = 1;
    if (screenWidth > 1200) {
      crossAxisCount = 3;
    } else if (screenWidth > 800) {
      crossAxisCount = 2;
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Remittance Screen")), // Updated title
      body: Padding(
        padding: EdgeInsets.all(screenWidth * 0.05),
        child: GridView.count(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: screenWidth * 0.03,
          mainAxisSpacing: 20,
          childAspectRatio: 1.5,
          children: [
            BoxWidget(
              title: "Add Remittance",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const RemittanceAddScreen()),
                );
              },
            ),
            BoxWidget(
              title: "Show Remittances",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const RemittanceShowScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
