/* WebCore Settings sheet — port of the nuclide-lab MenuQC VGUI Options window
 * (src/menu-vgui/ui_options.qc + ui_options_multiplayer.qc).
 *
 * Tabs: Keyboard, Controller, Mouse, Audio, Video, Voice, Multiplayer (+ Advanced).
 * The Controller tab is a read-only diagram of the current gamepad binds
 * Art (diagram + button icons) comes from controller-art.js as data URLs:
 * the engine's page loader only serves text assets, so a plain <img src>
 * to a .png does not load in-engine (see CONTROLLER_ART.txt for the source).
 * Every edit is staged; only Apply / OK touch the engine, through the
 * webcore plugin's settings_* bridge (plugins/webcore/webcore_settings.inc):
 *   settings_get, settings_apply:<lines>, settings_video:keep|revert,
 *   settings_mic:1|0, settings_miclevel:<play>:<amp>,
 *   settings_capture:start|cancel|poll
 *   settings_sprays, settings_spraypic:<path>, settings_sprayimport:*,
 *   settings_spray:folder (spray logo list / preview / import;
 *   the chosen spray is applied with an  s<TAB>spray<TAB>logos/<file>  line)
 * Display-mode changes need confirmation within 15 s or the plugin reverts
 * them, even if vid_restart reloads this page (see FteSettings.resumeIfPending).
 *
 * Usage (host page):
 *   <link rel="stylesheet" href="../settings/settings.css">
 *   <script src="../settings/settings.js"></script>
 *   FteSettings.open({ onClose: fn, sound: fn(kind) });   // kind: nav|ok|back
 *
 * Opened outside the engine (no window.fte_query) it runs against an
 * in-memory demo backend so the layout can be previewed in a browser.
 */
