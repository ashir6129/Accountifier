import 'package:flutter/material.dart';

class PrintButtonWidget extends StatelessWidget {
  final VoidCallback onPressed;

  const PrintButtonWidget({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.print),
      label: const Text("Print"),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.blueGrey,
      ),
    );
  }
}
