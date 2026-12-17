/* Panorama front end for the playtest launcher.
 *
 * Rebuilt on 2026-12-17 to match sokky's Panorama patcher, whose source was
 * lost: the layout, styles, fonts, art and glyphs are the exact files
 * extracted from that build (panorama/README.md), and this code was written
 * new to drive them the way the seven --capture frames of that build show.
 * Nothing here is decompiled.
 *
 * PanoramaEngine (MIT) lays out and paints the document; this file feeds it
 * main.c's state, draws its draw list with SDL_RenderGeometry, and hit-tests
 * the laid-out buttons. Arial goes through Bulwark's gdifont, as it did in
 * the original ("Arial: N glyphs rasterized by Bulwark gdifont"). */
#include "ui_panorama.h"

extern "C" {
#include "thirdparty/stb_image.h"
#include "gdifont.h"
}

#include "ui/panorama/panorama_font_atlas.hpp"
#include "ui/panorama/panorama_paint.hpp"
#include "ui/panorama/panorama_render_backend.hpp"
#include "ui/panorama/panorama_resource_provider.hpp"
#include "ui/panorama/panorama_style.hpp"
#include "ui/panorama/panorama_view.hpp"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <memory>
#include <optional>
#include <string>
#include <unordered_map>
#include <vector>

using namespace panorama;

extern "C" {
typedef struct { const char *name; size_t size, zsize; const unsigned char *zdata; } pl_resource;
extern const pl_resource pl_resources[];
/* the classic UI's DejaVu faces (out/gen/font_data.c): fallbacks when the
   private fonts weren't available at build time */
extern const unsigned char font_regular[];
extern const unsigned int font_regular_len;
extern const unsigned char font_bold[];
extern const unsigned int font_bold_len;
}

namespace {

constexpr float VW = 1280.0F, VH = 720.0F;

const char *const kButtonIds[PANO_BUTTONS] = {"Play", "Check", "Verify", "Folder", "Quit"};

/* ---------- embedded files ---------- */

std::map<std::string, std::vector<unsigned char>> g_files;

void inflate_resources()
{
	for (const pl_resource *r = pl_resources; r->name; r++) {
		int len = 0;
		char *data = stbi_zlib_decode_malloc_guesssize_headerflag((const char *)r->zdata, (int)r->zsize,
		                                                         (int)r->size, &len, 1);
		if (!data || (size_t)len != r->size) {
			fprintf(stderr, "Missing or invalid embedded resource: %s\n", r->name);
			free(data);
			continue;
		}
		g_files[r->name].assign((unsigned char *)data, (unsigned char *)data + len);
		free(data);
	}
}

const std::vector<unsigned char> *file(const std::string &name)
{
	auto it = g_files.find(name);
	return it == g_files.end() ? nullptr : &it->second;
}

/* ---------- renderer ---------- */

class SdlBackend final : public PanoramaRenderBackend {
public:
	SDL_Renderer *r = nullptr;
	struct Tex {
		SDL_Texture *t;
		int w, h;
		bool premultiplied;
	};
	std::unordered_map<PanoramaTextureId, Tex> textures;
	PanoramaTextureId next = 1;

	/* The glyph atlas comes premultiplied (coverage in every channel). SDL's
	   software renderer has no custom blend modes, so it is turned into
	   white with straight alpha and drawn with the ordinary blend. */
	static const unsigned char *straighten(const unsigned char *rgba, size_t n, std::vector<unsigned char> &buf)
	{
		buf.assign(rgba, rgba + n);
		for (size_t i = 0; i + 3 < n; i += 4)
			buf[i] = buf[i + 1] = buf[i + 2] = 255;
		return buf.data();
	}

