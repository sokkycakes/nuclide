Collier grapple: continuous cable with the MegaTF hook.

Hook artwork from the user's MegaTF Complete installation:
C:/Users/sokky/Downloads/megatfcomplete/
Import: python Tools/stiletto/import_collier_grapple.py <installation>
fortress/pak0.pak -> progs/hook.mdl (37912 bytes)
SHA256: d22ab262db2179dbe905d19ef71217ffe71232c2a1c04b9693a13d38cb503c01
The unmodified Quake MDL uses the existing base/gfx/palette.lmp.

Cable behavior reference:
https://github.com/id-Software/Quake-2/blob/master/ctf/g_ctf.c
CTFGrappleDrawCable draws a straight TE_GRAPPLE_CABLE from a projected hand
position to the hook. The offset is 16 forward, 16 right, and eye height minus
8; the cable is hidden when the endpoints are less than 64 units apart.

src/client/grapple_rope.qc renders one straight, depth-tested textured ribbon
between the rendered endpoints each frame. Flight and pull use the same
shape: no sag, spring simulation, or tightening animation. First-person
attachment follows the final camera position and angles. The texture remains
base/textures/cable/cable.png and the hook retains the MegaTF mesh above.
The prior TF2-inspired sag and three-spike MegaTF chain have been removed.

Flight speed, pull, range, charges, release, damage and audio remain in the
existing Stiletto implementation. model_collision preserves the original
projectile bounds independently of the hook artwork. A small network entity
carries owner/hook references and the latch state; the client renders each
frame. Rope and hook retain the owner's Parallel Play instance masks.

Verification: python Tools/test_collier_grapple.py
Native lifecycle checks run in dedicated and rendered FTE. The rendered
fixture checks the actual rendered straight ribbon in flight and while
attached, first-person camera attachment, Quake II-style close-range hiding
without removing the hook, and release cleanup. It captures three views.
