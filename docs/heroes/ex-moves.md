# Per-hero EX moves

Designed by sokky (2027-01-01). Each move replaces Double Lasers in the
hero's `groove_action_z` and costs the same full EX bar (Z, or Shift release
at full charge). Heroes that don't name one (Beaumont, Clazy, ...) keep
Double Lasers from `hero_base.def`. Code: `src/shared/game/HeroEXActions.qc`,
the vault in `src/shared/physics/arch_piledrive.qc`. Particles:
`base/particles/ex_moves.cfg` (placeholders built from the Juliet orb
textures). Test: `Tools/tests/ex_hero_moves.qc` (headless, 59 checks) and
`Tools/tests/ex_moves_bots.qc` (live bot duel that forces an EX every 2.5 s).

Everything marked *pick* was left open by the design and is a cvar (server)
or a define (shared movement, so the client predicts it).

## Collier: EX Piercing Magnum (`piercing_magnum`)

Reworked 2027-01-01 (sokky): zoom like Deadlock, 3 s window, primary shoots,
Groove again cancels and keeps 25%.

- The Groove button spends the full bar and zooms in for up to 3 s
  (`ex_magnum_window`). The cut-in plays on the zoom. A red laser sight that
  everyone sees follows his aim the whole time (no lock any more: the shot goes
  exactly where he aims when he presses). The sight is a solid beam
  (`particles/deadlock/dl_beam`, no step); the old one was a radial blob
  repeated every 4 u, which read as dots.
- Zoom: FOV x0.5556 (`ex_magnum_zoom`, Deadlock's -40 deg relative zoom at a
  90 FOV), eased in over 0.10 s and out over 0.12 s (`cg_zoomInTime`,
  `cg_zoomOutTime`, Deadlock's camera lerps). Mouse sensitivity scales with
  the FOV ratio, as in Deadlock. The easing applies to every view zoom.
- While zoomed he moves at full speed (Deadlock's default zoom move speed),
  can jump and dodge. His gun is held quiet; a primary held into the zoom does
  nothing until it is released and pressed again.
- Primary takes the shot: one instant hitscan along his view (4096 u,
  `ex_magnum_range`) with the smoky tracer from the Deadlock tests
  (`deadlock.tracer`, our own procedural textures). It ignores Guard and
  perfect parries and takes no Guard HP: 2 damage to a target guarding towards
  him, 3 otherwise (`ex_magnum_guardDamage`, `ex_magnum_damage`).
- Pierces up to 4 players (`ex_magnum_pierce`) and projectiles, stops at world
  geometry, goes through ArchStiletto's armor. 0.4 s recovery
  (`ex_magnum_recovery`).
- Groove again cancels and gives back 25% of a full bar
  (`ex_magnum_cancelKeep`). *Pick:* raising Guard also backs out (keeps 25%),
  and so do stuns, grabs, freezes and anything that takes him off his feet.
  Death/respawn just clears it.
- *Pick:* if the 3 s run out with no shot, the move ends and the bar is spent
  (`ex_magnum_timeoutKeep` 0; set 0.25 to treat it like a cancel).
- Bots never use EX moves, so nothing changes for them.

## Vagrant: EX Tether Knife (`tether_knife`)

- Throws a knife (1100 u/s, lighter arc than the warpknife) that plants on the
  first wall, floor or enemy it meets, or in mid-air after 1.2 s
  (`ex_tether_speed`, `ex_tether_flight`).
- Indestructible: it isn't a `projectile_*` once thrown, so melee cuts, bullet
  clashes, reflects and Juliet's nova can't touch it, and Vagrant getting hit
  doesn't despawn it (the warpknife does).
- Planted, it projects a 160 u snare for 4 s (`ex_tether_radius`, `ex_tether_time`).
  Enemies inside take 1 damage once per field (*pick*, `ex_tether_damage`)
  and are snared: no air dodge, no air stall, no double jump, half move speed
  (*pick*, `EX_SNARE_MOVE_SCALE`). A dodge or stall in progress ends when they enter.
- Vagrant's tool press with a planted tether out warps her to it: no 1.3 s
  long-warp freeze and no warp cooldown. *Pick:* one warp per knife, and the
  field stays up after she warps.
- One knife rule (nuclide PR 53): *pick:* the tether is NOT the one knife. It
  doesn't use or wait for the shared knife cooldown, and it doesn't block the
  throw, warpknife or melee. While it's planted and unused, the tool press
  goes to the tether warp instead of the warpknife.

## ArchStiletto: EX Seismic Vault (`seismic_vault`)

- A committed upward arc (640 u/s up, 240 u/s along his facing, about 190 u
  high; `ARCH_VAULT_*` in `pmove.h`). Armored the whole way: hits are blocked
  like the flurry's, nothing breaks it (unblockable hits still go through).
- Any enemy in the air whose hull comes within 48 u of his is caught. Then it
  runs like the boss's lunge grab (sokky 2027-01-01, "like Ganondorf's flame
  choke"): the boss's 380 u/s hop while he holds them up in front of him
  (about 0.48 s), then at the top of the hop he dunks them, diving down and
  forward together (1200 down, 420 forward: `ARCH_VAULT_HOLD_HOP`,
  `ARCH_VAULT_DIVE_*`). Armored through the hold and the dunk. Before this fix
  the catch went straight into the plunge at 1500 u/s, so it hit the floor in
  about 0.1 s with no visible grab.
  Grounded enemies are never caught (*pick*: anti-air only).
- Landing: 2 damage that Guard can't stop (*pick*: a catch beats Guard), then
  a 0.6 s floor stun (`STILETTO_PUNISH_VAULTSLAM`, `ARCH_VAULT_STAGGER`).
  *Pick:* the "ground bounce" is the stun pose; there's no extra pop upward.
- No catch: the vault ends at the apex and he falls normally, punishable.
- Look (sokky 2027-01-01): from the catch until the landing he plays the arena
  boss's carry pose (`weapon_02_004`, what the boss shows in its piledrive;
  animgraph param `arch_grab`).

### Cleave follow-up (sokky 2027-01-01)

- Primary while the vault is still rising but slower than 320 u/s (the last
  ~0.1 s before the apex, `ARCH_CLEAVE_WINDOW_SPEED`). Earlier presses do
  nothing and don't fire. *Pick:* only when nobody was caught (a catch turns
  the vault into the slam first).
