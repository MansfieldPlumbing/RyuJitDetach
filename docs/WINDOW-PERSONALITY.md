# Window personality

This document specifies a possible next personality. It is not an implemented
or verified capability.

## First visible-window boundary

The initial window personality should keep all Windows ABI work in the native
entry shim and use this call sequence:

1. `GetModuleHandleW`
2. `RegisterClassExW`
3. `CreateWindowExW`
4. `DefWindowProcW`

Resolve `DefWindowProcW` from `user32.dll` and write its raw address directly
to the `WNDCLASSEXW.lpfnWndProc` field at AMD64 offset `8`. Do not create or
marshal a managed delegate for the callback.

With `DefWindowProcW` installed directly as `lpfnWndProc`, no emitted code from
this project sits on the user32 callback path. That keeps the first visible
window within the current no-`.pdata`, no-`.xdata`, no-unwinding boundary.

## Deliberately later

A custom window procedure changes the safety boundary. Code owned by this
project would then execute as a user32 callback and would require correct
Windows x64 ABI handling plus `.pdata`/`.xdata` unwind metadata. That work must
be implemented and tested explicitly before a custom `WndProc` is claimed.