	PanoramaTextureId add(const unsigned char *rgba, int w, int h, bool premultiplied)
	{
		std::vector<unsigned char> buf;
		SDL_Texture *t = SDL_CreateTexture(r, SDL_PIXELFORMAT_ABGR8888, SDL_TEXTUREACCESS_STATIC, w, h);
		if (!t)
			return 0;
		if (premultiplied)
			rgba = straighten(rgba, (size_t)w * h * 4, buf);
		SDL_UpdateTexture(t, nullptr, rgba, w * 4);
		SDL_SetTextureBlendMode(t, SDL_BLENDMODE_BLEND);
		SDL_SetTextureScaleMode(t, SDL_ScaleModeLinear);
		PanoramaTextureId id = next++;
		textures[id] = {t, w, h, premultiplied};
		return id;
	}
	/* the library only generates the glyph atlas, whose texels are premultiplied */
	PanoramaTextureId generate_texture(std::span<const unsigned char> rgba, int w, int h) override
	{
		return add(rgba.data(), w, h, true);
	}
	void release_texture(PanoramaTextureId id) override
	{
		auto it = textures.find(id);
		if (it == textures.end())
			return;
		SDL_DestroyTexture(it->second.t);
		textures.erase(it);
	}
	bool update_texture(PanoramaTextureId id, std::span<const unsigned char> rgba, int w, int h) override
	{
		auto it = textures.find(id);
		if (it == textures.end() || it->second.w != w || it->second.h != h)
			return false;
		std::vector<unsigned char> buf;
		const unsigned char *px = it->second.premultiplied ? straighten(rgba.data(), rgba.size(), buf) : rgba.data();
		return SDL_UpdateTexture(it->second.t, nullptr, px, w * 4) == 0;
	}
	bool update_texture_regions(PanoramaTextureId id, int tw, int th,
	                            std::span<const PanoramaTextureRegionUpdate> regions) override
	{
		auto it = textures.find(id);
		if (it == textures.end() || it->second.w != tw || it->second.h != th)
			return false;
		for (const PanoramaTextureRegionUpdate &u : regions) {
			SDL_Rect rc = {u.x, u.y, u.width, u.height};
			int pitch = u.row_pitch ? (int)u.row_pitch : u.width * 4;
			std::vector<unsigned char> buf;
			const unsigned char *px = it->second.premultiplied ? straighten(u.rgba.data(), u.rgba.size(), buf) : u.rgba.data();
			if (SDL_UpdateTexture(it->second.t, &rc, px, pitch) != 0)
				return false;
		}
		return true;
	}
	/* frames are drawn straight from the draw list (draw_list() below) */
	PanoramaCompiledGeometryHandle compile_geometry(std::span<const PanoramaPaintVertex>, std::span<const int>,
	                                                float) override
	{
		return 0;
	}
	void render_geometry(PanoramaCompiledGeometryHandle, PanoramaTextureId, const PanoramaDrawConstants &) override {}
	void release_geometry(PanoramaCompiledGeometryHandle) override {}

