# Groove Type: EX or Drive

sokky, 2027-01-02: in the hero select, after LOCK IN, each player picks a
Groove Type, EX or Drive, and then the hero locks.

- **EX** works as before: the bar fills, and a full bar pays for one use of
  the hero's EX move (`groove_action_z`).
- **Drive** starts with `groove_drive_charges` (5) charges and never gets one
  back. Each use of the hero's EX move costs one charge (sokky's pick on
  2027-01-02). Guard is free on both types; `groove_drive_guardCost 1` brings
  back the old Drive rule where every blocked hit also cost a charge.

The charges last the whole set: respawns, rounds, later games of the set and
a counterpick hero change keep what's left. They are full again when a set
starts (a rematch is a new set), when a match starts with sets off, or on a
new map.

## Where

- Pick: `cmd groove_type ex|drive` (src/server/cmd_cl.qc) sets userinfo
  `*groove`; used from the next spawn. In a set the arena rules refuse it
  once the hero is locked (base/src/rules/arena_heroes.qc). The boss keeps
  its Rage gauge.
- Charges: `HeroActions_InitResources` / `HeroActions_DrivePool`
  (src/shared/game/HeroActions.qc), kept in userinfo `*drive` with
  `*drivemap`; the arena sets `*drivereset` in `Arena_SetupRound`.
- The EX moves (HeroDoubleLaser.qc, HeroEXActions.qc) check
  `HeroActions_GrooveReady` and pay with `HeroActions_SpendGroove`. Backing
  out of Collier's Magnum zoom keeps no part of a Drive charge.
- The reveal and the set view read `arena_groove1` / `arena_groove2`.
- Timer out before a Groove Type is picked: the server locks the hero with
  the player's last pick, EX before any. Bots stay EX.

## Tests

- `Tools/tests/groove_type.qc` (29 checks): insert before `#endlist` in
  base/src/server/progs.src with progs_dat `../../maps/gt.dat`, then
  `bulwark-ded -basedir NUC -game base -enginedata ENG/data +set sv_progs maps/gt.dat +set g_gametype singleplayer +map duel_alley`.
- `Tools/tests/groove_type_duel.qc` (live bots): same, with
  `+set g_gametype duel +set bot_minClients 2 +set duel_setFirstTo 0 +set duel_roundLimit 2 +map duel_terraces`.
  QC `clientcommand()` skips the game's command parser, so the test calls
  `HeroActions_SetGrooveType` directly.
