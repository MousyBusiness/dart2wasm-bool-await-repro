# `bool |= await` in a try block breaks `dart compile wasm`

This line, inside a `try` block, makes dart2wasm produce a broken wasm
module. The build fails at the wasm-opt step:

```dart
changed |= await applyState();
```

Full function:

```dart
Future<bool> applyState() async => true;

Future<bool> poll() async {
  var changed = false;
  try {
    changed |= await applyState();   // <-- this line
    return changed;
  } finally {
    print('done');
  }
}
```

## Reproduce

Pure Dart, no Flutter:

```sh
dart compile wasm -O2 -o repro.wasm bin/repro.dart
```

Or as a Flutter app (same code in `lib/main.dart`):

```sh
flutter build web --wasm
```

Both fail with:

```text
Exception: wasm-opt failed on module repro.wasm with exit code 1:

[parse exception: invalid type on stack (at 0:56648)]
Fatal: error parsing wasm (try --debug for more info)
```

## What makes it fail

All three parts are needed. Change any one and it compiles:

| Change | Result |
|---|---|
| `changed \|= await f()` in a try block | **fails** |
| Same line, written as `changed = changed \| await f()` | **fails** |
| Same, but with `&` instead of `\|` | **fails** |
| Same line, but no try block around it | compiles |
| `changed = await f()` (no `\|`) | compiles |
| Ints instead of bools: `n = n + await f()` | compiles |
| Await first, then combine: `final x = await f(); changed = changed \| x;` | compiles (workaround) |

So: a **bool** local, updated with `|` or `&`, where the right side is an
**await**, inside a **try**. It doesn't matter if the try has a `catch` or a
`finally`.

## Optimization levels

```text
-O0  compiles
-O1  fails
-O2  fails  (flutter release default)
-O3  fails
-O4  fails
```

## Versions tested

Both fail:

- Dart 3.13.1 stable (Flutter 3.47.1). This version already includes the
  fix for #63843 (`8c7d961f`) — this is a different bug.
- Dart 3.14.0-147.0.dev (Flutter master 3.48.0-0.2.pre).

macOS arm64.

## Where this came from

Reduced from a large Flutter app that hasn't been able to build for wasm
since July 2026. The whole ~50 MB module failed to validate because of one
`changed |= await _applyState(pr);` line. We found it by compiling with
`--phases=cfe,tfa,codegen --no-strip-wasm`, running wasm-opt by hand, and
looking up which function owned the byte offset in the error. Stubbing
that one method made the whole module pass.

## A second bug (not reproduced here)

With the line above rewritten, the same app compiles — but then crashes on
startup: `RuntimeError: unreachable` inside
`Dynamic dispatcher for MethodCallShape(call pos:1)`, hit as soon as the
first DOM event fires (via package:web `streams.dart:218`,
`(handleData as dynamic)(e)`). A small app doesn't trigger it, so it seems
to need a large amount of dynamic dispatch. Mentioned here for context
only.
