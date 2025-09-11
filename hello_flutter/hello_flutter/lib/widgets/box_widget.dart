import 'package:flutter/material.dart';
import '../core/theme.dart';

class BoxWidget extends StatelessWidget {
  final String title;
  final VoidCallback? onTap;

  const BoxWidget({super.key, required this.title, this.onTap});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(screenWidth * 0.03),
        decoration: BoxDecoration(
          color: AppTheme.primaryColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Center(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              color: Colors.white,
              fontSize: screenWidth * 0.05, // responsive font size
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
