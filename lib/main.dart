import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

/// The dart2wasm trigger. `boolLocal = boolLocal | await <Future<bool>>`
/// (or `|=` / `&`) inside ANY try block (catch or finally) produces wasm
/// that Binaryen's wasm-opt rejects with
/// `[parse exception: invalid type on stack]` at -O1 through -O4.
/// -O0 compiles. Plain `changed = await f()` is fine; `int` arithmetic
/// (`n = n + await f()`) is fine — the bug is bool-`|`/`&`-specific.
Future<bool> _applyState() async => true;

Future<bool> poll() async {
  var changed = false;
  try {
    changed |= await _applyState();
    return changed;
  } finally {
    debugPrint('poll finished');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'wasm_bug',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MyHomePage(title: 'dart2wasm repro'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;

  Future<void> _incrementCounter() async {
    final changed = await poll();
    setState(() {
      if (changed) _counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _incrementCounter,
        tooltip: 'Increment',
        child: const Icon(Icons.add),
      ),
    );
  }
}