- Ball spin: he hangs in the air for 0.25 s (`ex_cleave_spin`) in Clazy's
  front-air roll (`Jmp_FrontAir_Roll_Start` then `_Loop`, hands stay on the
  axe), then drops straight down at 1300 u/s (`ARCH_CLEAVE_DROP_SPEED`) with
  the axe brought over his head and down in front (`Arch_CleaveDrop`, made in
  `make_charge_moves.py`; param `arch_cleave` 1 roll start, 2 roll, 3 drop).
- Hits: on the way down, a box from his hull out to 72 u in front
  (`ex_cleave_reach`) hits every enemy it passes; on landing, a 110 u shock
  around him (`ex_cleave_landRadius`). 2 damage (`ex_cleave_damage`), once per
  enemy per cleave.
- Guard stops it (*pick*): it's an ordinary axe hit, so Guard and parries
  work, unlike the catch.
- Armor: yes through the spin and the drop, same as the vault.
- Recovery: 0.5 s after landing with no attacks, EX actions or Guard
  (`ex_cleave_recovery`). Safety: it ends after 2.5 s if he never lands.

## Juliet: EX Psycho Nova (`psycho_nova`)

- No Full Orb out: a 160 u shockwave around her. Enemies take 1 damage
  (normal Guard rules) and are shoved 750 u/s away and 260 u/s up whether
  they guard or not (*pick*). Enemy shots in the radius are destroyed. Her
  bank is set to Stage 3 at once: Psycho Blade on melee, Full Orb on the tool
  reload (`ex_nova_*`).
- A Full Orb of hers in flight: the newest one turns into a gravity well
  where it is, for 1.2 s, 200 u (`ex_well_*`). Enemies inside are snared (the
  same snare as the tether) and pulled toward the centre; then it bursts for 2
  damage (normal Guard rules). *Pick:* the well replaces the orb; the nova and
  the Stage 3 bank don't happen on that cast.

## Cut-in and callout

Each move calls `HeroActions_MarkGrooveAction` with its own kind (5 to 9 in
`HeroActions.h`; 4 is Rage Install from PR 50), so the portrait cut-in
(nuclide PR 50 + bulwark-engine PR 41) and the overhead callout play for all
of them. Magnum and Tether and Vault and Nova announce on the press; the
gravity well announces as "GRAVITY WELL".

## Bots

On playtest the duel bots never use EX (StilettoBot.qc has no EX code), so
nothing there changed. The one bot-visible change: a Vagrant bot whose
tether is planted warps to it on its next tool press.