(function () {
  "use strict";

  var KB = 0, MOUSE = 1, AUDIO = 2, VIDEO = 3, VOICE = 4, MULTI = 5, ADV = 6, PAD = 7;
  /* Tab order (page ids are stable; ADV is the Multiplayer sub-sheet). */
  var PAGES = [[KB, "Keyboard"], [PAD, "Controller"], [MOUSE, "Mouse"], [AUDIO, "Audio"],
    [VIDEO, "Video"], [VOICE, "Voice"], [MULTI, "Multiplayer"]];
  function pageIndex(page) {
    for (var i = 0; i < PAGES.length; i++) if (PAGES[i][0] === page) return i;
    return -1;
  }
  /* Folder this script was loaded from, for the controller art. */
  var BASE_URL = (function () {
    var cs = document.currentScript, src = cs && cs.src ? cs.src : "";
    return src ? src.replace(/[?#].*$/, "").replace(/[^\/]*$/, "") : "../settings/";
  })();
  var RESOLUTIONS = ["640x480", "800x600", "1024x768", "1280x720", "1280x800", "1280x960",
    "1280x1024", "1366x768", "1440x900", "1600x900", "1600x1200", "1680x1050", "1920x1080",
    "1920x1200", "2560x1440", "2560x1600", "3440x1440", "3840x2160"];
  var MODE_KEYS = { "$resolution": 1, "vid_fullscreen": 1, "vid_vsync": 1 };

  /* page, kind, key, title, extra */
  var DEFS = [
    [MOUSE, "check", "m_pitch", "Reverse mouse"],
    [PAD, "slider", "joyyawsensitivity", "Look sensitivity (horizontal)", { low: 0.1, high: 3, step: 0.05 }],
    [PAD, "slider", "joypitchsensitivity", "Look sensitivity (vertical)", { low: 0.1, high: 3, step: 0.05 }],
    [PAD, "check", "joyadvaxisu_scale", "Invert look (vertical)"],
    [PAD, "check", "joyadvaxisr_scale", "Invert look (horizontal)"],
    [MOUSE, "check", "m_filter", "Mouse filter"],
    [MOUSE, "check", "in_rawinput", "Raw mouse input"],
    [MOUSE, "slider", "sensitivity", "Mouse sensitivity", { low: 0.1, high: 20, step: 0.1 }],
    [MOUSE, "slider", "m_accel", "Mouse acceleration (0 = off)", { low: 0, high: 1, step: 0.01 }],

    [AUDIO, "slider", "volume", "Sound effects volume", { low: 0, high: 1, step: 0.01 }],
    [AUDIO, "slider", "bgmvolume", "Music volume", { low: 0, high: 1, step: 0.01 }],
    [AUDIO, "choice", "loadas8bit", "Sound quality", { choices: [["High (16-bit)", "0"], ["Low (8-bit)", "1"]] }],
    [AUDIO, "check", "s_al_use_reverb", "Environmental audio (OpenAL)"],

    [VIDEO, "choice", "$resolution", "Resolution", { choices: [] }],
    [VIDEO, "choice", "vid_fullscreen", "Display mode", { choices: [["Windowed", "0"], ["Fullscreen", "1"], ["Borderless desktop", "2"]] }],
    [VIDEO, "choice", "gl_texturemode", "Texture filtering", { choices: [["Nearest / pixel sharp", "GL_NEAREST"],
      ["Bilinear", "GL_LINEAR_MIPMAP_NEAREST"], ["Trilinear", "GL_LINEAR_MIPMAP_LINEAR"]] }],
    [VIDEO, "choice", "vid_vsync", "Vertical sync", { choices: [["Off", "0"], ["On", "1"], ["Adaptive", "-1"]] }],
    [VIDEO, "slider", "gamma", "Gamma", { low: 0.5, high: 2, step: 0.05 }],
    [VIDEO, "slider", "brightness", "Brightness", { low: 0, high: 0.5, step: 0.01 }],

    [VOICE, "slider", "cl_voip_play", "Receive volume (0 = muted)", { low: 0, high: 2, step: 0.05 }],
    [VOICE, "slider", "cl_voip_micamp", "Microphone gain", { low: 0, high: 4, step: 0.1 }],
    [VOICE, "slider", "cl_voip_ducking", "Game volume while others speak", { low: 0, high: 1, step: 0.05 }],
    [VOICE, "check", "cl_voip_noisefilter", "Reduce microphone noise"],
    [VOICE, "check", "cl_voip_autogain", "Automatic microphone gain"],

    [MULTI, "text", "name", "Player name", { maxlen: 63 }],
    [MULTI, "color", "topcolor", "Primary color", { low: 0, high: 255, step: 1 }],
    [MULTI, "color", "bottomcolor", "Secondary color", { low: 0, high: 255, step: 1 }],

    [ADV, "choice", "rate", "Network: Connection rate", { choices: [["Limited (30000)", "30000"],
      ["Broadband (50000)", "50000"], ["Fast (100000)", "100000"], ["LAN (250000)", "250000"]] }],
    [ADV, "slider", "crosshairsize", "HUD: Crosshair size", { low: 1, high: 32, step: 1 }]
  ];

  /* ── Bridge ─────────────────────────────────────────────────────────── */
  var demo = null;
  /* Inside the engine (fte: pages) never fall back to the demo data, even if
   * a query fails or the binding is briefly missing during a reload. */
  var IN_ENGINE = String(window.location.protocol).toLowerCase() === "fte:";
  function q(req) {
    if (typeof window.fte_query === "function") {
      try { return window.fte_query(req); } catch (e) { return null; }
    }
    return IN_ENGINE ? null : demoQuery(req);
  }
  /* The host rejects query strings over 4096 bytes. Large edits (e.g. "Use
   * defaults") are sent as settings_stage: chunks, then settings_apply:. */
  var MAX_QUERY = 3800;
  function qjson(req) {
    var raw = q(req);
    if (raw === null || raw === undefined || raw === "") return null;
    try { return JSON.parse(raw); } catch (e) { return null; }
  }

  /* ── State ──────────────────────────────────────────────────────────── */
  var S = {
    built: false, open: false, page: KB, opts: {},
    items: [], byKey: {},
    actions: [], defaults: [],
    binds: [], bindsOriginal: [],	/* [[KEY, cmd], ...] action binds only */
    padBinds: null,			/* { GP_KEY: raw command } or null (older plugin) */
    bindsAvailable: true,
    keyRow: -1, keyCol: 0, lastRowClick: -1, lastRowTime: 0,
    capture: null, captureTimer: 0,
    micTesting: false, micAvailable: false,
    videoPending: false, videoTimer: 0, closeAfterApply: false,
    defaultsConfirm: false, advanced: false, advancedSnapshot: null,
    popup: null, status: "", dragging: null,
    spray: null, sprayItem: null, sprayPics: {}, sprayImport: null, sprayTimer: 0
  };
  var el = {};

  function makeItems() {
    S.items = []; S.byKey = {};
    DEFS.forEach(function (d) {
      var it = { page: d[0], kind: d[1], key: d[2], title: d[3], value: "", original: "", supported: false };
      var x = d[4] || {};
      for (var k in x) if (Object.prototype.hasOwnProperty.call(x, k)) it[k] = x[k];
      if (it.choices) it.choices = it.choices.slice();
      S.items.push(it);
      S.byKey[it.key] = it;
    });
  }

  /* ── Value helpers ─────────────────────────────────────────────────── */
  function num(v) { var n = parseFloat(v); return isNaN(n) ? 0 : n; }
  function clamp(v, a, b) { return v < a ? a : (v > b ? b : v); }
  function fmt(v, step) {
    if (step >= 1) return String(Math.round(v));
    if (step >= 0.1) return v.toFixed(1);
    return v.toFixed(2);
  }
  function stepValue(it, v) {
    v = clamp(v, it.low, it.high);
    v = it.low + Math.round((v - it.low) / it.step) * it.step;
    v = clamp(v, it.low, it.high);
    return String(parseFloat(v.toFixed(4)));
  }
  function hueToRGB(hue) {
    var h = clamp(num(hue), 0, 255) * 360 / 255;
    if (h >= 360) h = 0;
    var c = 1, x = c * (1 - Math.abs((h / 60) % 2 - 1)), r = 0, g = 0, b = 0;
    if (h < 60) { r = c; g = x; } else if (h < 120) { r = x; g = c; } else if (h < 180) { g = c; b = x; }
    else if (h < 240) { g = x; b = c; } else if (h < 300) { r = x; b = c; } else { r = c; b = x; }
    return [Math.round(r * 255), Math.round(g * 255), Math.round(b * 255)];
  }
  function rgbHex(rgb) {
    return "#" + rgb.map(function (v) { return ("0" + clamp(Math.round(v), 0, 255).toString(16)).slice(-2); }).join("");
  }
  function colorToEngine(value) { return /^#[0-9a-f]{6}$/i.test(value) ? "0x" + value.slice(1) : value; }
  function colorFromEngine(value) {
    value = String(value || "0");
    return /^0x[0-9a-f]{6}$/i.test(value) ? "#" + value.slice(2).toLowerCase() : value;
  }
  function colorRGB(value) {
    if (!/^#[0-9a-f]{6}$/i.test(value)) return hueToRGB(value);
    var p = parseInt(value.slice(1), 16);
    return [(p >> 16) & 255, (p >> 8) & 255, p & 255];
  }
  function rgbHSV(rgb) {
    var r = rgb[0] / 255, g = rgb[1] / 255, b = rgb[2] / 255;
    var hi = Math.max(r, g, b), lo = Math.min(r, g, b), d = hi - lo, hue = 0;
    if (d) {
      if (hi === r) hue = (g - b) / d;
      else if (hi === g) hue = 2 + (b - r) / d;
      else hue = 4 + (r - g) / d;
    }
    return [(hue * 60 + 360) % 360, hi ? d / hi : 0, hi];
  }
  function hsvRGB(hsv) {
    var h = hsv[0] % 360, c = hsv[2] * hsv[1], x = c * (1 - Math.abs((h / 60) % 2 - 1)), m = hsv[2] - c;
    var rgb = h < 60 ? [c, x, 0] : h < 120 ? [x, c, 0] : h < 180 ? [0, c, x] :
      h < 240 ? [0, x, c] : h < 300 ? [x, 0, c] : [c, 0, x];
    return rgb.map(function (v) { return Math.round((v + m) * 255); });
  }
  /* "Invert" checkboxes flip the sign of a scale cvar; value = magnitude when first inverted. */
  var SIGN_CHECKS = { m_pitch: 0.022, joyadvaxisu_scale: 1, joyadvaxisr_scale: 1 };
  function isChecked(it) {
    return SIGN_CHECKS[it.key] ? num(it.value) < 0 : num(it.value) !== 0;
  }
  function addChoice(it, label, value) {
    for (var i = 0; i < it.choices.length; i++) if (it.choices[i][1] === value) return;
    it.choices.push([label, value]);
  }
  function choiceLabel(it) {
    for (var i = 0; i < it.choices.length; i++) if (it.choices[i][1] === it.value) return it.choices[i][0];
    return "Custom (" + it.value + ")";
  }

  function keyLabel(k) {
    if (!k) return "---";
    var m = { UPARROW: "Up arrow", DOWNARROW: "Down arrow", LEFTARROW: "Left arrow",
      RIGHTARROW: "Right arrow", APOSTROPHE: "'", SEMICOLON: ";", MWHEELUP: "Wheel up",
      MWHEELDOWN: "Wheel down", BACKSPACE: "Backspace", MOUSE1: "Mouse 1", MOUSE2: "Mouse 2",
      MOUSE3: "Mouse 3", MOUSE4: "Mouse 4", MOUSE5: "Mouse 5", SPACE: "Space", CTRL: "Ctrl",
      SHIFT: "Shift", ALT: "Alt", TAB: "Tab", ENTER: "Enter", CAPSLOCK: "Caps Lock" };
    return m[k] || k;
  }

  /* ── Snapshot ──────────────────────────────────────────────────────── */
  function loadSnapshot() {
    var snap = qjson("settings_get");
    if (!snap) { setStatus("Settings are unavailable in this build."); return false; }
    var cv = snap.cvars || {};
    S.items.forEach(function (it) {
      var v;
      if (it.key === "$resolution") {
        it.supported = cv.vid_width !== undefined && cv.vid_height !== undefined;
        var w = Math.round(num(cv.vid_width)), h = Math.round(num(cv.vid_height));
        v = (w > 0 && h > 0) ? (w + "x" + h) : "0x0";
        it.choices = [["Desktop (auto)", "0x0"]];
        RESOLUTIONS.forEach(function (r) { addChoice(it, r, r); });
        if (it.supported) addChoice(it, v, v);
      } else {
        it.supported = cv[it.key] !== undefined;
        v = it.supported ? String(cv[it.key]) : "";
        if (it.kind === "color") v = colorFromEngine(v);
      }
      it.value = it.original = it.supported ? v : "";
    });
    S.micAvailable = cv.cl_voip_test !== undefined && cv.cl_voip_micamp !== undefined;
    S.micTesting = !!snap.mic;
    S.actions = (snap.actions || []).map(function (a) { return { cmd: a[0], label: a[1] }; });
    S.defaults = (snap.defaults || []).slice();
    S.bindsAvailable = snap.bindsAvailable !== false;
    S.binds = (snap.binds || []).map(function (b) { return [b[0], b[1]]; });
    S.bindsOriginal = S.binds.map(function (b) { return [b[0], b[1]]; });
    S.padBinds = null;
    if (snap.padBinds) {
      S.padBinds = {};
      snap.padBinds.forEach(function (b) { S.padBinds[padCanon(b[0])] = b[1]; });
    }
    if (S.keyRow < 0 || S.keyRow >= S.actions.length || !S.actions[S.keyRow].cmd) {
      S.keyRow = 0;
      while (S.keyRow < S.actions.length - 1 && !S.actions[S.keyRow].cmd) S.keyRow++;
    }
    S.videoPending = !!(snap.video && snap.video.pending);
    loadSprays(false);
    return snap;
  }

  function bindMap(list) {
    var m = {};
    list.forEach(function (b) { m[b[0]] = b[1]; });
    return m;
  }
  function bindsDirty() {
    var a = bindMap(S.binds), b = bindMap(S.bindsOriginal), k;
    for (k in a) if (a[k] !== b[k]) return true;
    for (k in b) if (a[k] !== b[k]) return true;
    return false;
  }
  function dirty() {
    for (var i = 0; i < S.items.length; i++) {
      var it = S.items[i];
      if (it.supported && it.value !== it.original) return true;
    }
    if (sprayDirty()) return true;
    return bindsDirty();
  }
  function keysFor(cmd) {
    var out = [];
    S.binds.forEach(function (b) { if (b[1] === cmd) out.push(b[0]); });
    return out;
  }

  /* ── Sound ─────────────────────────────────────────────────────────── */
  function sound(kind) {
    if (S.opts.sound) { try { S.opts.sound(kind); } catch (e) {} }
  }

  /* ── DOM helpers ───────────────────────────────────────────────────── */
  function h(tag, cls, text) {
    var n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text !== undefined && text !== null) n.textContent = text;
    return n;
  }
  function button(text, cls, onClick) {
    var b = h("button", "fset-btn" + (cls ? " " + cls : ""), text);
    b.type = "button";
    b.addEventListener("click", function (e) {
      e.stopPropagation();
      if (b.disabled) return;
      onClick(e);
    });
    return b;
  }
  function setStatus(text) { S.status = text || ""; if (el.status) renderFooter(); }

  function build() {
    if (S.built) return;
    S.built = true;
    makeItems();
    var root = h("div", "fset is-hidden");
    root.id = "fte-settings";
    root.setAttribute("aria-hidden", "true");
    var backdrop = h("div", "fset__backdrop");
    var panel = h("div", "fset__panel");
    panel.setAttribute("role", "dialog");
    panel.setAttribute("aria-label", "Settings");
    var head = h("div", "fset__head");
    head.appendChild(h("span", "fset__title", "Settings"));
    var close = button("\u00d7", "fset-btn--icon", function () { cancel(); });
    close.setAttribute("aria-label", "Close");
    head.appendChild(close);
    var tabs = h("div", "fset__tabs");
    tabs.setAttribute("role", "tablist");
    el.tabs = PAGES.map(function (pg) {
      var t = h("button", "fset__tab", pg[1]);
      t.type = "button";
      t.setAttribute("role", "tab");
      t.addEventListener("click", function () { if (!blocked()) { setPage(pg[0]); sound("nav"); } });
      tabs.appendChild(t);
      return t;
    });
    var body = h("div", "fset__body");
    var foot = h("div", "fset__foot");
    el.status = h("div", "fset__status");
    el.ok = button("OK", "", function () { apply(true); });
    el.cancel = button("Cancel", "fset-btn--ghost", function () { cancel(); });
    el.apply = button("Apply", "", function () { apply(false); });
    foot.appendChild(el.status);
    foot.appendChild(el.ok);
    foot.appendChild(el.cancel);
    foot.appendChild(el.apply);
    var modal = h("div", "fset__modal is-hidden");
    panel.appendChild(head);
    panel.appendChild(tabs);
    panel.appendChild(body);
    panel.appendChild(foot);
    panel.appendChild(modal);
    root.appendChild(backdrop);
    root.appendChild(panel);
    document.body.appendChild(root);
    el.root = root; el.panel = panel; el.body = body; el.modal = modal;

    panel.addEventListener("mousedown", function (e) {
      if (S.popup && !isInside(e.target, S.popup.list)) closePopup();
    });
    document.addEventListener("mousemove", onDrag);
    document.addEventListener("mouseup", function () { S.dragging = null; });
    document.addEventListener("keydown", onKey, true);
  }

  function isInside(node, parent) {
    while (node) { if (node === parent) return true; node = node.parentNode; }
    return false;
  }
  function blocked() { return !!(S.capture || S.videoPending || S.defaultsConfirm || S.sprayImport); }

  /* ── Rendering ─────────────────────────────────────────────────────── */
  function render() {
    closePopup();
    el.tabs.forEach(function (t, i) {
      var on = PAGES[i][0] === S.page;
      t.classList.toggle("is-active", on);
      t.setAttribute("aria-selected", on ? "true" : "false");
    });
    var body = el.body;
    body.innerHTML = "";
    if (S.page === KB) renderKeys(body);
    else if (S.page === PAD) renderPad(body);
    else if (S.page === MULTI) renderMulti(body);
    else {
      var grid = h("div", "fset__grid");
      S.items.forEach(function (it) { if (it.page === S.page) grid.appendChild(renderItem(it)); });
      body.appendChild(grid);
      if (S.page === VIDEO) body.appendChild(h("p", "fset__note", "Display changes require confirmation. Borderless uses the desktop size."));
      if (S.page === AUDIO) body.appendChild(h("p", "fset__note", "Sound quality takes effect on newly loaded sounds."));
      if (S.page === VOICE) {
        var row = h("div", "fset__row");
        var mic = button(S.micTesting ? "Stop microphone test" : "Test microphone", "", toggleMic);
        mic.disabled = !S.micAvailable;
        row.appendChild(mic);
        row.appendChild(h("span", "fset__note fset__note--inline", "Local playback only. Set push-to-talk on the Keyboard tab."));
        body.appendChild(row);
      }
    }
    renderFooter();
    renderModal();
  }

  function renderFooter() {
    var d = dirty();
    el.apply.disabled = !d || S.videoPending;
    el.ok.disabled = S.videoPending;
    el.status.textContent = S.status || (d ? "Unsaved changes" : "Settings are up to date");
    el.status.classList.toggle("is-warn", !!S.status);
  }

  function changed() {
    S.status = "";
    renderFooter();
  }

  function renderItem(it) {
    var wrap = h("div", "fset-field fset-field--" + it.kind + (it.supported ? "" : " is-disabled"));
    var title = it.title + (it.supported ? "" : " (unavailable)");
    if (it.kind === "check") {
      var box = h("button", "fset-check" + (isChecked(it) ? " is-on" : ""));
      box.type = "button";
      box.disabled = !it.supported;
      box.setAttribute("role", "checkbox");
      box.setAttribute("aria-checked", isChecked(it) ? "true" : "false");
      box.appendChild(h("span", "fset-check__box"));
      box.appendChild(h("span", "fset-check__label", title));
      box.addEventListener("click", function () {
        if (!it.supported || blocked()) return;
        var old = num(it.value);
        if (SIGN_CHECKS[it.key]) it.value = String(old ? -old : -SIGN_CHECKS[it.key]);
        else it.value = old ? "0" : "1";
        box.classList.toggle("is-on", isChecked(it));
        box.setAttribute("aria-checked", isChecked(it) ? "true" : "false");
        sound("nav");
        changed();
      });
      wrap.appendChild(box);
      return wrap;
    }
    wrap.appendChild(h("label", "fset-field__label", title));
    if (it.kind === "slider" || it.kind === "color") wrap.appendChild(renderSlider(it));
    else if (it.kind === "choice") wrap.appendChild(renderChoice(it));
    else if (it.kind === "text") wrap.appendChild(renderText(it));
    return wrap;
  }

  function renderSlider(it) {
    var row = h("div", "fset-slider" + (it.kind === "color" ? " fset-slider--hue" : ""));
    var track = h("div", "fset-slider__track");
    var fill = h("div", "fset-slider__fill");
    var thumb = h("div", "fset-slider__thumb");
    var readout = h("span", "fset-slider__value");
    var swatch = it.kind === "color" ? h("span", "fset-swatch") : null;
    track.appendChild(fill);
    track.appendChild(thumb);
    row.appendChild(track);
    if (swatch) row.appendChild(swatch);
    row.appendChild(readout);
    function paint() {
      var v = it.supported ? num(it.value) : it.low;
      var r = clamp((v - it.low) / (it.high - it.low), 0, 1);
      fill.style.width = (r * 100) + "%";
      thumb.style.left = (r * 100) + "%";
      readout.textContent = it.supported ? fmt(v, it.step) : "--";
      if (swatch) {
        var rgb = hueToRGB(v);
        swatch.style.background = "rgb(" + rgb.join(",") + ")";
      }
    }
    function fromX(clientX) {
      var rect = track.getBoundingClientRect();
      var r = clamp((clientX - rect.left) / Math.max(1, rect.width), 0, 1);
      var v = stepValue(it, it.low + r * (it.high - it.low));
      if (v !== it.value) { it.value = v; paint(); changed(); previewMic(it); }
    }
    if (it.supported) {
      track.addEventListener("mousedown", function (e) {
        if (blocked()) return;
        S.dragging = fromX;
        fromX(e.clientX);
        e.preventDefault();
      });
      row.addEventListener("wheel", function (e) {
        if (blocked()) return;
        var v = stepValue(it, num(it.value) + (e.deltaY < 0 ? it.step : -it.step));
        if (v !== it.value) { it.value = v; paint(); changed(); previewMic(it); }
        e.preventDefault();
      });
    }
    paint();
    return row;
  }
  function onDrag(e) { if (S.dragging) S.dragging(e.clientX, e.clientY); }

  function renderChoice(it) {
    var b = h("button", "fset-choice");
    b.type = "button";
    b.disabled = !it.supported;
    b.appendChild(h("span", "fset-choice__text", it.supported ? choiceLabel(it) : "Not supported by this build"));
    b.appendChild(h("span", "fset-choice__arrow", "\u25be"));
    b.addEventListener("click", function (e) {
      e.stopPropagation();
      if (!it.supported || blocked()) return;
      if (S.popup && S.popup.item === it) { closePopup(); return; }
      openPopup(it, b);
    });
    b.addEventListener("wheel", function (e) {
      if (!it.supported || blocked() || !it.choices.length) return;
      var i = 0;
      for (var n = 0; n < it.choices.length; n++) if (it.choices[n][1] === it.value) i = n;
      i = clamp(i + (e.deltaY > 0 ? 1 : -1), 0, it.choices.length - 1);
      if (it.choices[i][1] !== it.value) {
        it.value = it.choices[i][1];
        b.firstChild.textContent = choiceLabel(it);
        if (it.onChange) it.onChange();
        changed();
      }
      e.preventDefault();
    });
    return b;
  }

  function openPopup(it, anchor) {
    closePopup();
    var list = h("div", "fset-popup");
    list.setAttribute("role", "listbox");
    it.choices.forEach(function (c) {
      var o = h("div", "fset-popup__item" + (c[1] === it.value ? " is-selected" : ""), c[0]);
      o.setAttribute("role", "option");
      o.addEventListener("mousedown", function (e) { e.stopPropagation(); });
      o.addEventListener("click", function (e) {
        e.stopPropagation();
        it.value = c[1];
        anchor.firstChild.textContent = choiceLabel(it);
        closePopup();
        if (it.onChange) it.onChange();
        sound("nav");
        changed();
      });
      list.appendChild(o);
    });
    var pr = el.panel.getBoundingClientRect(), ar = anchor.getBoundingClientRect();
    list.style.left = (ar.left - pr.left) + "px";
    list.style.minWidth = ar.width + "px";
    var below = pr.bottom - ar.bottom - 8;
    var above = ar.top - pr.top - 8;
    if (below >= 140 || below >= above) {
      list.style.top = (ar.bottom - pr.top) + "px";
      list.style.maxHeight = Math.max(60, below) + "px";
    } else {
      list.style.bottom = (pr.bottom - ar.top) + "px";
      list.style.maxHeight = Math.max(60, above) + "px";
    }
    el.panel.appendChild(list);
    S.popup = { item: it, list: list };
    var sel = list.querySelector(".is-selected");
    if (sel && sel.scrollIntoView) sel.scrollIntoView({ block: "nearest" });
  }
  function closePopup() {
    S.dragging = null;
    if (S.popup && S.popup.anchor) {
      S.popup.anchor.setAttribute("aria-expanded", "false");
      S.popup.anchor.focus();
    }
    if (S.popup && S.popup.list.parentNode) S.popup.list.parentNode.removeChild(S.popup.list);
    S.popup = null;
  }

  function renderText(it) {
    var input = h("input", "fset-text");
    input.type = "text";
    input.spellcheck = false;
    input.autocomplete = "off";
    input.maxLength = it.maxlen || 31;
    input.value = it.value;
    input.disabled = !it.supported;
    input.addEventListener("input", function () {
      /* Same restrictions the plugin enforces for userinfo names. */
      var clean = input.value.replace(/["\\;\u0000-\u001f\u007f]/g, "");
      if (clean !== input.value) input.value = clean;
      it.value = clean;
      changed();
    });
    input.addEventListener("keydown", function (e) {
      if (e.key === "Enter") { input.blur(); e.preventDefault(); }
      e.stopPropagation();
    });
    return input;
  }

  /* ── Keyboard tab ──────────────────────────────────────────────────── */
  function renderKeys(body) {
    if (!S.bindsAvailable) {
      body.appendChild(h("p", "fset__note", "Key binding is not supported by this build."));
      return;
    }
    var table = h("div", "fset-keys");
    var header = h("div", "fset-keys__row fset-keys__row--head");
    header.appendChild(h("span", "fset-keys__action", "Action"));
    header.appendChild(h("span", "fset-keys__key", "Key"));
    header.appendChild(h("span", "fset-keys__key", "Alternate"));
    table.appendChild(header);
    var list = h("div", "fset-keys__list");
    S.actions.forEach(function (a, row) {
      if (!a.cmd) {
        list.appendChild(h("div", "fset-keys__group", a.label));
        return;
      }
      var keys = keysFor(a.cmd);
      var r = h("div", "fset-keys__row" + (row === S.keyRow ? " is-selected" : ""));
      r.appendChild(h("span", "fset-keys__action", a.label));
      for (var col = 0; col < 2; col++) {
        var cell = h("span", "fset-keys__key" + (row === S.keyRow && col === S.keyCol ? " is-focus" : ""),
          keyLabel(keys[col]));
        (function (c) {
          cell.addEventListener("click", function (e) {
            e.stopPropagation();
            selectRow(row, c, r);
          });
        })(col);
        r.appendChild(cell);
      }
      r.addEventListener("click", function () { selectRow(row, S.keyCol, r); });
      list.appendChild(r);
    });
    table.appendChild(list);
    body.appendChild(table);
    el.keyList = list;
    var bar = h("div", "fset__row fset__row--keys");
    bar.appendChild(button("Edit key", "", function () { startCapture(); }));
    bar.appendChild(button("Clear key", "fset-btn--ghost", clearKey));
    bar.appendChild(h("span", "fset__spacer"));
    var def = button("Use defaults", "fset-btn--ghost", function () {
      S.defaultsConfirm = true; renderModal(); renderFooter();
    });
    def.disabled = !S.defaults.length;
    bar.appendChild(def);
    body.appendChild(bar);
    body.appendChild(h("p", "fset__note", "Double-click a key to change it. Mouse buttons and the wheel can be bound too."));
    var selected = list.querySelector(".is-selected");
    if (selected && selected.scrollIntoView) selected.scrollIntoView({ block: "nearest" });
  }

  function selectRow(row, col, rowEl) {
    if (blocked()) return;
    var now = Date.now();
    var same = S.lastRowClick === row && now - S.lastRowTime < 350;
    S.keyRow = row;
    S.keyCol = col;
    S.lastRowClick = row;
    S.lastRowTime = now;
    Array.prototype.forEach.call(el.keyList.querySelectorAll(".is-selected, .is-focus"), function (n) {
      n.classList.remove("is-selected"); n.classList.remove("is-focus");
    });
    rowEl.classList.add("is-selected");
    var cells = rowEl.querySelectorAll(".fset-keys__key");
    if (cells[col]) cells[col].classList.add("is-focus");
    if (same) startCapture();
  }

  function clearKey() {
    var a = S.actions[S.keyRow];
    if (!a || !a.cmd || blocked()) return;
    var key = keysFor(a.cmd)[S.keyCol];
    if (!key) return;
    setBind(key, "");
    render();
    changed();
  }

  function setBind(key, cmd) {
    S.binds = S.binds.filter(function (b) { return b[0] !== key; });
    if (cmd) S.binds.push([key, cmd]);
  }

  function startCapture() {
    var a = S.actions[S.keyRow];
    if (!a || !a.cmd || blocked()) return;
    stopMic();
    var r = qjson("settings_capture:start");
    if (!r || r.state !== "armed") { setStatus("Key capture is not available."); return; }
    S.capture = { row: S.keyRow, col: S.keyCol, cmd: a.cmd, label: a.label, started: Date.now() };
    sound("ok");
    renderModal();
    renderFooter();
    pollCapture();
  }
  function pollCapture() {
    window.clearTimeout(S.captureTimer);
    if (!S.capture) return;
    var r = qjson("settings_capture:poll");
    if (r && r.state === "done") {
      finishCapture(r);
      return;
    }
    if (!r || r.state === "idle") {	/* Esc pressed, timed out, or menu hidden */
      S.capture = null;
      renderModal(); renderFooter();
      return;
    }
    S.captureTimer = window.setTimeout(pollCapture, 50);
  }
  function cancelCapture() {
    if (!S.capture) return;
    q("settings_capture:cancel");
    S.capture = null;
    window.clearTimeout(S.captureTimer);
    renderModal(); renderFooter();
  }
  function finishCapture(r) {
    var c = S.capture;
    S.capture = null;
    if (r.reserved) {
      setStatus("The console key is reserved. Choose another key.");
    } else if (!r.valid) {
      setStatus(keyLabel(r.key) + " cannot be bound here.");
    } else {
      var prev = keysFor(c.cmd)[c.col];
      if (prev && prev !== r.key) setBind(prev, "");
      setBind(r.key, c.cmd);
      S.status = "Key binding changed. Apply saves it.";
      sound("ok");
    }
    render();
  }

  function useDefaults() {
    var cmds = {};
    S.actions.forEach(function (a) { if (a.cmd) cmds[a.cmd] = 1; });
    /* Preserve unrelated binds: only listed actions are reset. */
    S.binds = S.binds.filter(function (b) { return !cmds[b[1]]; });
    S.defaults.forEach(function (d) { setBind(d[0], d[1]); });
    S.defaultsConfirm = false;
    S.status = "Default bindings loaded into the list. Apply saves them.";
    render();
  }

  /* ── Controller tab ────────────────────────────────────────────────── */
  /* Engine key names (FTE keys.c) and the aliases configs may use. */
  var PAD_ALIASES = {
    GP_BACK: "GP_VIEW", GP_SELECT: "GP_VIEW", X360_BACK: "GP_VIEW",
    GP_START: "GP_MENU", GP_OPTIONS: "GP_MENU", X360_START: "GP_MENU",
    X360_A: "GP_A", X360_B: "GP_B", X360_X: "GP_X", X360_Y: "GP_Y",
    GP_CROSS: "GP_A", GP_CIRCLE: "GP_B", GP_SQUARE: "GP_X", GP_TRIANGLE: "GP_Y",
    X360_LEFT_SHOULDER: "GP_LSHOULDER", X360_RIGHT_SHOULDER: "GP_RSHOULDER",
    X360_LEFT_TRIGGER: "GP_LTRIGGER", X360_RIGHT_TRIGGER: "GP_RTRIGGER",
    X360_LEFT_THUMB: "GP_LTHUMB", X360_RIGHT_THUMB: "GP_RTHUMB",
    X360_DPAD_UP: "GP_DPAD_UP", X360_DPAD_DOWN: "GP_DPAD_DOWN",
    X360_DPAD_LEFT: "GP_DPAD_LEFT", X360_DPAD_RIGHT: "GP_DPAD_RIGHT"
  };
  function padCanon(name) { name = String(name || "").toUpperCase(); return PAD_ALIASES[name] || name; }
  /* What FTE runs for an unbound pad button (keys.c "defaultedbind"). */
  var PAD_FALLBACK = {
    GP_LSHOULDER: "+jump", GP_RSHOULDER: "+weaponwheel", GP_LTRIGGER: "+button3",
    GP_RTRIGGER: "+attack", GP_MENU: "togglemenu", GP_A: "impulse 10", GP_B: "+button4",
    GP_X: "+button5", GP_Y: "+button6", GP_VIEW: "+showscores", GP_DPAD_UP: "+forward",
    GP_DPAD_DOWN: "+back", GP_DPAD_LEFT: "+moveleft", GP_DPAD_RIGHT: "+moveright",
    GP_GUIDE: "togglemenu", GP_LTHUMB: "+movedown"
  };
  var PAD_CMD_NAMES = { togglemenu: "Menu", "+weaponwheel": "Weapon wheel", "impulse 10": "Next weapon",
    "+groove_cast": "Groove action" };

  /* Diagram geometry: a 660 × 340 stage; the art (1452 × 940) is drawn
   * 300 px wide at (180, 78). Anchors are in art pixels. */
  var PAD_W = 660, PAD_H = 340, PAD_ART = { x: 180, y: 78, w: 300, srcW: 1452, srcH: 940 };
  var PAD_ROWS = [
    /* side, y, badge, keys, anchor [x, y] in art px, fixed text */
    ["l", 30, "LT", ["GP_LTRIGGER"], [352, 72]],
    ["l", 64, "LB", ["GP_LSHOULDER"], [292, 168]],
    ["l", 114, "L", ["GP_LTHUMB"], [375, 432], "Move"],
    ["l", 168, "View", ["GP_VIEW"], [630, 411]],
    ["l", 212, "↑", ["GP_DPAD_UP"], [549, 615]],
    ["l", 236, "↓", ["GP_DPAD_DOWN"], null],
    ["l", 260, "←", ["GP_DPAD_LEFT"], null],
    ["l", 284, "→", ["GP_DPAD_RIGHT"], null],
    ["r", 30, "RT", ["GP_RTRIGGER"], [1102, 72]],
    ["r", 64, "RB", ["GP_RSHOULDER"], [1162, 168]],
    ["r", 104, "Y", ["GP_Y"], [1094, 318]],
    ["r", 136, "B", ["GP_B"], [1187, 402]],
    ["r", 168, "A", ["GP_A"], [1089, 494]],
    ["r", 200, "X", ["GP_X"], [996, 410]],
    ["r", 236, "Menu", ["GP_MENU"], [831, 411]],
    ["r", 272, "R", ["GP_RTHUMB"], [914, 630], "Look"]
  ];

  function padCommandLabel(cmd) {
    cmd = String(cmd || "").replace(/^\s+|\s+$/g, "");
    if (!cmd) return "";
    var i, a;
    for (i = 0; i < S.actions.length; i++) {
      a = S.actions[i];
      if (a.cmd && a.cmd === cmd) return a.label;
    }
    var parts = cmd.split(/\s+/), head = parts[0];
    for (i = 0; i < S.actions.length; i++) {
      a = S.actions[i];
      if (a.cmd && a.cmd === head) return a.label + (parts.length > 1 ? " " + parts.slice(1).join(" ") : "");
    }
    if (PAD_CMD_NAMES[cmd]) return PAD_CMD_NAMES[cmd];
    if (/^\+button\d+$/.test(cmd)) return "Unused (" + cmd + ")";
    return cmd;
  }
  /* -> { text, isDefault } for one engine key name. */
  function padBinding(key) {
    var cmd = null;
    if (S.padBinds) {
      if (Object.prototype.hasOwnProperty.call(S.padBinds, key)) cmd = S.padBinds[key];
    } else {
      S.binds.forEach(function (b) { if (padCanon(b[0]) === key) cmd = b[1]; });
    }
    if (cmd === "pad_unassigned") return { text: "Unassigned", isDefault: true };
    if (cmd) return { text: padCommandLabel(cmd), isDefault: false };
    if (PAD_FALLBACK[key]) return { text: padCommandLabel(PAD_FALLBACK[key]), isDefault: true };
    return { text: "Unbound", isDefault: true };
  }
  function padPoint(p) {
    var s = PAD_ART.w / PAD_ART.srcW;
    return [PAD_ART.x + p[0] * s, PAD_ART.y + p[1] * s];
  }
  /* Load controller-art.js once; re-render the tab when it arrives. */
  var padArtState = 0;	/* 0 = not requested, 1 = loading, 2 = ready, 3 = failed */
  function padArt() {
    if (window.FTE_SETTINGS_ART) { padArtState = 2; return window.FTE_SETTINGS_ART; }
    if (padArtState === 0) {
      padArtState = 1;
      var sc = document.createElement("script");
      sc.src = BASE_URL + "controller-art.js?v=1";
      sc.onload = function () {
        padArtState = window.FTE_SETTINGS_ART ? 2 : 3;
        if (S.open && S.page === PAD) render();
      };
      sc.onerror = function () { padArtState = 3; if (S.open && S.page === PAD) render(); };
      document.head.appendChild(sc);
    }
    return null;
  }

  function svgEl(tag, attrs) {
    var n = document.createElementNS("http://www.w3.org/2000/svg", tag);
    for (var k in attrs) if (Object.prototype.hasOwnProperty.call(attrs, k)) n.setAttribute(k, attrs[k]);
    return n;
  }

  function renderPad(body) {
    var wrap = h("div", "fset-pad");
    var stage = h("div", "fset-pad__stage");
    stage.style.width = PAD_W + "px";
    stage.style.height = PAD_H + "px";
    var ART = padArt();
    var art = h("img", "fset-pad__art");
    if (ART && ART.diagram) art.src = ART.diagram;
    art.alt = "";
    art.draggable = false;
    art.style.left = PAD_ART.x + "px";
    art.style.top = PAD_ART.y + "px";
    art.style.width = PAD_ART.w + "px";
    art.style.height = Math.round(PAD_ART.w * PAD_ART.srcH / PAD_ART.srcW) + "px";
    stage.appendChild(art);

    var svg = svgEl("svg", { "class": "fset-pad__lines", width: PAD_W, height: PAD_H,
      viewBox: "0 0 " + PAD_W + " " + PAD_H });
    var LABEL_W = 165, GAP = 6;
    var dpadMid = (212 + 284) / 2;
    PAD_ROWS.forEach(function (row) {
      var left = row[0] === "l", y = row[1];
      var b = padBinding(row[3][0]);
      var label = h("div", "fset-pad__label fset-pad__label--" + (left ? "l" : "r") + (b.isDefault ? " is-default" : ""));
      label.style.top = (y - 11) + "px";
      label.style.width = LABEL_W + "px";
      label.style.left = (left ? 0 : PAD_W - LABEL_W) + "px";
      var icon = ART && ART.icons ? ART.icons[row[3][0]] : null, badge;
      if (icon) {
        badge = h("img", "fset-pad__icon");
        badge.src = icon;
        badge.alt = row[2];
        badge.draggable = false;
      } else {
        badge = h("span", "fset-pad__badge" + (row[2].length > 2 ? " fset-pad__badge--wide" : ""), row[2]);
      }
      var text = h("span", "fset-pad__text");
      if (row[5]) {
        text.appendChild(h("span", "fset-pad__fixed", row[5]));
        text.appendChild(h("span", "fset-pad__click", "Click: " + b.text));
      } else {
        text.textContent = b.text;
      }
      label.title = b.isDefault ? "Not bound — engine default" : "";
      if (left) { label.appendChild(text); label.appendChild(badge); }
      else { label.appendChild(badge); label.appendChild(text); }
      stage.appendChild(label);

      if (!row[4]) return;
      var a = padPoint(row[4]);
      var sy = row[2] === "↑" ? dpadMid : y;
      var sx = left ? LABEL_W + GAP : PAD_W - LABEL_W - GAP;
      var ex = left ? Math.min(a[0] - 8, PAD_ART.x + 20) : Math.max(a[0] + 8, PAD_ART.x + PAD_ART.w - 20);
      svg.appendChild(svgEl("polyline", { "class": "fset-pad__line",
        points: sx + "," + sy + " " + ex + "," + sy + " " + a[0] + "," + a[1] }));
      svg.appendChild(svgEl("circle", { "class": "fset-pad__dot", cx: a[0], cy: a[1], r: 2.5 }));
    });
    /* D-pad group bracket */
    svg.appendChild(svgEl("polyline", { "class": "fset-pad__line",
      points: (LABEL_W + GAP - 4) + ",204 " + (LABEL_W + GAP) + ",204 " + (LABEL_W + GAP) + ",292 " + (LABEL_W + GAP - 4) + ",292" }));
    stage.appendChild(svg);
    wrap.appendChild(stage);
    body.appendChild(wrap);

    var padGrid = h("div", "fset__grid fset-pad__options");
    S.items.forEach(function (it) { if (it.page === PAD) padGrid.appendChild(renderItem(it)); });
    body.appendChild(padGrid);

    var notes = h("div", "fset-pad__notes");
    if (padArtState === 3) notes.appendChild(h("p", "fset__note fset-pad__warn", "Controller artwork could not be loaded (settings/controller-art.js)."));
    notes.appendChild(h("p", "fset__note", "Dimmed entries do nothing, or are unbound and use the engine’s built-in default."));
    body.appendChild(notes);

    /* Fit the fixed-size stage into narrow panels. */
    window.setTimeout(function () {
      var avail = wrap.clientWidth;
      if (avail > 0 && avail < PAD_W) {
        var k = avail / PAD_W;
        stage.style.transform = "scale(" + k + ")";
        wrap.style.height = Math.ceil(PAD_H * k) + "px";
      }
    }, 0);
  }

  /* ── Multiplayer tab ───────────────────────────────────────────────── */
  function renderMulti(body) {
    var grid = h("div", "fset__grid");
    grid.appendChild(renderItem(S.byKey.name));
    body.appendChild(grid);
    var preview = h("div", "fset-colors");
    preview.appendChild(h("span", "fset-field__label", "Player colors"));
    ["topcolor", "bottomcolor"].forEach(function (key) {
      var it = S.byKey[key], swatch = button("", "fset-colors__swatch", function () {
        if (!blocked()) openColorPicker(it, swatch);
      });
      swatch.disabled = !it.supported;
      swatch.title = it.title;
      swatch.setAttribute("aria-label", it.title);
      swatch.setAttribute("aria-haspopup", "dialog");
      swatch.setAttribute("aria-expanded", "false");
      swatch.style.background = rgbHex(colorRGB(it.value));
      preview.appendChild(swatch);
    });
    body.appendChild(preview);
    renderSpray(body);
    var row = h("div", "fset__row");
    row.appendChild(h("span", "fset__note fset__note--inline", "Apply saves your name, colors and spray."));
    row.appendChild(h("span", "fset__spacer"));
    row.appendChild(button("Advanced\u2026", "", openAdvanced));
    body.appendChild(row);
  }

  /* In-document picker: native color dialogs are unavailable in WebCore. */
  function openColorPicker(it, anchor) {
    closePopup();
    var hsv = rgbHSV(colorRGB(it.value));
    var popup = h("div", "fset-popup fset-color-picker");
    popup.setAttribute("role", "dialog");
    popup.setAttribute("aria-label", it.title);
    popup.appendChild(h("div", "fset-field__label", it.title));
    var square = h("div", "fset-color-picker__sv"), marker = h("span", "fset-color-picker__marker");
    square.appendChild(marker);
    popup.appendChild(square);
    var hue = h("div", "fset-color-picker__hue"), hueMarker = h("span", "fset-color-picker__hue-marker");
    hue.appendChild(hueMarker);
    popup.appendChild(hue);
    var fields = h("div", "fset-color-picker__fields"), inputs = [];
    ["Hue", "Saturation", "Value"].forEach(function (title, i) {
      var label = h("label", "", title), input = h("input", "fset-text");
      input.type = "number"; input.min = "0"; input.max = i ? "100" : "360"; input.step = "1";
      input.setAttribute("aria-label", title);
      input.addEventListener("input", function () {
        if (input.value === "" || !isFinite(Number(input.value))) return;
        hsv[i] = clamp(Number(input.value), 0, i ? 100 : 360) / (i ? 100 : 1);
        update(input);
      });
      input.addEventListener("blur", function () { paint(); });
      label.appendChild(input); fields.appendChild(label); inputs.push(input);
    });
    popup.appendChild(fields);
    var hexLabel = h("label", "fset-color-picker__hex", "Hex"), hex = h("input", "fset-text");
    hex.type = "text"; hex.maxLength = 7; hex.setAttribute("aria-label", "Hex color");
    hex.spellcheck = false;
    hex.addEventListener("input", function () {
      var value = hex.value.replace(/^#/, "");
      hex.setAttribute("aria-invalid", /^[0-9a-f]{6}$/i.test(value) ? "false" : "true");
      if (!/^[0-9a-f]{6}$/i.test(value)) return;
      hsv = rgbHSV(colorRGB("#" + value)); update(hex);
    });
    hex.addEventListener("blur", function () { paint(); });
    hexLabel.appendChild(hex); popup.appendChild(hexLabel);
    popup.appendChild(button("Done", "", closePopup));
    function paint(active) {
      var color = rgbHex(colorRGB(it.value));
      anchor.style.background = color;
      square.style.background = "linear-gradient(to top, #000, transparent), linear-gradient(to right, #fff, transparent), " + rgbHex(hsvRGB([hsv[0], 1, 1]));
      marker.style.left = (hsv[1] * 100) + "%"; marker.style.top = ((1 - hsv[2]) * 100) + "%";
      hueMarker.style.left = (hsv[0] / 360 * 100) + "%";
      inputs.forEach(function (input, i) { if (input !== active) input.value = Math.round(hsv[i] * (i ? 100 : 1)); });
      if (hex !== active) { hex.value = color; hex.setAttribute("aria-invalid", "false"); }
    }
    function update(active) { it.value = rgbHex(hsvRGB(hsv)); paint(active); changed(); }
    function drag(surface, isHue) {
      surface.addEventListener("mousedown", function (e) {
        if (e.button !== 0 || blocked()) return;
        var rect = surface.getBoundingClientRect();
        S.dragging = function (x, y) {
          var pos = clamp((x - rect.left) / Math.max(1, rect.width), 0, 1);
          if (isHue) hsv[0] = pos * 360;
          else { hsv[1] = pos; hsv[2] = 1 - clamp((y - rect.top) / Math.max(1, rect.height), 0, 1); }
          update();
        };
        S.dragging(e.clientX, e.clientY); e.preventDefault();
      });
    }
    drag(square, false); drag(hue, true);
    el.panel.appendChild(popup);
    S.popup = { item: it, list: popup, anchor: anchor };
    anchor.setAttribute("aria-expanded", "true");
    paint();
    var pr = el.panel.getBoundingClientRect(), ar = anchor.getBoundingClientRect();
    var width = popup.offsetWidth, height = popup.offsetHeight;
    var left = ar.left - pr.left, top = ar.bottom - pr.top + 6;
    if (top + height > pr.height - 8) {
      if (ar.top - pr.top >= height + 14) top = ar.top - pr.top - height - 6;
      else {
        /* Keep both swatches clickable when vertical room is limited. */
        var swatches = anchor.parentNode.getBoundingClientRect();
        var last = anchor.parentNode.lastChild.getBoundingClientRect();
        left = last.right - pr.left + 12;
        top = swatches.top - pr.top;
      }
    }
    popup.style.left = clamp(left, 8, Math.max(8, pr.width - width - 8)) + "px";
    popup.style.top = clamp(top, 8, Math.max(8, pr.height - height - 8)) + "px";
    inputs[0].focus();
  }

  function openAdvanced() {
    if (blocked()) return;
    S.advanced = true;
    S.advancedSnapshot = S.items.filter(function (it) { return it.page === ADV; })
      .map(function (it) { return [it, it.value]; });
    renderModal();
  }
  function closeAdvanced(keep) {
    if (!keep && S.advancedSnapshot)
      S.advancedSnapshot.forEach(function (p) { p[0].value = p[1]; });
    S.advanced = false;
    S.advancedSnapshot = null;
    closePopup();
    renderModal();
    renderFooter();
  }

  /* ── Spray logo (Multiplayer tab) ──────────────────────────────────── */
  /* Nuclide sprays (impulse 201) send the image in the "spray" userinfo blob.
   * The plugin lists logos/*, previews them as data URLs (a plain <img src>
   * to a game file does not load in-engine), imports new images through the
   * Windows Open dialog, and applies the choice with an "s" apply line. */
  var SPRAY_CMD = "impulse 201";
  var SPRAY_SIZES = [256, 192, 128, 96, 64];
  function sprayName(path) { return String(path || "").replace(/^logos\//, ""); }
  function kb(bytes) { return (bytes / 1024).toFixed(1) + " KB"; }
  function loadSprays(keepSelection) {
    var r = qjson("settings_sprays");
    var keep = keepSelection && S.sprayItem ? S.sprayItem.value : null;
    if (!r || !r.sprays) { S.spray = null; S.sprayItem = null; return; }
    S.spray = { list: r.sprays, limit: r.limit || 32768, canImport: !!r["import"], canFolder: !!r.folder };
    var cur = String(r.current || "");
    var it = { kind: "choice", key: "$spray", title: "Spray logo", supported: true,
      choices: [["None", ""]], value: cur, original: cur, onChange: function () { renderSprayPreview(); } };
    r.sprays.forEach(function (s) {
      addChoice(it, sprayName(s[0]) + "  —  " + kb(s[1]) + (sprayReady(s) ? "" : " (converted on Apply)"), s[0]);
    });
    if (cur) addChoice(it, sprayName(cur) + " (missing)", cur);
    if (keep !== null) { it.value = keep; if (keep) addChoice(it, sprayName(keep), keep); }
    S.sprayItem = it;
  }
  /* Sent as-is: a PNG (or TGA) under the limit. Anything else is converted to
   * a PNG by the plugin when applied (a new logos/<name>.png is written). */
  function sprayReady(entry) {
    return !!entry && entry[1] <= S.spray.limit && /\.(png|tga)$/i.test(entry[0]);
  }
  function sprayDirty() { return !!(S.sprayItem && S.sprayItem.value !== S.sprayItem.original); }
  function sprayPic(path) {
    if (!path) return "";
    if (!Object.prototype.hasOwnProperty.call(S.sprayPics, path)) {
      var r = qjson("settings_spraypic:" + path);
      S.sprayPics[path] = r && r.url ? r.url : "";
    }
    return S.sprayPics[path];
  }
  function sprayInfo(path) {
    if (!S.spray) return null;
    for (var i = 0; i < S.spray.list.length; i++) if (S.spray.list[i][0] === path) return S.spray.list[i];
    return null;
  }

  function renderSpray(body) {
    var sec = h("div", "fset-spray");
    el.sprayPreview = null;
    if (!S.sprayItem) {
      sec.appendChild(h("p", "fset__note", "Spray logos need the updated WebCore plugin (fteplug_webcore)."));
      body.appendChild(sec);
      return;
    }
    var pv = h("div", "fset-spray__preview");
    el.sprayPreview = pv;
    sec.appendChild(pv);
    var side = h("div", "fset-spray__side");
    var field = h("div", "fset-field fset-field--choice");
    field.appendChild(h("label", "fset-field__label", "Spray logo"));
    field.appendChild(renderChoice(S.sprayItem));
    side.appendChild(field);
    var btns = h("div", "fset__row");
    var imp = button("Import image…", "", startSprayImport);
    imp.disabled = !S.spray.canImport;
    btns.appendChild(imp);
    if (S.spray.canFolder) btns.appendChild(button("Open folder", "fset-btn--ghost", openSprayFolder));
    btns.appendChild(button("Refresh", "fset-btn--ghost", refreshSprays));
    side.appendChild(btns);
    var keys = keysFor(SPRAY_CMD), known = false;
    S.actions.forEach(function (a) { if (a.cmd === SPRAY_CMD) known = true; });
    el.sprayKey = h("p", "fset__note", keys.length
      ? "Spray key: " + keys.map(keyLabel).join(", ") + ". Change it on the Keyboard tab (“Spray logo”)."
      : (known ? "No key is bound. Set “Spray logo” on the Keyboard tab." : "Bind “impulse 201” to a key to spray."));
    side.appendChild(el.sprayKey);
    el.sprayInfo = h("p", "fset__note", "");
    side.appendChild(el.sprayInfo);
    sec.appendChild(side);
    body.appendChild(sec);
    renderSprayPreview();
  }

  function renderSprayPreview() {
    var pv = el.sprayPreview, it = S.sprayItem;
    if (!pv || !it) return;
    pv.innerHTML = "";
    var info = sprayInfo(it.value), limit = S.spray.limit;
    if (!it.value) {
      pv.appendChild(h("span", "fset-spray__empty", "No spray"));
    } else {
      var url = sprayPic(it.value);
      if (url) {
        var img = h("img", "fset-spray__img");
        img.alt = "";
        img.draggable = false;
        img.src = url;
        pv.appendChild(img);
      } else {
        pv.appendChild(h("span", "fset-spray__empty", "No preview"));
      }
    }
    if (el.sprayInfo) {
      var t = "Any PNG, JPEG, BMP, GIF or TIFF works: it is fitted into 256\u00d7256 and saved as a PNG under " + kb(limit) + ".";
      if (info && !sprayReady(info)) t = sprayName(info[0]) + " will be converted to a PNG spray (up to 256\u00d7256) when you apply.";
      el.sprayInfo.textContent = t;
      el.sprayInfo.classList.remove("fset-spray__warn");
    }
  }

  function refreshSprays() {
    if (blocked()) return;
    S.sprayPics = {};
    var orig = S.sprayItem ? S.sprayItem.original : null;
    loadSprays(true);
    if (S.sprayItem && orig !== null) S.sprayItem.original = orig;
    sound("nav");
    render();
  }
  function openSprayFolder() {
    if (blocked()) return;
    var r = qjson("settings_spray:folder");
    setStatus(r && r.ok ? "Opened the logos folder. Add images there, then press Refresh." : "Could not open the logos folder.");
  }

  function startSprayImport() {
    if (blocked() || !S.spray || !S.spray.canImport) return;
    stopMic();
    var r = qjson("settings_sprayimport:start");
    if (!r) { setStatus("Importing is not available."); return; }
    if (r.state === "error") { setStatus(r.error || "Importing is not available."); return; }
    S.sprayImport = { phase: "dialog" };
    sound("ok");
    renderModal();
    renderFooter();
    pollSprayImport();
  }
  function pollSprayImport() {
    window.clearTimeout(S.sprayTimer);
    if (!S.sprayImport || S.sprayImport.phase !== "dialog") return;
    var r = qjson("settings_sprayimport:poll");
    if (!r || r.state === "open") { S.sprayTimer = window.setTimeout(pollSprayImport, 200); return; }
    if (r.state === "picked") { convertSpray(r); return; }
    endSprayImport(r.state === "error" ? (r.error || "The image could not be imported.") : "");
  }
  function stopSprayImport() {
    window.clearTimeout(S.sprayTimer);
    if (S.sprayImport) q("settings_sprayimport:cancel");
    S.sprayImport = null;
  }
  function cancelSprayImport() {
    stopSprayImport();
    sound("back");
    renderModal();
    renderFooter();
  }
  function endSprayImport(message) {
    window.clearTimeout(S.sprayTimer);
    S.sprayImport = null;
    if (message) S.status = message;
    render();
  }

  /* Decode the picked file with the page's image decoders (PNG, JPEG, GIF,
   * WebP, BMP...), fit it on a transparent square and re-encode as PNG,
   * shrinking until it is under the userinfo limit. Falls back to saving the
   * original file when it cannot be decoded here but already fits. */
  function convertSpray(pick) {
    S.sprayImport.phase = "convert";
    renderModal();
    /* The plugin already converted it (Windows Imaging Component). */
    if (pick.converted || pick.fits) { saveSpray(pick, null); return; }
    var src = qjson("settings_sprayimport:source");
    if (!src || !src.url) { saveSpray(pick, null); return; }
    var img = document.createElement("img"), done = false;
    img.style.cssText = "position:absolute;left:-4000px;top:0;visibility:hidden;";
    document.body.appendChild(img);	/* detached images may never decode in WebCore */
    function finish(ok) {
      if (done) return;
      done = true;
      window.clearTimeout(timer);
      var b64 = ok ? encodeSpray(img, S.spray.limit) : null;
      if (img.parentNode) img.parentNode.removeChild(img);
      saveSpray(pick, b64);
    }
    var timer = window.setTimeout(function () { finish(false); }, 5000);
    img.onload = function () { finish(true); };
    img.onerror = function () { finish(false); };
    img.src = src.url;
  }
  /* Opaque art (no transparent pixels, close to square) may also be saved as
   * JPEG: at 256x256 a photo-like PNG rarely fits, a JPEG usually does. */
  function sprayOpaque(img, w, hgt) {
    if (Math.abs(w - hgt) > Math.max(w, hgt) * 0.1) return false;	/* letterboxing adds transparency */
    try {
      var c = document.createElement("canvas");
      c.width = 32; c.height = 32;
      var ctx = c.getContext("2d");
      ctx.drawImage(img, 0, 0, 32, 32);
      var d = ctx.getImageData(0, 0, 32, 32).data;
      for (var i = 3; i < d.length; i += 4) if (d[i] < 250) return false;
      return true;
    } catch (e) {
      return false;
    }
  }
  function b64Bytes(b64) { return Math.floor(b64.length * 3 / 4) - (/==$/.test(b64) ? 2 : /=$/.test(b64) ? 1 : 0); }
  function encodeSpray(img, limit) {
    var w = img.naturalWidth || img.width, hgt = img.naturalHeight || img.height;
    if (!(w > 0 && hgt > 0)) return null;
    var opaque = sprayOpaque(img, w, hgt);
    for (var i = 0; i < SPRAY_SIZES.length; i++) {
      var size = SPRAY_SIZES[i];
      try {
        var c = document.createElement("canvas");
        c.width = size; c.height = size;
        var ctx = c.getContext("2d");
        if (!ctx) return null;
        ctx.clearRect(0, 0, size, size);
        var k = Math.min(size / w, size / hgt);	/* contain; small art is scaled up */
        var dw = Math.max(1, Math.round(w * k)), dh = Math.max(1, Math.round(hgt * k));
        ctx.imageSmoothingEnabled = true;
        ctx.drawImage(img, Math.floor((size - dw) / 2), Math.floor((size - dh) / 2), dw, dh);
        var kinds = [["image/png", undefined]];
        if (opaque) kinds.push(["image/jpeg", 0.92], ["image/jpeg", 0.85], ["image/jpeg", 0.75]);
        for (var n = 0; n < kinds.length; n++) {
          var url = c.toDataURL(kinds[n][0], kinds[n][1]), head = "data:" + kinds[n][0] + ";base64,";
          if (!url || url.indexOf(head) !== 0) {
            if (n === 0) return null;	/* no PNG encoder: give up, save as-is */
            break;	/* no JPEG encoder: try a smaller PNG */
          }
          var b64 = url.slice(head.length);
          if (b64Bytes(b64) <= limit) return b64;
        }
      } catch (e) {
        return null;
      }
    }
    return null;
  }
  function saveSpray(pick, b64) {
    var r;
    S.sprayImport.phase = "save";
    renderModal();
    q("settings_sprayimport:reset");
    if (b64) {
      var CH = 3500;
      for (var i = 0; i < b64.length; i += CH) {
        r = qjson("settings_sprayimport:chunk:" + b64.slice(i, i + CH));
        if (!r || !r.ok) { endSprayImport("The image could not be sent to the game."); return; }
      }
    } else if (!pick.fits) {
      q("settings_sprayimport:cancel");
      endSprayImport("That image could not be converted.");
      return;
    }
    r = qjson("settings_sprayimport:save:" + (pick.name || "spray"));
    if (!r || !r.ok) {
      q("settings_sprayimport:cancel");
      endSprayImport((r && r.error) || "The spray could not be saved.");
      return;
    }
    S.sprayPics = {};
    var orig = S.sprayItem ? S.sprayItem.original : "";
    loadSprays(false);
    if (S.sprayItem) {
      S.sprayItem.original = orig;
      S.sprayItem.value = r.path;
    }
    sound("ok");
    endSprayImport("Imported " + sprayName(r.path) + " (" + kb(r.size || 0) + "). Apply to use it.");
  }

  /* ── Modals (capture, defaults, video confirm, advanced) ───────────── */
  function renderModal() {
    var m = el.modal;
    m.innerHTML = "";
    var box = h("div", "fset__dialog");
    var show = true;
    if (S.videoPending) {
      box.appendChild(h("div", "fset__dialog-title", "Keep these display settings?"));
      el.countdown = h("p", "fset__dialog-text", "");
      box.appendChild(el.countdown);
      var r1 = h("div", "fset__row fset__row--end");
      r1.appendChild(button("Keep settings", "", keepVideo));
      r1.appendChild(button("Revert", "fset-btn--ghost", revertVideo));
      box.appendChild(r1);
      updateCountdown(S.videoSeconds);
    } else if (S.capture) {
      box.appendChild(h("div", "fset__dialog-title", "Press a key or button"));
      box.appendChild(h("p", "fset__dialog-text", "for \u201c" + S.capture.label + "\u201d. Press Esc or wait 8 seconds to cancel."));
    } else if (S.defaultsConfirm) {
      box.appendChild(h("div", "fset__dialog-title", "Restore default key bindings?"));
      box.appendChild(h("p", "fset__dialog-text", "This edits the key list. Apply saves it; Cancel still discards it."));
      var r2 = h("div", "fset__row fset__row--end");
      r2.appendChild(button("Use defaults", "", useDefaults));
      r2.appendChild(button("Cancel", "fset-btn--ghost", function () {
        S.defaultsConfirm = false; renderModal(); renderFooter();
      }));
      box.appendChild(r2);
    } else if (S.sprayImport) {
      var ph = S.sprayImport.phase;
      box.appendChild(h("div", "fset__dialog-title", ph === "dialog" ? "Import spray image" : "Preparing spray\u2026"));
      box.appendChild(h("p", "fset__dialog-text", ph === "dialog"
        ? "Choose a PNG, JPEG, GIF, WebP, BMP or TGA image in the file dialog. It is converted to a PNG of up to 256\u00d7256 and saved to logos/."
        : "Converting and saving the image."));
      if (ph === "dialog") {
        var r4 = h("div", "fset__row fset__row--end");
        r4.appendChild(button("Cancel", "fset-btn--ghost", cancelSprayImport));
        box.appendChild(r4);
      }
    } else if (S.advanced) {
      box.classList.add("fset__dialog--wide");
      box.appendChild(h("div", "fset__dialog-title", "Advanced multiplayer options"));
      var grid = h("div", "fset__grid");
      S.items.forEach(function (it) { if (it.page === ADV) grid.appendChild(renderItem(it)); });
      box.appendChild(grid);
      var r3 = h("div", "fset__row fset__row--end");
      r3.appendChild(button("OK", "", function () { closeAdvanced(true); }));
      r3.appendChild(button("Cancel", "fset-btn--ghost", function () { closeAdvanced(false); }));
      box.appendChild(r3);
    } else show = false;
    if (show) m.appendChild(box);
    m.classList.toggle("is-hidden", !show);
  }

  /* ── Mic test ──────────────────────────────────────────────────────── */
  function toggleMic() {
    if (S.micTesting) { stopMic(); render(); return; }
    var r = qjson("settings_mic:1");
    if (!r || !r.mic) { setStatus("Microphone test is not available."); return; }
    S.micTesting = true;
    previewMic(null);
    render();
  }
  function previewMic(it) {
    if (!S.micTesting) return;
    if (it && it.key !== "cl_voip_play" && it.key !== "cl_voip_micamp") return;
    var play = S.byKey.cl_voip_play, amp = S.byKey.cl_voip_micamp;
    if (play.supported && amp.supported) q("settings_miclevel:" + play.value + ":" + amp.value);
  }
  function stopMic() {
    if (!S.micTesting) return;
    q("settings_mic:0");
    S.micTesting = false;
  }

  /* ── Apply / OK / Cancel ───────────────────────────────────────────── */
  function buildPayload() {
    var lines = [];
    S.items.forEach(function (it) {
      if (!it.supported || it.value === it.original) return;
      if (it.key === "$resolution") {
        var p = it.value.split("x");
        lines.push("c\tvid_width\t" + p[0]);
        lines.push("c\tvid_height\t" + p[1]);
      } else if (it.kind === "color") {
        lines.push("c\t" + it.key + "\t" + colorToEngine(it.value));
      } else {
        lines.push("c\t" + it.key + "\t" + it.value);
      }
    });
    if (sprayDirty()) lines.push("s\tspray\t" + S.sprayItem.value);
    var now = bindMap(S.binds), was = bindMap(S.bindsOriginal), k;
    for (k in was) if (now[k] === undefined) lines.push("b\t" + k + "\t");
    for (k in now) if (now[k] !== was[k]) lines.push("b\t" + k + "\t" + now[k]);
    return lines.join("\n");
  }

  function apply(closeAfter) {
    if (blocked()) return;
    closePopup();
    stopMic();
    if (!dirty()) {
      if (closeAfter) close(true);
      return;
    }
    var name = S.byKey.name;
    if (name.supported && !String(name.value).trim()) {
      setPage(MULTI);
      setStatus("Player name is required.");
      return;
    }
    var r = sendApply(buildPayload());
    if (!r) { setStatus("These settings could not be applied."); return; }
    if (!r.ok) { setStatus(r.error || "These settings could not be applied."); return; }
    sound("ok");
    if (r.video) {
      S.closeAfterApply = closeAfter;
      beginVideoConfirm(r.seconds || 15);
      return;
    }
    /* r.spray: the path really applied (a converted copy may have been made). */
    var requestedSpray = S.sprayItem ? S.sprayItem.value : null;
    var appliedSpray = r.spray !== undefined ? r.spray : requestedSpray;
    if (r.spray !== undefined) S.sprayPics = {};
    loadSnapshot();
    if (appliedSpray !== null && S.sprayItem) {
      if (appliedSpray) addChoice(S.sprayItem, sprayName(appliedSpray), appliedSpray);
      S.sprayItem.value = S.sprayItem.original = appliedSpray;
    }
    S.status = appliedSpray && requestedSpray && appliedSpray !== requestedSpray
      ? "Settings saved. " + sprayName(requestedSpray) + " was converted to " + sprayName(appliedSpray) + "."
      : "Settings saved.";
    render();
    if (closeAfter) close(true);
  }

  function sendApply(payload) {
    var lines = payload ? payload.split("\n") : [];
    var chunk = "", i;
    if (("settings_apply:" + payload).length <= MAX_QUERY)
      return qjson("settings_apply:" + payload);
    q("settings_stage:reset");
    for (i = 0; i < lines.length; i++) {
      if (chunk && ("settings_stage:" + chunk + "\n" + lines[i]).length > MAX_QUERY) {
        var st = qjson("settings_stage:" + chunk);
        if (!st || !st.ok) { q("settings_stage:reset"); return st; }
        chunk = "";
      }
      chunk = chunk ? chunk + "\n" + lines[i] : lines[i];
    }
    return qjson("settings_apply:" + chunk);
  }

  /* The countdown is owned by the plugin. The page only mirrors it and must
   * survive dropped queries and repaint gaps around vid_restart: a failed
   * poll never ends the dialog; only a real "not pending" answer (or a long
   * silence past the local deadline) does. */
  function beginVideoConfirm(seconds) {
    S.videoPending = true;
    S.videoSeconds = seconds;
    S.videoDeadline = Date.now() + seconds * 1000;
    S.videoMisses = 0;
    S.page = VIDEO;
    render();
    pollVideo();
  }
  function updateCountdown(sec) {
    if (el.countdown) { var n = Math.max(0, sec | 0); el.countdown.textContent = "Reverting automatically in " + n + (n === 1 ? " second." : " seconds."); }
  }
  function pollVideo() {
    window.clearTimeout(S.videoTimer);
    var snap = qjson("settings_get");
    if (snap && snap.video && snap.video.pending) {
      S.videoSeconds = snap.video.seconds;
      S.videoDeadline = Date.now() + S.videoSeconds * 1000;
      S.videoMisses = 0;
      ensureVisible();
      updateCountdown(S.videoSeconds);
      S.videoTimer = window.setTimeout(pollVideo, 250);
      return;
    }
    if (!snap || !snap.video) {
      /* Query dropped (reload/vid_restart in progress): keep waiting. */
      S.videoMisses = (S.videoMisses || 0) + 1;
      updateCountdown(Math.ceil((S.videoDeadline - Date.now()) / 1000));
      if (Date.now() < S.videoDeadline + 5000) {
        S.videoTimer = window.setTimeout(pollVideo, 250);
        return;
      }
    }
    /* Timed out: the plugin already restored the previous mode. */
    S.videoPending = false;
    loadSnapshot();
    S.closeAfterApply = false;
    S.status = "Previous display settings restored.";
    render();
  }
  function keepVideo() {
    window.clearTimeout(S.videoTimer);
    q("settings_video:keep");
    S.videoPending = false;
    loadSnapshot();
    S.status = "Settings saved.";
    sound("ok");
    render();
    if (S.closeAfterApply) close(true);
    S.closeAfterApply = false;
  }
  function revertVideo() {
    window.clearTimeout(S.videoTimer);
    q("settings_video:revert");
    S.videoPending = false;
    S.closeAfterApply = false;
    loadSnapshot();
    S.status = "Previous display settings restored.";
    sound("back");
    render();
  }

  function cancel() {
    if (S.capture) { cancelCapture(); return; }
    if (S.defaultsConfirm) { S.defaultsConfirm = false; renderModal(); renderFooter(); return; }
    if (S.sprayImport) { cancelSprayImport(); return; }
    if (S.advanced) { closeAdvanced(false); return; }
    if (S.popup) { closePopup(); return; }
    if (S.videoPending) { revertVideo(); return; }
    close(false);
  }

  /* Re-assert the sheet's visible state and force a full repaint. */
  function ensureVisible() {
    if (!S.open || !el.root) return;
    if (el.root.classList.contains("is-hidden")) el.root.classList.remove("is-hidden");
    el.root.setAttribute("aria-hidden", "false");
  }

  function close(applied) {
    stopMic();
    stopSprayImport();
    cancelCapture();
    closePopup();
    S.open = false;
    S.advanced = false;
    S.defaultsConfirm = false;
    el.root.classList.add("is-hidden");
    el.root.setAttribute("aria-hidden", "true");
    if (!applied) sound("back");
    var cb = S.opts.onClose;
    S.opts = {};
    if (cb) window.setTimeout(function () { cb(!!applied); }, 0);
  }

  function setPage(page) {
    if (S.advanced) closeAdvanced(false);
    stopMic();
    cancelCapture();
    S.page = pageIndex(page) >= 0 ? page : KB;
    S.status = "";
    render();
  }

  function onKey(e) {
    if (!S.open) return;
    var key = e.key;
    if (key === "Escape") { cancel(); e.preventDefault(); e.stopPropagation(); return; }
    if (e.target && e.target.tagName === "INPUT") return;
    if (blocked() || S.advanced) { e.stopPropagation(); return; }
    if (S.page === KB && (key === "ArrowUp" || key === "ArrowDown")) {
      var dir = key === "ArrowUp" ? -1 : 1, row = S.keyRow;
      do { row += dir; } while (row >= 0 && row < S.actions.length && !S.actions[row].cmd);
      if (row >= 0 && row < S.actions.length) { S.keyRow = row; render(); sound("nav"); }
      e.preventDefault();
    } else if (S.page === KB && (key === "ArrowLeft" || key === "ArrowRight")) {
      S.keyCol = key === "ArrowLeft" ? 0 : 1; render(); e.preventDefault();
    } else if (S.page === KB && key === "Enter") {
      startCapture(); e.preventDefault();
    } else if (S.page === KB && (key === "Delete" || key === "Backspace")) {
      clearKey(); e.preventDefault();
    } else if (key === "PageUp" || key === "PageDown" || (e.ctrlKey && key === "Tab")) {
      var at = Math.max(0, pageIndex(S.page));
      setPage(PAGES[(at + (key === "PageUp" || e.shiftKey ? PAGES.length - 1 : 1)) % PAGES.length][0]);
      sound("nav");
      e.preventDefault();
    }
    /* Host menus must not react while the sheet is up. */
    e.stopPropagation();
  }

  /* ── Public API ────────────────────────────────────────────────────── */
  function open(opts) {
    build();
    S.opts = opts || {};
    if (S.open) {
      /* Already open (e.g. auto-resumed): just make sure it is shown. */
      ensureVisible();
      render();
      return true;
    }
    S.status = "";
    S.page = S.opts.page !== undefined ? S.opts.page : KB;
    var snap = loadSnapshot();
    S.open = true;
    el.root.classList.remove("is-hidden");
    el.root.setAttribute("aria-hidden", "false");
    render();
    if (snap && snap.video && snap.video.pending) {
      S.page = VIDEO;
      S.closeAfterApply = false;
      beginVideoConfirm(snap.video.seconds);
    }
    return true;
  }
  /* After vid_restart the menu page may be recreated: reopen the countdown.
   * Queries can fail for a moment while the engine restarts its renderer, so
   * keep checking for a few seconds instead of trusting a single answer. */
  var resumeTimer = 0;
  function resumeIfPending(opts) {
    var tries = 0;
    window.clearTimeout(resumeTimer);
    function check() {
      if (S.open) return;
      var snap = qjson("settings_get");
      if (snap && snap.video && snap.video.pending) {
        var o = opts || {};
        o.page = VIDEO;
        open(o);
        return;
      }
      if (!snap && ++tries < 20) resumeTimer = window.setTimeout(check, 250);
    }
    check();
    return S.open;
  }

  window.FteSettings = {
    open: open,
    close: function () { if (S.open) close(false); },
    isOpen: function () { return S.open; },
    resumeIfPending: resumeIfPending
  };

  /* ── Demo backend (browser preview only) ───────────────────────────── */
  function demoQuery(req) {
    if (!demo) {
      demo = {
        cvars: { m_pitch: "0.022", m_filter: "0", in_rawinput: "1", joystick: "0", sensitivity: "3",
          joyyawsensitivity: "1", joypitchsensitivity: "0.5", joyadvaxisr_scale: "1", joyadvaxisu_scale: "1",
          m_accel: "0", volume: "0.7", bgmvolume: "0.5", loadas8bit: "0", vid_width: "1280",
          vid_height: "720", vid_fullscreen: "0", vid_vsync: "1", gl_texturemode: "GL_LINEAR_MIPMAP_LINEAR",
          gamma: "1", brightness: "0", cl_voip_play: "1", cl_voip_micamp: "2", cl_voip_ducking: "0.5",
          cl_voip_noisefilter: "1", cl_voip_autogain: "0", cl_voip_test: "0", name: "Player",
          topcolor: "0xff2b00", bottomcolor: "0x00a7ff", rate: "50000", crosshairsize: "8" },
        binds: [["W", "+forward"], ["S", "+back"], ["A", "+moveleft"], ["D", "+moveright"],
          ["SPACE", "+jump"], ["CTRL", "+duck"], ["MOUSE1", "+attack"], ["MOUSE2", "+attack2"], ["TAB", "+showscores"]],
        actions: [["", "MOVEMENT"], ["+forward", "Move forward"], ["+back", "Move back"],
          ["+moveleft", "Strafe Left"], ["+moveright", "Strafe Right"], ["+jump", "Jump"], ["+duck", "Duck"],
          ["+use", "Interact/Use"], ["", "COMBAT"], ["+attack", "Primary attack"], ["+attack2", "Secondary attack"],
          ["+reload", "Reload weapon"], ["+showscores", "Display Scores"], ["messagemode", "Chat message"], ["impulse 201", "Spray logo"]],
        defaults: [["W", "+forward"], ["S", "+back"], ["A", "+moveleft"], ["D", "+moveright"],
          ["SPACE", "+jump"], ["CTRL", "+duck"], ["F", "+use"], ["MOUSE1", "+attack"], ["TAB", "+showscores"], ["T", "messagemode"]],
        video: 0, old: null, capture: 0, key: "", mic: false
      };
      document.addEventListener("keydown", function (e) {
        if (demo.capture !== 1) return;
        var k = e.key === "Escape" ? null : (e.key === " " ? "SPACE" : e.key.length === 1 ? e.key.toUpperCase() :
          e.key === "Control" ? "CTRL" : e.key.toUpperCase());
        demo.capture = k ? 2 : 0; demo.key = k || "";
        e.preventDefault(); e.stopPropagation();
      }, true);
      document.addEventListener("mousedown", function (e) {
        if (demo.capture !== 1) return;
        demo.capture = 2; demo.key = "MOUSE" + (e.button + 1);
        e.preventDefault(); e.stopPropagation();
      }, true);
    }
    var d = demo, now = Date.now() / 1000;
    if (d.video && now >= d.video) {
      for (var k in d.old) d.cvars[k] = d.old[k];
      d.video = 0;
    }
    if (req === "settings_get") {
      return JSON.stringify({ cvars: d.cvars, binds: d.binds, actions: d.actions, defaults: d.defaults,
        padBinds: [["GP_A", "+jump"], ["GP_RTRIGGER", "+attack"], ["GP_LTRIGGER", "+hero_tool"],
          ["GP_X", "+use"], ["GP_Y", "hero_action 1"], ["GP_LTHUMB", "+sprint"]],
        video: { pending: !!d.video, seconds: d.video ? Math.ceil(d.video - now) : 0 }, mic: d.mic, bindsAvailable: true });
    }
    if (req === "settings_stage:reset") { d.stage = ""; return "{\"ok\":true}"; }
    if (req.indexOf("settings_stage:") === 0) {
      d.stage = (d.stage ? d.stage + "\n" : "") + req.slice(15);
      return "{\"ok\":true}";
    }
    if (req.indexOf("settings_apply:") === 0) {
      if (d.video) return JSON.stringify({ ok: false, error: "Confirm or revert the display change first." });
      var video = false, all = (d.stage ? d.stage + "\n" : "") + req.slice(15);
      d.stage = "";
      all.split("\n").forEach(function (line) {
        var p = line.split("\t");
        if (p[0] === "c") {
          if (/^vid_(width|height|fullscreen|vsync)$/.test(p[1])) {
            if (!video) d.old = { vid_width: d.cvars.vid_width, vid_height: d.cvars.vid_height,
              vid_fullscreen: d.cvars.vid_fullscreen, vid_vsync: d.cvars.vid_vsync };
            video = true;
          }
          d.cvars[p[1]] = p[2];
        } else if (p[0] === "s") {
          d.spray = p[2];
        } else if (p[0] === "b") {
          d.binds = d.binds.filter(function (b) { return b[0] !== p[1]; });
          if (p[2]) d.binds.push([p[1], p[2]]);
        }
      });
      if (video) d.video = now + 15;
      return JSON.stringify({ ok: true, video: video, seconds: video ? 15 : 0 });
    }
    if (req === "settings_video:keep") { d.video = 0; return "{\"ok\":true}"; }
    if (req === "settings_video:revert") {
      if (d.video) { for (var o in d.old) d.cvars[o] = d.old[o]; d.video = 0; }
      return "{\"ok\":true}";
    }
    if (req === "settings_mic:1") { d.mic = true; return "{\"ok\":true,\"mic\":true}"; }
    if (req === "settings_mic:0") { d.mic = false; return "{\"ok\":true,\"mic\":false}"; }
    if (req.indexOf("settings_miclevel:") === 0) return "{\"ok\":true}";
    if (req === "settings_capture:start") { d.capture = 1; d.captureAt = now; return "{\"state\":\"armed\"}"; }
    if (req === "settings_capture:cancel") { d.capture = 0; return "{\"state\":\"idle\"}"; }
    if (req === "settings_capture:poll") {
      if (d.capture === 1 && now - d.captureAt > 8) d.capture = 0;
      if (d.capture === 2) {
        d.capture = 0;
        return JSON.stringify({ state: "done", key: d.key, reserved: d.key === "`", valid: true });
      }
      return d.capture === 1 ? "{\"state\":\"armed\"}" : "{\"state\":\"idle\"}";
    }
    if (req === "settings_sprays") {
      return JSON.stringify({ current: d.spray === undefined ? "logos/fte.png" : d.spray, limit: 32768,
        "import": true, folder: false, sprays: [["logos/fte.png", 7270], ["logos/stencil.bmp", 4150], ["logos/huge.png", 41330]] });
    }
    if (req.indexOf("settings_spraypic:") === 0) {
      var svg = "<svg xmlns='http://www.w3.org/2000/svg' width='64' height='64'><circle cx='32' cy='32' r='26' fill='none' stroke='%23e4572e' stroke-width='6'/><text x='32' y='40' font-size='20' text-anchor='middle' fill='%23f0f0f0'>" +
        req.slice(24, 26).toUpperCase() + "</text></svg>";
      return JSON.stringify({ url: "data:image/svg+xml;utf8," + svg });
    }
    if (req === "settings_sprayimport:start") return JSON.stringify({ state: "error", error: "Importing needs the game (browser preview)." });
    if (req.indexOf("settings_sprayimport:") === 0) return JSON.stringify({ state: "idle" });
    return null;
  }
})();
