/*
 * Copyright (c) 2026 Vera Visions LLC.
 *
 * Permission to use, copy, modify, and distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF MIND, USE, DATA OR PROFITS, WHETHER
 * IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING
 * OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
*/

/* Which parts of the spectator HUD draw (src/client/spectatorhud.qc, and
   the crosshair in View.qc). A game picks the defaults by defining these in
   its client defs.h; players can still change the cvars.

   SPECHUD_BARS_DEFAULT       top bar (scores, timer) and bottom bar (key
                              hints, watched name, camera mode)
   SPECHUD_PLATE_DEFAULT      name and health plate of the watched player
   SPECHUD_CROSSHAIR_DEFAULT  crosshair while spectating (the engine one and
                              the free-cam "+") */
#ifndef SPECHUD_BARS_DEFAULT
#define SPECHUD_BARS_DEFAULT 1
#endif
#ifndef SPECHUD_PLATE_DEFAULT
#define SPECHUD_PLATE_DEFAULT 0
#endif
#ifndef SPECHUD_CROSSHAIR_DEFAULT
#define SPECHUD_CROSSHAIR_DEFAULT 1
#endif

var bool autocvar_cl_spectatorBars = SPECHUD_BARS_DEFAULT;
var bool autocvar_cl_spectatorPlate = SPECHUD_PLATE_DEFAULT;
var bool autocvar_cl_spectatorCrosshair = SPECHUD_CROSSHAIR_DEFAULT;
