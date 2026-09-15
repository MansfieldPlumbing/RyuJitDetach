# RyuJitDetach

RyuJitDetach is a bounded experiment that lifts RyuJIT-compiled method bodies
out of the CLR and places them in a standalone AMD64 Windows PE with no CLR
header (`ClrDirectory=0`).

This is **not** PowerShell-source compilation, script-to-native conversion, or
a general native compiler. The admitted IL is authored directly by the emitter
through `System.Reflection.Emit`; no PowerShell source is compiled.

## Verified boundary

The current experiment demonstrates only this boundary:

- authored IL is admitted to RyuJIT, not PowerShell source;
- JIT-compiled bodies are leaves and make no calls outside themselves;
- code extent comes from `RtlLookupFunctionEntry`, or from a bounded 64-byte
  scan to `RET` for leaf functions without a `RUNTIME_FUNCTION` entry;
- the output has two sections, `.text` and `.rdata`;
- it emits no `.pdata` or `.xdata`, supports no unwinding, and provides no SEH;
- the entry shim owns all Windows ABI work, including every imported call;
- success is asserted through process exit codes, not a visible window.

The experiment follows the common AMD64 `FF 25` precode indirection returned by
`GetFunctionPointer` when present, verifies the copied body from an unrelated
executable allocation, and writes the PE headers, imports, sections, and entry
shim directly.

## Personalities

| Personality | What it proves | Asserted exit code |
| --- | --- | --- |
| `Arithmetic` | A relocated RyuJIT leaf consumes the detached process ID and adds `0x1234`. | Detached process ID + `0x1234` |
| `Publication` | The native shim opens and maps a named producer manifest, then passes its address to the RyuJIT leaf. | `73`, an arbitrary sentinel selected by the self-contained test |
| `Remedy` | Authored IL enforces the bounded numeric identity and dispatch invariants encoded by the experiment. | `0` |
| `CalculatorDisplay` | A RyuJIT leaf writes and reads the admitted inline UTF-16 display layout. | `0` |

## Verify

On 64-bit Windows, from the repository root:

```powershell
pwsh -NoLogo -NoProfile -File ./tests/Test-DetachedPE.ps1
```

The test builds and launches all four personalities. Outputs are generated
beneath `build/` and are not source. CI restores a pinned PowerShell `7.6.6`
runtime rather than depending on the version preinstalled on the runner.

The first visible-window personality is specified, but not implemented, in
[`docs/WINDOW-PERSONALITY.md`](docs/WINDOW-PERSONALITY.md).

## Status

Experimental and Windows/AMD64-specific. A passing gate proves only the named
personalities and constraints above. It does not prove arbitrary JIT-code
detachment, relocation, exception handling, callback safety, or portability.

## License

[MIT](LICENSE)