	void draw(const PanoramaDrawList &list)
	{
		std::vector<SDL_Vertex> verts;
		SDL_SetRenderDrawBlendMode(r, SDL_BLENDMODE_BLEND);
		for (const PanoramaDrawCommand &cmd : list.commands) {
			if (cmd.vertices.empty() || cmd.indices.empty())
				continue; /* backdrop blur: not used by the launcher */
			SDL_Texture *tex = nullptr;
			if (cmd.texture) {
				auto it = textures.find(cmd.texture);
				if (it == textures.end())
					continue;
				tex = it->second.t;
			}
			if (cmd.scissor) {
				SDL_Rect clip = {(int)cmd.scissor_x, (int)cmd.scissor_y, (int)(cmd.scissor_width + 0.5F),
				                 (int)(cmd.scissor_height + 0.5F)};
				SDL_RenderSetClipRect(r, &clip);
			} else {
				SDL_RenderSetClipRect(r, nullptr);
			}
			bool identity = cmd.constants.is_identity();
			verts.clear();
			verts.reserve(cmd.vertices.size());
			for (const PanoramaPaintVertex &v0 : cmd.vertices) {
				PanoramaPaintVertex v = identity ? v0 : panorama_apply_draw_constants(v0, cmd.constants);
				SDL_Vertex o;
				o.position = {v.x, v.y};
				o.tex_coord = {v.u, v.v};
				o.color = {v.color.r, v.color.g, v.color.b, v.color.a};
				verts.push_back(o);
			}
			SDL_RenderGeometry(r, tex, verts.data(), (int)verts.size(), cmd.indices.data(), (int)cmd.indices.size());
		}
		SDL_RenderSetClipRect(r, nullptr);
	}
};

SdlBackend g_backend;

/* ---------- gdifont for Arial ---------- */

struct GdiSize {
	gdifont_t *font = nullptr;
	int ascent = 0, sw = 0, sh = 0, pad = 0;
	std::vector<unsigned char> scratch;
};
std::unordered_map<int, GdiSize> g_gdi_sizes;
unsigned g_gdi_glyphs;

gdifont_t *gdi_font_for_ppem(const unsigned char *data, size_t len, int ppem, int weight)
{
	/* the CreateFont cell height whose em is the CSS pixel size */
	int tall = std::max(1, (int)(ppem * 1.2F + 0.5F));
	gdifont_t *best = nullptr;
	int bestdiff = 1 << 30;
	for (int tries = 0; tries < 6; tries++) {
		gdifont_t *f = gdifont_create_memory(data, len, tall, weight, 0, GDIFONT_ANTIALIASED, nullptr);
		if (!f)
			break;
		int got = gdifont_metrics(f)->ppem, diff = std::abs(got - ppem);
		if (diff < bestdiff) {
			if (best)
				gdifont_free(best);
			best = f;
			bestdiff = diff;
		} else {
			gdifont_free(f);
		}
		if (got == ppem)
			break;
		tall += ppem > got ? 1 : -1;
		if (tall < 1)
			break;
	}
	return best;
}

bool gdi_rasterize(const std::string &identity, const unsigned char *data, std::size_t len, int pixel_size, int weight,
                   char32_t cp, PanoramaRasterGlyph &out)
{
	if (identity.find("arial") == std::string::npos || !data || !len || pixel_size < 1 || pixel_size > 256)
		return false;
	GdiSize &sz = g_gdi_sizes[pixel_size];
	if (!sz.font) {
		sz.font = gdi_font_for_ppem(data, len, pixel_size, weight % kPanoramaFontFamilyStride);
		if (!sz.font)
			return false;
		const gdifont_metrics_t *tm = gdifont_metrics(sz.font);
		sz.ascent = tm->ascent;
		sz.pad = tm->height * 2;
		sz.sw = tm->max_char_width + sz.pad * 2;
		sz.sh = tm->height + sz.pad * 2;
		sz.scratch.assign((size_t)sz.sw * sz.sh, 0);
	}
	/* one character as ExtTextOut draws it, cropped to its ink */
	unsigned u = (unsigned)cp;
	std::fill(sz.scratch.begin(), sz.scratch.end(), 0);
	int adv = gdifont_text_out(sz.font, sz.pad, sz.pad, &u, 1, sz.scratch.data(), sz.sw, sz.sh, sz.sw);
	int minx = sz.sw, miny = sz.sh, maxx = -1, maxy = -1;
	for (int y = 0; y < sz.sh; y++)
		for (int x = 0; x < sz.sw; x++)
			if (sz.scratch[(size_t)y * sz.sw + x]) {
				minx = std::min(minx, x);
				maxx = std::max(maxx, x);
				miny = std::min(miny, y);
				maxy = std::max(maxy, y);
			}
	g_gdi_glyphs++;
	out.advance = (float)adv;
	if (maxx < 0)
		return true; /* a space */
	out.width = maxx - minx + 1;
	out.height = maxy - miny + 1;
	out.left = minx - sz.pad;
	out.top = sz.ascent - (miny - sz.pad);
	out.coverage.resize((size_t)out.width * out.height);
	for (int y = 0; y < out.height; y++)
		std::memcpy(&out.coverage[(size_t)y * out.width], &sz.scratch[(size_t)(miny + y) * sz.sw + minx],
		            (size_t)out.width);
	return true;
}

/* ---------- state ---------- */

struct Image {
	PanoramaTextureId id = 0;
	int w = 0, h = 0;
};

std::unique_ptr<PanoramaView> g_view;
std::unique_ptr<PanoramaFontAtlas> g_atlas;
std::map<std::string, Image> g_images;
std::string g_glyph_set;
PanoramaNode *g_buttons[PANO_BUTTONS];
PanoramaNode *g_button_labels[PANO_BUTTONS];
PanoramaNode *g_min, *g_close, *g_clip, *g_notes, *g_status, *g_detail, *g_build, *g_progress;
PanoramaNode *g_glyph_nodes[4];

Image load_image(const std::string &path)
{
	auto it = g_images.find(path);
	if (it != g_images.end())
		return it->second;
	Image img;
	const std::vector<unsigned char> *bytes = file(path);
	if (bytes) {
		if (path.size() > 4 && path.compare(path.size() - 4, 4, ".bmp") == 0) {
			SDL_RWops *rw = SDL_RWFromConstMem(bytes->data(), (int)bytes->size());
			SDL_Surface *s = rw ? SDL_LoadBMP_RW(rw, 1) : nullptr;
			SDL_Surface *c = s ? SDL_ConvertSurfaceFormat(s, SDL_PIXELFORMAT_ABGR8888, 0) : nullptr;
			if (c) {
				std::vector<unsigned char> px((size_t)c->w * c->h * 4);
				for (int y = 0; y < c->h; y++)
					std::memcpy(&px[(size_t)y * c->w * 4], (unsigned char *)c->pixels + (size_t)y * c->pitch,
					            (size_t)c->w * 4);
				img = {g_backend.add(px.data(), c->w, c->h, false), c->w, c->h};
			}
			SDL_FreeSurface(c);
			SDL_FreeSurface(s);
		} else {
			int w, h, n;
			unsigned char *px = stbi_load_from_memory(bytes->data(), (int)bytes->size(), &w, &h, &n, 4);
			if (px) {
				img = {g_backend.add(px, w, h, false), w, h};
				stbi_image_free(px);
			}
		}
	}
	if (!img.id)
		fprintf(stderr, "Cannot read %s\n", path.c_str());
	g_images[path] = img;
	return img;
}

void set_image(PanoramaNode *n, const Image &img)
{
	if (!n || n->paint_texture == img.id)
		return;
	n->paint_texture = img.id;
	n->paint_texture_natural_width = (float)img.w;
	n->paint_texture_natural_height = (float)img.h;
	n->mark_style_dirty();
}

bool g_dirty;

void set_text(PanoramaNode *n, const char *s)
{
	std::string t = s ? s : "";
	if (n && n->text != t) {
		n->text = t;
		n->mark_style_dirty();
		g_dirty = true;
	}
}

void set_class(PanoramaNode *n, const char *k, bool on)
{
	if (!n || n->has_class(k) == on)
		return;
	if (on)
		n->classes.emplace_back(k);
	else
		n->classes.erase(std::remove(n->classes.begin(), n->classes.end(), k), n->classes.end());
	n->mark_style_dirty();
	g_dirty = true;
}

void set_flag(PanoramaNode *n, bool &field, bool on)
{
	if (n && field != on) {
		field = on;
		n->mark_style_dirty();
		g_dirty = true;
	}
}

void set_enabled(PanoramaNode *n, bool on)
{
	const char *v = on ? "true" : "false";
	auto it = n->attributes.find("enabled");
	if (it != n->attributes.end() && it->second == v)
		return;
	n->attributes["enabled"] = v;
	n->mark_style_dirty();
	g_dirty = true;
}

bool inside(const PanoramaNode *n, float x, float y)
{
	return n && x >= n->layout.x && y >= n->layout.y && x < n->layout.x + n->layout.width &&
	       y < n->layout.y + n->layout.height;
}

void apply_glyphs(const char *set)
{
	std::string s = set && set[0] ? set : "keyboard";
	if (s == g_glyph_set)
		return;
	g_glyph_set = s;
	static const char *const keys[4] = {"Arrow_Up_Key_Dark", "Arrow_Down_Key_Dark", "Enter_Key_Dark", "Esc_Key_Dark"};
	static const char *const pads[4] = {"dup", "ddown", "south", "east"};
	for (int i = 0; i < 4; i++) {
		std::string path = s == "keyboard" ? std::string("panorama/glyphs/keyboard/") + keys[i] + ".png"
		                                   : "panorama/glyphs/" + s + "/" + pads[i] + ".png";
		set_image(g_glyph_nodes[i], load_image(path));
	}
	g_dirty = true;
}

} // namespace

