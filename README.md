# dart2wasm repro: `bool |= await` in a try block emits invalid wasm

Minimal reproduction of a dart2wasm miscompile that survives the
dart-lang/sdk#63843 fix (present in Dart 3.13.1). Reduced from a large
Flutter app whose `--wasm` build has been broken since 2026-07.

## The trigger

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

`boolLocal = boolLocal | await <Future<bool>>` inside **any** try block
(catch or finally). All of these matter:

- **bool `|` or `&`** — plain assignment (`changed = await f()`) compiles,
  and int arithmetic (`n = n + await f()`) compiles. Writing it as `|=` or
  desugared `changed = changed | await f()` makes no difference.
- **a surrounding try** — the same statement outside any try compiles.
- **the await on the right operand** — the suspend point splits the
  binary operator; the saved left operand appears to come back with the
  wrong type in the resumption path.

## Reproduce

Pure Dart (no Flutter):

```sh
dart compile wasm -O2 -o repro.wasm bin/repro.dart
```

Flutter (this project — same trigger in `lib/main.dart`):

```sh
flutter build web --wasm
```

## Error

```text
Exception: wasm-opt failed on module repro.wasm with exit code 1:

[parse exception: invalid type on stack (at 0:56648)]
Fatal: error parsing wasm (try --debug for more info)
```

Optimization-level matrix (`dart compile wasm -O<n>`):

```text
-O0  succeeds
-O1  parse exception: invalid type on stack (at 0:63824)
-O2  parse exception: invalid type on stack (at 0:56648)
-O3  parse exception: invalid type on stack (at 0:55402)
-O4  parse exception: invalid type on stack (at 0:55402)
```

## SDKs tested

- Dart 3.13.1 stable (from Flutter 3.47.1, SDK revision
  `852b3e3608906afbe6102573cfd4407aeedd1b78`) — **contains** the #63843
  cherry-pick `8c7d961f`, still fails.
- Dart 3.14.0-147.0.dev (from flutter master 3.48.0-0.2.pre, SDK revision
  `cb056da580b6357c87b4dbea6ae850a6d808cea6`) — still fails. (That
  revision predates `ed1f2c32e120` and `db800a06387b`.)

Host: macOS arm64.

## Provenance

In the originating app the failing function symbolized (via
`--phases=cfe,tfa,codegen` + `--no-strip-wasm`, then mapping Binaryen's
error offset through the wasm name section) to a single async method
containing `changed |= await _applyState(pr);`. Stubbing that one method
made the entire ~50 MB module parse and validate cleanly.

## Related (not reproduced by this project)

Fixing the trigger above in the originating app makes it compile at -O2,
but the output then traps on the first DOM event after boot:
`Uncaught RuntimeError: unreachable` inside
`Dynamic dispatcher for MethodCallShape(call pos:1)`, reached via
package:web `streams.dart:218` (`(handleData as dynamic)(e)`) under zone
dispatch — the same failure that app shipped into production from Dart
3.12.0 at -O3 in 2026-07. A small app (this scaffold + `dart_eval`, which
adds a third-party `Type` implementation and a large dynamic-dispatch
surface) compiles and boots fine, so that second miscompile appears to
require a large program; it is not reduced here.
