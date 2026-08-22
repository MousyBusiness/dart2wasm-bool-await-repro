// Pure-Dart repro — no Flutter involved:
//
//   dart compile wasm -O2 -o repro.wasm bin/repro.dart
//
// Fails with:
//   Exception: wasm-opt failed on module repro.wasm with exit code 1:
//   [parse exception: invalid type on stack (at 0:56648)]
//   Fatal: error parsing wasm (try --debug for more info)
//
// -O0 compiles; -O1/-O2/-O3/-O4 all fail.
//
// The trigger is `boolLocal = boolLocal | await <Future<bool>>` (also as
// `|=`, also with `&`) inside any try block (catch or finally). Removing
// the try, using plain assignment (`changed = await f()`), or switching to
// int arithmetic (`n = n + await f()`) all compile fine.

Future<bool> applyState() async => true;

Future<bool> poll() async {
  var changed = false;
  try {
    changed |= await applyState();
    return changed;
  } finally {
    print('done');
  }
}

void main() async {
  print(await poll());
}