extern "C" int pano_init(SDL_Renderer *r, char *err, size_t errlen)
{
	g_backend.r = r;
	set_panorama_render_backend(&g_backend);
	panorama_set_glyph_rasterizer(gdi_rasterize);
	inflate_resources();

	/* families named in launcher.css; a face the build didn't have falls
	   back to DejaVu */
	struct Face {
		const char *family, *path;
		const unsigned char *fallback;
		unsigned fallback_len;
	};
	const Face faces[] = {
		{"standard", "panorama/fonts/standard_07_57.ttf/standard_07_57.ttf", font_bold, font_bold_len},
		{"hooge", "panorama/fonts/standard_07_57.ttf/hooge-0557-regular_ufonts.com.ttf", font_bold, font_bold_len},
		{"Arial", "panorama/fonts/arial.ttf", font_regular, font_regular_len},
	};
	PanoramaFontAtlasLoadOptions opts;
	opts.resource_root = "/nonexistent-launcher-root";
	for (const Face &f : faces) {
		const char *name = f.path;
		if (!file(name)) {
			std::string alt = std::string("fallback/") + f.family + ".ttf";
			g_files[alt].assign(f.fallback, f.fallback + f.fallback_len);
			name = g_files.find(alt)->first.c_str();
		}
		opts.faces.push_back({name, panorama_register_font_family(f.family) * kPanoramaFontFamilyStride + 400, 0.0F});
	}
	opts.font_bytes_provider = [](std::string_view face) -> std::optional<std::vector<unsigned char>> {
		const std::vector<unsigned char> *b = file(std::string(face));
		return b ? *b : std::vector<unsigned char>(); /* never look on disk */
	};
	g_atlas = std::make_unique<PanoramaFontAtlas>();
	if (!g_atlas->load(opts)) {
		snprintf(err, errlen, "Panorama: could not load the launcher fonts");
		return -1;
	}
	g_atlas->set_ui_scale(1.0F);

	g_view = std::make_unique<PanoramaView>();
	auto mem = std::make_unique<PanoramaMemoryResourceProvider>();
	for (auto &kv : g_files)
		if (kv.first.rfind("panorama/", 0) == 0)
			mem->add(kv.first, kv.second);
	g_view->resources().add_provider(std::move(mem));
	g_view->set_viewport(VW, VH);
	g_view->set_font_atlas(g_atlas.get());
	PanoramaViewLoadOptions lo;
	lo.enable_scripting = false; /* the launcher has no scripts; main.c drives it */
	if (!g_view->load("panorama/launcher.xml", lo)) {
		snprintf(err, errlen, "Panorama: could not load panorama/launcher.xml");
		return -1;
	}
	PanoramaNode *root = g_view->root();
	for (int i = 0; i < PANO_BUTTONS; i++) {
		g_buttons[i] = root->find_by_id(kButtonIds[i]);
		g_button_labels[i] = g_buttons[i] && !g_buttons[i]->children.empty() ? g_buttons[i]->children[0].get() : nullptr;
		if (!g_button_labels[i]) {
			snprintf(err, errlen, "Panorama: launcher.xml has no button #%s", kButtonIds[i]);
			return -1;
		}
	}
	g_min = root->find_by_id("Min");
	g_close = root->find_by_id("Close");
	g_clip = root->find_by_id("Clip");
	g_notes = root->find_by_id("Notes");
	g_status = root->find_by_id("Status");
	g_detail = root->find_by_id("Detail");
	g_build = root->find_by_id("Build");
	g_progress = root->find_by_id("Progress");
	g_glyph_nodes[0] = root->find_by_id("UpGlyph");
	g_glyph_nodes[1] = root->find_by_id("DownGlyph");
	g_glyph_nodes[2] = root->find_by_id("SelectGlyph");
	g_glyph_nodes[3] = root->find_by_id("QuitGlyph");
	if (file("panorama/art.bmp"))
		set_image(root->find_by_id("Art"), load_image("panorama/art.bmp"));
	apply_glyphs("keyboard");
	g_view->invalidate_style();
	return 0;
}

