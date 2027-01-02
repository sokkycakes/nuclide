/* Panorama front end: draws the launcher from panorama/launcher.xml and
 * launcher.css (the layout recovered from sokky's Panorama patcher) with
 * PanoramaEngine on the SDL renderer. main.c keeps all the logic and hands
 * this module what to show each frame. */
#ifndef PL_UI_PANORAMA_H
#define PL_UI_PANORAMA_H

#include <SDL.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

#define PANO_BUTTONS 5   /* Play, Check, Verify, Folder, Quit, in main.c's order */

enum {
	PANO_HIT_NONE = -1,
	/* 0..PANO_BUTTONS-1: the buttons */
	PANO_HIT_MIN = 10,
	PANO_HIT_CLOSE = 11,
	PANO_HIT_DRAG = 12   /* empty window area: moves the window */
};

typedef struct {
	const char *labels[PANO_BUTTONS];
	int enabled[PANO_BUTTONS];
	int focus;              /* highlighted button, -1 for none */
	int pressed;            /* button held down by the mouse, -1 for none */
	int control_hover;      /* PANO_HIT_MIN, PANO_HIT_CLOSE or 0 */
	const char *build;      /* installed version, or "-" */
	const char *notes;
	const char *status;
	int status_error;       /* draws the status line in the error colour */
	int show_progress;
	float progress;         /* 0..1 */
	const char *detail;     /* line under the progress bar */
	const char *glyphs;     /* keyboard, xbox, xbox360, ps4, ps5, switch, steamdeck, steamcontroller */
	float notes_scroll;     /* pixels; clamped to what the notes need */
} pano_model;

/* Loads the embedded layout, styles, fonts and images. 0 on success. */
int pano_init(SDL_Renderer *r, char *err, size_t errlen);
/* Draws one frame (no present). dt is seconds since the last frame. */
void pano_draw(SDL_Renderer *r, const pano_model *m, float dt);
/* What is under a point in layout pixels (1280x720), from the last frame. */
int pano_hit(float x, float y);
/* How far the release notes can scroll, from the last frame. */
float pano_notes_max_scroll(void);
void pano_shutdown(void);

#ifdef __cplusplus
}
#endif

#endif
