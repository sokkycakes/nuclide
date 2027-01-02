/*
 * Copyright (c) 2016-2022 Vera Visions LLC.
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

/* Stiletto spectators (sokky 2027-01-02): no top/bottom bars and no
   crosshair, and a name + health plate for the watched player instead.
   Cvars cl_spectatorBars/Plate/Crosshair, see src/client/spectatorhud_cvars.qc. */
#define SPECHUD_BARS_DEFAULT 0
#define SPECHUD_PLATE_DEFAULT 1
#define SPECHUD_CROSSHAIR_DEFAULT 0

vector g_hudmins;
vector g_hudres;

struct
{
	float temp;
} g_seatslocal[4], *pSeatLocal;

font_s FONT_SCORES_NORMAL;
font_s FONT_SCORES_BOLD;

