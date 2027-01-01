// A reading-streak counter. Up and Down change it, so a LiveNiro script can drive it with keys.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const StreakApp());

class StreakApp extends StatelessWidget {
  const StreakApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Reading streak',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF3D7BFF), brightness: Brightness.light, useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFFF6F7F9)),
        home: const StreakPage(),
      );
}

class StreakPage extends StatefulWidget {
  const StreakPage({super.key});

  @override
  State<StreakPage> createState() => _StreakPageState();
}

class _StreakPageState extends State<StreakPage> {
  int days = 0;

  void change(int by) => setState(() => days = (days + by).clamp(0, 999));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) { change(1); return KeyEventResult.handled; }
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) { change(-1); return KeyEventResult.handled; }
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Reading streak')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$days', style: const TextStyle(fontSize: 128, fontWeight: FontWeight.w700, color: Color(0xFF0B0C0F), letterSpacing: -4)),
            Text(days == 1 ? 'day in a row' : 'days in a row', style: const TextStyle(fontSize: 24, color: Color(0xFF3D7BFF), fontWeight: FontWeight.w600)),
            const SizedBox(height: 24),
            Text('Up adds a day, Down takes one away', style: TextStyle(color: scheme.outline)),
          ]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => change(1),
          icon: const Icon(Icons.add),
          label: const Text('Read today'),
        ),
      ),
    );
  }
}
