import 'package:flutter/material.dart';

void main() {
  runApp(const AlpineKurdiApp());
}

class AlpineKurdiApp extends StatelessWidget {
  const AlpineKurdiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AlpineQuest Kurdi 3D',
      theme: ThemeData.dark(),
      home: const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.terrain, size: 64, color: Colors.greenAccent),
              SizedBox(height: 16),
              Text(
                'AlpineQuest Kurdi 3D',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text('Beyanî başî! Nexşeya 3D amade ye.'),
            ],
          ),
        ),
      ),
    );
  }
}