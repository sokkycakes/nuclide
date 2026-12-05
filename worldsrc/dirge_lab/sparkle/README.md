# Original Dirge sparkle reference

Open `dirge_lab/sparkle/preview.tscn` in Stiletto World Editor and run the current
scene (F6). The full 16-state, 32-source-tick animation is recovered from the
game's section-4 sprite records and matched to the minibot capture.

`glint.gd` is a reusable Node2D. Set `age_ticks` from the owning effect clock;
it stops drawing at 32. Position/scale are supplied by the owner. The preview
repeats separately and uses an uncalibrated 30 source ticks/second. Layer numbers
are draw positions, so their roles change when earlier layers disappear.

The raw atlas alpha is intentional. The shader applies GS 128-based modulation
and additive blending. Do not substitute an ordinary alpha-doubled texture.

This is the isolated glint, not a reconstruction of the minibot emitter's world
placement or random motion. The sibling research workspace documents the code,
exact source matches and current limitations in `docs/dirge-sparkle-runtime.md`.
The FTE bundle is under `nuclide/research/dirge/sparkle/fte/`.