extern "C" void pano_draw(SDL_Renderer *r, const pano_model *m, float dt)
{
	if (!g_view)
		return;
	for (int i = 0; i < PANO_BUTTONS; i++) {
		set_text(g_button_labels[i], m->labels[i]);
		set_enabled(g_buttons[i], m->enabled[i] != 0);
		set_flag(g_buttons[i], g_buttons[i]->hovered, m->focus == i && m->enabled[i]);
		set_flag(g_buttons[i], g_buttons[i]->active, m->pressed == i && m->enabled[i]);
	}
	set_flag(g_min, g_min->hovered, m->control_hover == PANO_HIT_MIN);
	set_flag(g_close, g_close->hovered, m->control_hover == PANO_HIT_CLOSE);
	set_text(g_build, (std::string("current build: ") + (m->build ? m->build : "-")).c_str());
	set_text(g_notes, m->notes);
	set_text(g_status, m->status);
	set_class(g_status, "error", m->status_error != 0);
	set_class(g_progress, "hidden", !m->show_progress);
	set_text(g_detail, m->show_progress ? m->detail : "");
	if (g_progress) {
		/* ProgressBar fills #ProgressBarLeft from value between min and max */
		char value[32];
		snprintf(value, sizeof(value), "%.4f", std::clamp(m->progress, 0.0F, 1.0F));
		std::string &cur = g_progress->attributes["value"];
		if (cur != value) {
			cur = value;
			g_progress->mark_style_dirty();
			g_dirty = true;
		}
	}
	apply_glyphs(m->glyphs);
	if (g_dirty) {
		g_view->invalidate_style();
		g_dirty = false;
	}
	if (g_clip) {
		float y = std::clamp(m->notes_scroll, 0.0F, g_clip->max_scroll_y);
		if (g_clip->scroll_offset_y != y) {
			g_clip->scroll_offset_y = y;
			g_view->invalidate_layout();
		}
	}
	PanoramaTextureId before = g_backend.next;
	(void)g_view->update(dt);
	if (g_backend.next != before) {
		/* new text made the glyph atlas grow during this update: the draw
		   list was built before the new atlas texture existed, so build it
		   again rather than draw those glyphs as blank quads for a frame */
		g_view->invalidate_visual();
		(void)g_view->update(0.0F);
	}
	g_backend.draw(g_view->draw_list());
	(void)r;
}

extern "C" int pano_hit(float x, float y)
{
	if (!g_view)
		return PANO_HIT_NONE;
	for (int i = 0; i < PANO_BUTTONS; i++)
		if (inside(g_buttons[i], x, y))
			return i;
	if (inside(g_min, x, y))
		return PANO_HIT_MIN;
	if (inside(g_close, x, y))
		return PANO_HIT_CLOSE;
	if (inside(g_view->root(), x, y))
		return PANO_HIT_DRAG;
	return PANO_HIT_NONE;
}

extern "C" float pano_notes_max_scroll(void)
{
	return g_clip ? g_clip->max_scroll_y : 0.0F;
}

extern "C" void pano_shutdown(void)
{
	if (g_gdi_glyphs)
		SDL_Log("Arial: %u glyphs rasterized by Bulwark gdifont", g_gdi_glyphs);
	g_view.reset();
	g_atlas.reset();
	for (auto &kv : g_backend.textures)
		SDL_DestroyTexture(kv.second.t);
	g_backend.textures.clear();
	for (auto &kv : g_gdi_sizes)
		if (kv.second.font)
			gdifont_free(kv.second.font);
	g_gdi_sizes.clear();
	set_panorama_render_backend(nullptr);
}
