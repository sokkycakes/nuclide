# WebCore arena performance verification — 2026-09-16

Implemented in the Nuclide UI, `workspace/webcore-fte`, and the canonical FTE
worktree `workspace/fteqw/_worktrees/webcore-cpu-renderer`. Installed the built
engine, host and plugin into the Nuclide root. Previous runtime files are in
`worldsrc/build/webcore-performance/previous-runtime/`. Launcher packages were
not republished.

## Measured result

Native test, 1280×720 arena after assets/fonts settle, approximately one second
per sample, same final arena JavaScript with the previous and new host DLLs:

| Metric | Previous host | New host |
| --- | ---: | ---: |
| Host update calls | 55 | 58 |
| Paint callbacks | 55 | 0 |
| Pixels reported dirty | 50,688,000 | 0 |
| Mean host update CPU time | 1.465 ms | 0.183 ms |

The old host repainted the complete image on every call. The new host painted
none of the stationary arena. These are short CPU samples, not a gameplay FPS
benchmark; scheduler granularity and concurrent system activity affect timing.
The comparison isolates host improvements, since both use the optimized UI.

In the actual OpenGL engine, startup reached **4 paints / 3 uploads**. Over the
next four seconds, host updates increased **83 → 174 → 264**, while paint,
upload and uploaded-byte counters stayed unchanged. The hero model continued
animating. Idle WebCore update CPU time increased by about 4.3–4.5 ms per
two-second interval. Screenshots cover the picker, video restart and reopening.

## Checks

- Engine and plugin builds succeeded. Plugin helper/behavior tests passed:
  first upload, merged damage, preserved unchanged pixels, single-pixel update,
  idle no-upload, unsupported partial-upload fallback, forced video reset,
  and hidden/resumed view signaling.
- Native host performance/rendering regression passed: idle, moved content
  clearing old pixels, canvas draw/clear, scrolling, CSS animation pacing,
  hidden timer suspension/resume, resize, cursor-only damage, changed arena
  state, and externally dispatched Windows timer messages.
- Partial paint images were compared against a forced full paint. Alpha must
  match exactly; RGB allows at most 2/255 for Cairo's clipped scaled-image
  filtering rounding. Larger differences fail and write comparison images.
- Native picker actions passed for all four heroes: preview without submission,
  confirm, duplicate suppression, queue return/reentry, rejection/retry,
  empty roster and Escape.
- Existing native timer, transparent-startup and font regressions passed.
  Nine host source-audit tests passed. Text input tests passed for both title
  menu versions with clipboard operations omitted: the clipboard test refused
  to snapshot a non-memory clipboard format, and the clipboard was left alone.
- Live engine smoke passed with an assertion that idle paint/upload counters
  stop changing. It includes `vid_restart` and close/reopen. GPU behavior was
  exercised on desktop OpenGL; other renderers use the tested full-upload
  fallback but were not live-tested here.
- Both exported patches pass `git apply --reverse --check` against the final
  external source trees.

## Reproduce

From Nuclide, with Python/Pillow and the host test sources available:

```powershell
python Tools/tests/test_webcore_performance.py
./Tools/tests/test_webcore_engine_performance.ps1
```

The native test accepts `FTEWEBCORE_DLL` and `--baseline` to measure the previous
host. Place ICU data in a `resources` directory beside that DLL. The live smoke
can use `-FullUpload` to bypass the optional partial-upload interface.
Logs, JSON results and screenshots go to `worldsrc/build/webcore-performance/`.

The engine and plugin use the existing `Tools/stiletto/build_engine.sh` and
`build_parallel_plugin.sh`. The host built successfully in `C:/w/wc-fte`.
During subsequent build-system cleanup, a global forwarding-header dependency
change triggered an unrelated multi-thousand-object rebuild; that change was
reverted and the rebuild canceled. The final CMake change scopes header refresh
to the host and passed configuration, but a fresh full rebuild of that final
CMake dependency arrangement was not completed. The installed host contains
the tested final runtime source, including its original RunLoop pumping and
repaint tracking. No global WebKitMacros change remains.

## Source and runtime record

- [Engine/plugin patch](2026-09-16-webcore-performance-engine.patch)
- [Host patch](2026-09-16-webcore-performance-host.patch)
- UI: `base/data/web/ql-menu/app.js` and `arena-entry.js`.
- Regression fixtures: `Tools/tests/fixtures/webcore-arena.{json,cfg}`.

SHA-256 of installed files:

```text
fteqw64.exe
57A5EECF18E9385017DB648D035456EA24AB6219D88C7816080A856FA4C9712E
ftewebcore.dll
B354AD45AF21727BE1BD766AE42C6B2C75D33F1399B0EE82926992E8BD1C3CA1
fteplug_webcore_x64.dll
9CF8746F4E638C98DF218A3FCCA40E058372108D79143A22EF6268842DEDDD7D
```
