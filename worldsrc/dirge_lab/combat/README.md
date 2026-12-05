# Dirge combat effect reference

Open `dirge_lab/combat/preview.tscn` and use **Run Current Scene (F6)**.
Select an effect, pause/scrub, slow playback, or drag to orbit. These are recovered
FED geometry, sprite records, curves and texture tracks, not hand-authored lookalikes.

| Entry | Original definition | Scope |
| --- | --- | --- |
| Bullet streak | a0081 — JYU_LINE_01_LEAF_0 | Complete local visual definition; 2 units |
| Staggered bullet streaks | a0070 — VIN_JYU_LINE_01_LEAF_0 | Complete local visual definition; 6 units |
| Weapon muzzle flash | r0001 — JYU_M_01_LEAF_0 | Visual units 0–4; excludes separate light and procedural sparks |
| Ground impact flash and dust | r0001 — JYU_JIMEN_HIT_02_LEAF_0 | Visual units 0–2; excludes procedural sparks |
| Expanding ring | a0051 — RING_LEAF_0 | Complete local visual definition |
| Barrier impact / shockwave | a0033 — BARIA_01_HIT_01A | Complete local visual definition; units 0, 1, 3 |

The original definition records and excluded module lists are preserved in
`effects.json`. Do not describe the two r0001 entries as complete weapon-event
ports. The procedural spark module uses a separate VU-driven renderer; the
light module also sits outside this unlit component renderer.

The preview uses 30 ticks/s, a chosen seed of 1 and source-local transforms fitted
to view. The real game clock, random state, parent/weapon matrices, camera-facing
modes, fog and framebuffer precision have not been runtime matched. Tracks are
sampled once per source tick. The same samples drive the FTE helper, so both ports
agree on this sampling convention. The ring/tracers can be faint; no brightness
boost was added. The tracer is viewed from the side for inspection.

For FTE, see `nuclide/research/dirge/combat/fte/README.md`. Godot's Export + Play
does not automatically export this reference scene into an FTE gameplay effect.
