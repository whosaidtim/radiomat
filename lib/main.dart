import 'package:flutter/material.dart';

void main() {
  runApp(const RadiomatApp());
}

class RadiomatApp extends StatelessWidget {
  const RadiomatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Radiomat',
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text(
            'Radiomat',
            style: TextStyle(color: Colors.white, fontSize: 24),
          ),
        ),
      ),
    );
  }
}
