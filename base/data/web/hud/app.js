/* FTEQW WebCore Canvas HUD ? Implementation Plan
   Reference canvas 1440x1080 (true 4:3). CSQC letterboxes into HUDMins/HUDSize. */

'use strict';

// ============================================================
// Constants & Layout
// ============================================================
var DESIGN_HEIGHT = 1080;
var DESIGN_WIDTH = 1440;

var HUD_LAYOUT = {
  ring:        { anchorX: 'center', anchorY: 'center',  width: 1386, height: 1386, offsetX: 0,   offsetY: 0    },
  matchHeader: { anchorX: 'center', anchorY: 'top',     width: 756,  height: 317,  offsetX: 0,   offsetY: 0    },
  centerStatus:{ anchorX: 'center', anchorY: 'center',  width: 400,  height: 360,  offsetX: 72,  offsetY: 0    },
  crosshair:   { anchorX: 'center', anchorY: 'center',  width: 50,   height: 50,   offsetX: 0,   offsetY: 0    },
  resourcePnl: { anchorX: 'left',   anchorY: 'bottom',  width: 546,  height: 261,  offsetX: 0,   offsetY: -93   },
  telemetry:   { anchorX: 'center', anchorY: 'bottom',  width: 413,  height: 118,  offsetX: 0,   offsetY: -54   }
};

var CLUSTER_COLORS = {
  ring:        'rgba(255,200,100,0.3)',
  matchHeader: 'rgba(100,200,255,0.3)',
  centerStatus:'rgba(200,100,255,0.3)',
  crosshair:   'rgba(255,100,100,0.5)',
  resourcePnl: 'rgba(100,255,100,0.3)',
  telemetry:   'rgba(255,255,100,0.3)'
};

// ============================================================
// HudState
// ============================================================
var HudState = {
  visible: true,
  duelWarmup: false,
  countdown: 0,
  countdownStep: 1,
  countdownOnly: false,
  archstiletto: false,
  archPhase: "WARMUP",
  bossHealth: 0,
  bossHealthMax: 100,
  bossTimeRemaining: 0,
  captureOpen: false, captureProgress: 0, captureSide: 0, captureContested: false,
  challengersAlive: 0,
  bossInstall: 0,
  bossInstallMode: 0,
  bossInstallTime: 0,
  bossRage: 0,
  bossRageMax: 100,
  freezeTag: false,
  frozen: false,
  thawPercent: 0,
  freezeSuddenDeath: false,
  matchTimeSeconds: 0,
  playerOne:  { name: 'P1', score: 0, teamColor: '#3698e2', gaugeType: 'ex', gaugeValue: 0, gaugeMax: 100, health: 4, healthMax: 4, connected: true },
  playerTwo:  { name: 'P2', score: 0, teamColor: '#e23636', gaugeType: 'ex', gaugeValue: 0, gaugeMax: 100, health: 4, healthMax: 4, connected: true },
  ammoCurrent: 0,
  ammoMax: 0,
  health: 100,
  healthMax: 100,
  healthVisualState: 'normal',
  resource: 0,
  resourceMax: 100,
  resourceCount: 0,
  resourceAtMax: false,
  resourceType: 'ex',
  hero: '',
  abilityCharges: 3,
  abilityChargeMax: 3,
  abilityCooldown: 0,
  // Juliet's banked gun charge, 0..1 (0 = nothing stored).
  abilityStored: 0,
  reloadSeconds: 0,
  speed: 0,
  cooldowns: []
};

// ============================================================
// HudSettings
// ============================================================
var HudSettings = {
  hudScale: 1,
  crosshairScale: 1,
  crosshairOpacity: 1,
  // FTE owns the gameplay crosshair via the `crosshair` console cvar.
  showCrosshair: false,
  showDecorativeRing: true,
  showTelemetry: true,
  showCenterStatus: true,
  debug: false
};

// ============================================================
// Canvas Setup
// ============================================================
var canvas = document.getElementById('game-hud');
var ctx = canvas.getContext('2d');
ctx.imageSmoothingEnabled = true;
var viewportW = 0;
var viewportH = 0;
var canvasScale = 1;
var dpr = 1;
var fps = 60;
var frameCount = 0;
var lastFpsTime = 0;

var prevVPW = 0;
var prevVPH = 0;

function layoutCanvas() {
  // Fill the host viewport with CSS sizing (avoid vw/vh ? WebCore often resolves those to 0).
  var aw = document.documentElement.clientWidth || window.innerWidth || 0;
  var ah = document.documentElement.clientHeight || window.innerHeight || 0;
  if (aw <= 0 || ah <= 0) return;
  // no-op if viewport hasn't changed (called every frame via resizeCanvas)
  if (aw === prevVPW && ah === prevVPH) return;
  prevVPW = aw;
  prevVPH = ah;
  canvas.style.width = aw + 'px';
  canvas.style.height = ah + 'px';
  canvas.style.left = '0px';
  canvas.style.top = '0px';
  viewportW = aw;
  viewportH = ah;
  // FTE supplies physical viewport pixels. Browser previews still honor HiDPI.
  // Forcing 2x here quadrupled raster work before downsampling to the texture.
  dpr = Math.max(1, window.devicePixelRatio || 1);
  canvas.width = Math.round(aw * dpr);
  canvas.height = Math.round(ah * dpr);
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  canvasScale = viewportH / DESIGN_HEIGHT;
  staticBgDirty = true;
  invalidateHudLayers();
}
var resizeCanvas = layoutCanvas;

// ============================================================
// Anchor Helper
// ============================================================
/* Fill-only tint: multiply light pixels; leave near-black stroke alone. */
var _hpTintCache = {};
function tintHpFill(img, size, br, bg, bb) {
  size = Math.max(1, Math.round(size));
  var key = size + '_' + br + '_' + bg + '_' + bb;
  if (_hpTintCache[key]) return _hpTintCache[key];
  var c = document.createElement('canvas');
  c.width = size;
  c.height = size;
  var x = c.getContext('2d');
  x.drawImage(img, 0, 0, size, size);
  var id = x.getImageData(0, 0, size, size);
  var d = id.data;
  for (var i = 0; i < d.length; i += 4) {
    if (d[i + 3] < 8) continue;
    var lum = (d[i] + d[i + 1] + d[i + 2]) / 3;
    if (lum < 48) continue;
    d[i] = Math.round(d[i] / 255 * br);
    d[i + 1] = Math.round(d[i + 1] / 255 * bg);
    d[i + 2] = Math.round(d[i + 2] / 255 * bb);
  }
  x.putImageData(id, 0, 0);
  _hpTintCache[key] = c;
  return c;
}

/* Godot hp.gd: shake_intensity 10, shake_duration 0.5; red while timer > 80%. */
var HP_SHAKE_INTENSITY = 10;
var HP_SHAKE_DURATION = 0.5;
var hpShakeTimer = 0;
var hpShakeOx = 0;
var hpShakeOy = 0;
var hpShakeFlashRed = false;
/* Low-HP heart pulses white -> red. Phase is quantized so the tint cache and
   layer keys stay small (HP_LOW_PULSE_STEPS tinted bitmaps per icon size). */
var HP_LOW_PULSE_PERIOD = 1.0;
var HP_LOW_PULSE_STEPS = 12;
var HP_LOW_PULSE_PEAK = [255, 64, 64];
var hpLowPulse = 0;

function hpLowPulseTint() {
  var s = hpLowPulse / HP_LOW_PULSE_STEPS;
  return [
    Math.round(255 + (HP_LOW_PULSE_PEAK[0] - 255) * s),
    Math.round(255 + (HP_LOW_PULSE_PEAK[1] - 255) * s),
    Math.round(255 + (HP_LOW_PULSE_PEAK[2] - 255) * s)
  ];
}
var _prevHudHealth = null;
var _lastHpShakeTick = 0;

function startHpShake() {
  hpShakeTimer = HP_SHAKE_DURATION;
}

function updateHpShake(now) {
  var phase = (Math.sin((now / 1000) * Math.PI * 2 / HP_LOW_PULSE_PERIOD) + 1) * 0.5;
  hpLowPulse = Math.round(phase * HP_LOW_PULSE_STEPS);
  if (!_lastHpShakeTick) _lastHpShakeTick = now;
  var dt = Math.min(0.1, (now - _lastHpShakeTick) / 1000);
  _lastHpShakeTick = now;
  if (hpShakeTimer <= 0) {
    hpShakeTimer = 0;
    hpShakeOx = 0;
    hpShakeOy = 0;
    hpShakeFlashRed = false;
    return;
  }
  hpShakeTimer -= dt;
  if (hpShakeTimer <= 0) {
    hpShakeTimer = 0;
    hpShakeOx = 0;
    hpShakeOy = 0;
    hpShakeFlashRed = false;
    return;
  }
  var progress = hpShakeTimer / HP_SHAKE_DURATION;
  var intensity = HP_SHAKE_INTENSITY * progress;
  hpShakeOx = (Math.random() * 2 - 1) * intensity;
  hpShakeOy = (Math.random() * 2 - 1) * intensity;
  hpShakeFlashRed = hpShakeTimer > HP_SHAKE_DURATION * 0.8;
}

function drawHpIcon(img, x, y, size, preferBlue, pulseRed) {
  if (!img || !img.complete || img.naturalWidth <= 0) return false;
  if (hpShakeFlashRed) {
    ctx.drawImage(tintHpFill(img, size, 255, 0, 0), x, y);
  } else if (hpShakeTimer > 0) {
    /* Godot forces white during post-flash shake (suppresses full-HP blue). */
    ctx.drawImage(img, x, y, size, size);
  } else if (pulseRed) {
    var pt = hpLowPulseTint();
    ctx.drawImage(tintHpFill(img, size, pt[0], pt[1], pt[2]), x, y);
  } else if (preferBlue) {
    ctx.drawImage(tintHpFill(img, size, 77, 153, 255), x, y);
  } else {
    ctx.drawImage(img, x, y, size, size);
  }
  return true;
}

function calcAnchorPos(layout) {
  var scale = canvasScale * HudSettings.hudScale;
  var sw = layout.width * scale;
  var sh = layout.height * scale;
  var ox = layout.offsetX * scale;
  var oy = layout.offsetY * scale;
  var x = 0, y = 0;
  switch (layout.anchorX) {
    case 'left':   x = ox; break;
    case 'center': x = (viewportW - sw) / 2 + ox; break;
    case 'right':  x = viewportW - sw + ox; break;
  }
  switch (layout.anchorY) {
    case 'top':    y = oy; break;
    case 'center': y = (viewportH - sh) / 2 + oy; break;
    case 'bottom': y = viewportH - sh + oy; break;
  }
  return { x: x, y: y, w: sw, h: sh, scale: scale };
}

// ============================================================
// Debug Drawing
// ============================================================
function drawDebugCluster(name, layout) {
  var r = calcAnchorPos(layout);
  ctx.fillStyle = CLUSTER_COLORS[name];
  ctx.fillRect(r.x, r.y, r.w, r.h);
  ctx.strokeStyle = 'rgba(255,255,255,0.6)';
  ctx.lineWidth = 1;
  ctx.strokeRect(r.x, r.y, r.w, r.h);
  var cx = r.x + r.w / 2;
  var cy = r.y + r.h / 2;
  ctx.strokeStyle = 'rgba(255,255,255,0.8)';
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(cx - 8, cy); ctx.lineTo(cx + 8, cy);
  ctx.moveTo(cx, cy - 8); ctx.lineTo(cx, cy + 8);
  ctx.stroke();
  ctx.fillStyle = '#fff';
  ctx.font = (12 * canvasScale) + 'px sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'top';
  ctx.fillText(name + ' [' + Math.round(r.w) + 'x' + Math.round(r.h) + ']', cx, r.y + 4);
  ctx.font = (9 * canvasScale) + 'px sans-serif';
  ctx.fillStyle = 'rgba(255,255,255,0.7)';
  ctx.textBaseline = 'bottom';
  ctx.fillText(layout.anchorX + '/' + layout.anchorY, cx, r.y + r.h - 2);
}

// ============================================================
// AssetLoader ? DOM <img> preloader with data: URIs (like ql-menu)
// WebCore new Image() with fte:// paths often yields naturalWidth=0.
// Forced image decode via decode() to avoid lazy-decode hitches.
// ============================================================
var AssetLoader = {
  images: {},
  loaded: false,
  manifest: [
    { key: 'hudring' },
    { key: 'star' },
    { key: 'timeIndicator' },
    { key: 'hpFull' },
    { key: 'hpLow' },
    { key: 'hpDead' },
    { key: 'exIndicator' },
    { key: 'abilityPip' },
    { key: 'abilityChargesGeneric' },
    { key: 'gaugeEmpty' },
    { key: 'gaugeFull' },
    { key: 'circlesExt' },
    { key: 'circlesExt1' },
    { key: 'deployedCode' },
    { key: 'deblur' }
  ],
  load: function (onDone) {
    var self = this;
    var remaining = this.manifest.length;
    var missing = [];
    var preload = document.getElementById('hud-preload');
    if (!preload) {
      preload = document.createElement('div');
      preload.id = 'hud-preload';
      preload.setAttribute('aria-hidden', 'true');
      preload.style.cssText = 'position:absolute;left:-10000px;top:0;width:512px;height:512px;overflow:hidden;opacity:1;pointer-events:none';
      document.body.appendChild(preload);
    }
    this.manifest.forEach(function (entry) {
      var img = document.createElement('img');
      img.alt = '';
      img.style.cssText = 'display:block;max-width:128px;max-height:128px';
      var packed = window.HUD_ASSETS && window.HUD_ASSETS[entry.key];
      img.src = packed || 'assets/' + entry.key + '.png';
      // Force decode before marking as loaded ? avoids decode hitches mid-game
      var decoded = (img.decode && img.decode()) || Promise.resolve();
      decoded.then(function () {
        if (!self.images[entry.key]) {
          self.images[entry.key] = img;
          remaining--;
          if (remaining === 0) { self.loaded = true; if (onDone) onDone(missing); }
        }
      }).catch(function () {
        // decode() failed ? fall back: image still loads, just won't be forced
        if (!self.images[entry.key]) {
          self.images[entry.key] = img;
          remaining--;
          if (remaining === 0) { self.loaded = true; if (onDone) onDone(missing); }
        }
      });
      img.onerror = function () {
        // only count if decode() didn't already handle it
        if (!self.images[entry.key]) {
          missing.push(entry.key);
          remaining--;
          if (remaining === 0) { self.loaded = true; if (onDone) onDone(missing); }
        }
      };
      preload.appendChild(img);
    });
  }
};

// ============================================================
// Static Canvas Cache ? pre-render expensive static layers once.
// Rebuilt on resize. Avoids re-compositing ~7MB ring every frame.
// ============================================================
var staticBgCanvas = null;
var staticBgCtx = null;
var staticBgDirty = true;

function ensureStaticBg() {
  var w = canvas.width;
  var h = canvas.height;
  if (!staticBgCanvas || staticBgCanvas.width !== w || staticBgCanvas.height !== h) {
    staticBgCanvas = document.createElement('canvas');
    staticBgCanvas.width = w;
    staticBgCanvas.height = h;
    staticBgCtx = staticBgCanvas.getContext('2d');
    staticBgCtx.imageSmoothingEnabled = true;
    staticBgDirty = true;
  }
  if (staticBgDirty && AssetLoader.loaded) {
    staticBgDirty = false;
    // clear before redraw ? prevents additive accumulation if rebuild fires
    staticBgCtx.clearRect(0, 0, staticBgCanvas.width, staticBgCanvas.height);
    // match the main canvas transform
    staticBgCtx.setTransform(dpr, 0, 0, dpr, 0, 0);
    // pre-render decorative ring (largest static image)
    if (!HudSettings.showDecorativeRing) return;
    var r = calcAnchorPos(HUD_LAYOUT.ring);
    var img = AssetLoader.images.hudring;
    if (img && img.complete && img.naturalWidth > 0) {
      staticBgCtx.globalAlpha = 0.5;
      staticBgCtx.drawImage(img, r.x, r.y, r.w, r.h);
      staticBgCtx.globalAlpha = 1;
    } else {
      var cx = r.x + r.w / 2, cy = r.y + r.h / 2;
      var radius = Math.min(r.w, r.h) / 2;
      staticBgCtx.strokeStyle = 'rgba(255,200,100,0.25)';
      staticBgCtx.lineWidth = 2;
      staticBgCtx.beginPath();
      staticBgCtx.arc(cx, cy, radius, 0, Math.PI * 2);
      staticBgCtx.stroke();
    }
  }
}

// ============================================================
// Renderers
// ============================================================
function drawDecorativeRing(layout) {
  if (!HudSettings.showDecorativeRing) return;
  var r = calcAnchorPos(layout);
  // ring image is pre-rendered onto staticBgCanvas ? only draw dynamic speedometer text here.
  var speedStr = String(Math.min(Math.max(0, Math.floor(HudState.speed)), 999));
  while (speedStr.length < 3) speedStr = '0' + speedStr;
  ctx.globalAlpha = 0.54;
  ctx.fillStyle = '#d9e0e5';
  ctx.strokeStyle = 'rgba(0,0,0,0.5)';
  ctx.lineWidth = Math.max(1, 3 * canvasScale);
  ctx.font = Math.round(32 * canvasScale) + 'px "Iosevka Charon Mono Medium"';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.strokeText(speedStr, viewportW / 2, 928 * canvasScale);
  ctx.fillText(speedStr, viewportW / 2, 928 * canvasScale);
  ctx.globalAlpha = 1;
}

function drawStarPath(cx, cy, outerR) {
  var innerR = outerR * 0.382;
  ctx.beginPath();
  for (var i = 0; i < 10; i++) {
    var ang = -Math.PI / 2 + i * Math.PI / 5;
    var rad = (i % 2 === 0) ? outerR : innerR;
    var x = cx + Math.cos(ang) * rad;
    var y = cy + Math.sin(ang) * rad;
    if (i === 0) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  }
  ctx.closePath();
}

function drawCrosshair(layout) {
  if (!HudSettings.showCrosshair) return;
  var r = calcAnchorPos(layout);
  var s = HudSettings.crosshairScale;
  var cx = r.x + r.w / 2;
  var cy = r.y + r.h / 2;
  var outerR = (Math.min(r.w, r.h) * s) / 2;
  ctx.save();
  ctx.globalAlpha = HudSettings.crosshairOpacity;
  drawStarPath(cx, cy, outerR);
  ctx.fillStyle = '#f4f4f4';
  ctx.strokeStyle = '#111111';
  ctx.lineJoin = 'round';
  ctx.lineWidth = Math.max(2, 2.5 * canvasScale * s);
  ctx.fill();
  ctx.stroke();
  ctx.restore();
}

function drawBossHeader(r) {
  var s = r.scale;
  var cx = r.x + r.w / 2;
  var x = cx - 270 * s;
  var y = r.y + 92 * s;
  var w = 540 * s;
  var h = 34 * s;
  var hp = Math.max(0, HudState.bossHealth);
  var maximum = Math.max(1, HudState.bossHealthMax);
  var waiting = HudState.archPhase === 'WARMUP';
  ctx.save();
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.font = Math.round(30 * s) + 'px "Trade Gothic Next LT Pro BdCn"';
  ctx.fillStyle = '#fff';
  ctx.strokeStyle = 'rgba(0,0,0,0.85)';
  ctx.lineWidth = Math.max(1, 4 * s);
  ctx.strokeText(waiting ? 'WAITING FOR ARCHSTILETTO' : 'ARCHSTILETTO', cx, y - 23 * s);
  ctx.fillText(waiting ? 'WAITING FOR ARCHSTILETTO' : 'ARCHSTILETTO', cx, y - 23 * s);
  ctx.fillStyle = 'rgba(12,12,16,0.88)';
  ctx.fillRect(x, y, w, h);
  ctx.fillStyle = '#d93242';
  ctx.fillRect(x, y, w * Math.min(1, hp / maximum), h);
  ctx.strokeStyle = '#e9b5bb';
  ctx.lineWidth = Math.max(1, 2 * s);
  ctx.strokeRect(x, y, w, h);
  ctx.font = Math.round(24 * s) + 'px "Trade Gothic Next LT Pro BdCn"';
  ctx.fillStyle = '#fff';
  ctx.strokeStyle = '#171016';
  ctx.lineWidth = Math.max(1, 3 * s);
  var healthText = waiting ? '—' : Math.ceil(hp) + ' / ' + Math.ceil(maximum) + ' HP';
  ctx.strokeText(healthText, cx, y + h / 2);
  ctx.fillText(healthText, cx, y + h / 2);
  ctx.textAlign = 'left';
  var aliveText = HudState.challengersAlive + ' CHALLENGERS ALIVE';
  ctx.strokeText(aliveText, x, y + h + 26 * s);
  ctx.fillText(aliveText, x, y + h + 26 * s);
  var seconds = Math.max(0, Math.ceil(HudState.bossTimeRemaining));
  var clock = Math.floor(seconds / 60) + ':' + ('0' + seconds % 60).slice(-2);
  ctx.textAlign = 'right';
  var clockText = waiting ? 'WARMUP' : !HudState.captureOpen ? 'POINT IN ' + clock :
    HudState.captureContested ? 'POINT CONTESTED' : HudState.captureSide ?
    (HudState.captureSide === 1 ? 'BOSS ' : 'CHALLENGERS ') + HudState.captureProgress + '%' : 'CAPTURE TO WIN';
  ctx.strokeText(clockText, x + w, y + h + 26 * s);
  ctx.fillText(clockText, x + w, y + h + 26 * s);
  // Boss Installs: the running one with its timer, otherwise the pick.
  if (!waiting) {
    var installText;
    if (HudState.bossInstall > 0) {
      installText = (HudState.bossInstall === 2 ? 'VANISH' : 'RAGE') + ' INSTALL  ' + Math.ceil(HudState.bossInstallTime) + 's';
      ctx.fillStyle = HudState.bossInstall === 2 ? '#b8c4ff' : '#ff7a7a';
    } else {
      installText = 'INSTALL: ' + (HudState.bossInstallMode === 1 ? 'VANISH' : 'RAGE');
      if (HudState.bossInstallMode !== 1) installText += '  (RAGE ' + Math.floor(HudState.bossRage) + '/' + Math.ceil(HudState.bossRageMax) + ')';
      if (HudState.archPhase === 'COUNTDOWN') installText += '  -  RELOAD TO SWITCH';
      ctx.fillStyle = '#fff';
    }
    ctx.textAlign = 'center';
    ctx.strokeText(installText, cx, y + h + 52 * s);
    ctx.fillText(installText, cx, y + h + 52 * s);
  }
  ctx.restore();
}

function drawMatchHeader(layout) {
  var r = calcAnchorPos(layout);
  if (HudState.archstiletto) { drawBossHeader(r); return; }
  if (HudState.duelWarmup) {
    ctx.save();
    ctx.font = Math.round(48 * r.scale) + 'px "Trade Gothic Next LT Pro BdCn"';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#fff';
    ctx.strokeStyle = 'rgba(0,0,0,0.75)';
    ctx.lineWidth = Math.max(1, 4 * r.scale);
    ctx.strokeText('WARMUP', r.x + r.w * 0.5, r.y + 115.5 * r.scale);
    ctx.fillText('WARMUP', r.x + r.w * 0.5, r.y + 115.5 * r.scale);
    ctx.restore();
    return;
  }
  var p1 = HudState.playerOne;
  var p2 = HudState.playerTwo;
  var tf = AssetLoader.images.timeIndicator;
  if (tf && tf.complete && tf.naturalWidth > 0) {
    var tiW = 248 * r.scale;
    var tiH = 164 * r.scale;
    ctx.drawImage(tf, r.x + 254 * r.scale, r.y + 17 * r.scale, tiW, tiH);
  }
  var mins = Math.floor(HudState.matchTimeSeconds / 60);
  var secs = HudState.matchTimeSeconds % 60;
  var timerStr = (mins < 10 ? '0' : '') + mins + ':' + (secs < 10 ? '0' : '') + secs;
  var timerCx = r.x + r.w * 0.5;
  var timerCy = r.y + r.h * 0.38;
  ctx.fillStyle = '#fff';
  ctx.font = Math.round(28 * canvasScale) + 'px "Trade Gothic Next LT Pro BdCn"';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(timerStr, timerCx, timerCy);
  var scoreSize = Math.round(75.965 * r.scale);
  ctx.font = scoreSize + 'px "Helvetica Neue 97 Black Condensed"';
  ctx.textBaseline = 'middle';
  ctx.fillStyle = '#c7c7c7';
  ctx.strokeStyle = 'rgba(0,0,0,0.5)';
  ctx.lineWidth = Math.max(1, 4 * r.scale);
  ctx.textAlign = 'right';
  ctx.strokeText(String(p1.score), r.x + 300 * r.scale, r.y + 115.5 * r.scale);
  ctx.fillText(String(p1.score), r.x + 300 * r.scale, r.y + 115.5 * r.scale);
  ctx.textAlign = 'left';
  ctx.strokeText(String(p2.score), r.x + 461 * r.scale, r.y + 115.38 * r.scale);
  ctx.fillText(String(p2.score), r.x + 461 * r.scale, r.y + 115.38 * r.scale);
  // left nameplate: 159.843x34.817 at (140, 152) within objectiveHud
  var npx1 = r.x + 140 * r.scale;
  var npy1 = r.y + 152 * r.scale;
  var npw1 = 159.843 * r.scale;
  var nph = 34.817 * r.scale;
  var grad1 = ctx.createLinearGradient(npx1, npy1, npx1, npy1 + nph);
  grad1.addColorStop(0, 'rgba(226,72,72,0.95)');
  grad1.addColorStop(1, 'rgba(143,20,20,0.95)');
  ctx.fillStyle = grad1;
  ctx.fillRect(npx1, npy1, npw1, nph);
  var nameSize = 14.813 * r.scale;
  ctx.font = nameSize + 'px "Trade Gothic Next LT Pro BdCn"';
  ctx.textBaseline = 'top';
  ctx.fillStyle = '#fff';
  ctx.textAlign = 'left';
  ctx.fillText(p1.name, r.x + 152.66 * r.scale, r.y + 161.5 * r.scale);
  // right nameplate: 160.635x34.817 at (461, 152) within objectiveHud
  var npx2 = r.x + 461 * r.scale;
  var npy2 = r.y + 152 * r.scale;
  var npw2 = 160.635 * r.scale;
  var grad2 = ctx.createLinearGradient(npx2, npy2, npx2, npy2 + nph);
  grad2.addColorStop(0, 'rgba(54,152,226,0.95)');
  grad2.addColorStop(1, 'rgba(20,86,143,0.95)');
  ctx.fillStyle = grad2;
  ctx.fillRect(npx2, npy2, npw2, nph);
  ctx.textAlign = 'right';
  ctx.fillStyle = '#fff';
  ctx.fillText(p2.name, r.x + (461 + 160.635 - 12.02) * r.scale, r.y + 161.5 * r.scale);

  // The scoreboard mini gauge always represents EX. One pip means the single
  // EX charge is ready; the main player HUD remains responsible for any other
  // hero resource presentation.
  function drawScoreGauge(player, baseX) {
    var fraction = Math.max(0, Math.min(1,
      Number(player.gaugeValue || 0) / Math.max(1, Number(player.gaugeMax || 1))));
    var y = r.y + 198.5 * r.scale;
    var exActive = fraction >= 0.9999;
    var dotR = 7.2 * r.scale;
    var dotX = r.x + (baseX + 9) * r.scale;
    ctx.save();
    ctx.beginPath();
    ctx.arc(dotX, y + 5 * r.scale, dotR, 0, Math.PI * 2);
    ctx.fillStyle = exActive ? 'rgba(255,255,255,0.96)' : 'rgba(255,255,255,0.28)';
    ctx.fill();
    ctx.lineWidth = Math.max(1, 3 * r.scale);
    ctx.strokeStyle = 'rgba(0,0,0,0.88)';
    ctx.stroke();
    ctx.restore();
  }

  drawScoreGauge(p1, 148);
  drawScoreGauge(p2, 469);

  // Small HP/status marks sit outside the nameplates in the Figma header.
  var hpMarkSize = 26 * r.scale;
  var hpMarks = [
    { player: p1, x: 105 },
    { player: p2, x: 625 }
  ];
  for (var hm = 0; hm < hpMarks.length; hm++) {
    var status = hpMarks[hm];
    var playerHp = Math.round(Number(status.player.health));
    var playerHpMax = Math.max(1, Math.round(Number(status.player.healthMax)));
    var hpMark = playerHp <= 0 ? AssetLoader.images.hpDead
      : playerHp <= 1 ? AssetLoader.images.hpLow
      : AssetLoader.images.hpFull;
    // Same convention as the center heart: blue only at full HP, white once damaged.
    var hpMarkBlue = playerHp > 1 && playerHp >= playerHpMax;
    var hpMarkLow = playerHp === 1;
    if (hpMark && hpMark.complete && hpMark.naturalWidth > 0) {
      ctx.save();
      var hpX = r.x + status.x * r.scale;
      var hpY = r.y + 157 * r.scale;
      var hpCx = hpX + hpMarkSize * 0.5;
      var hpCy = hpY + hpMarkSize * 0.5;
      ctx.translate(hpCx, hpCy);
      ctx.rotate(Math.PI / 4);
      ctx.fillStyle = 'rgba(0,0,0,0.96)';
      ctx.fillRect(-10 * r.scale, -10 * r.scale, 20 * r.scale, 20 * r.scale);
      ctx.restore();
      ctx.save();
      ctx.globalAlpha = 0.96;
      if (hpMarkBlue) {
        ctx.drawImage(tintHpFill(hpMark, hpMarkSize, 77, 153, 255), hpX, hpY, hpMarkSize, hpMarkSize);
      } else if (hpMarkLow) {
        var mt = hpLowPulseTint();
        ctx.drawImage(tintHpFill(hpMark, hpMarkSize, mt[0], mt[1], mt[2]), hpX, hpY, hpMarkSize, hpMarkSize);
      } else {
        ctx.drawImage(hpMark, hpX, hpY, hpMarkSize, hpMarkSize);
      }
      ctx.restore();
    }
  }

}

function drawCenterStatus(layout) {
  if (!HudSettings.showCenterStatus) return;
  var r = calcAnchorPos(layout);
  var state = HudState.healthVisualState;
  var pivotX = 216;
  var pivotY = 244;
  var originX = -pivotX * r.scale;
  var originY = -pivotY * r.scale;
  var shakeX = hpShakeOx * r.scale;
  var shakeY = hpShakeOy * r.scale;

  // The Figma center cluster is one subdued group rotated about -45.7 degrees.
  // Keep all existing live HP/ammo/charge/reload bindings inside that transform.
  ctx.save();
  ctx.translate(r.x + pivotX * r.scale, r.y + pivotY * r.scale);
  ctx.rotate(-45.7 * Math.PI / 180);
  ctx.globalAlpha = 0.34;

  if (state === 'dead') {
    var di = AssetLoader.images.hpDead;
    var ds = 50.865 * r.scale;
    var dx = originX + 174.62 * r.scale + shakeX;
    var dy = originY + 231.13 * r.scale + shakeY;
    if (!drawHpIcon(di, dx, dy, ds, false)) {
      ctx.fillStyle = '#f00'; ctx.fillRect(dx, dy, ds, ds);
    }
  } else if (state === 'low') {
    var li = AssetLoader.images.hpLow;
    /* Same slot/size as full HP. Asset is Figma heart_brokenv2 (node 191:345), packed as hpLow. */
    var ls = 35 * r.scale;
    var lx = originX + 182 * r.scale + shakeX;
    var ly = originY + 240 * r.scale + shakeY;
    if (!drawHpIcon(li, lx, ly, ls, false, true)) {
      ctx.fillStyle = '#ff0'; ctx.fillRect(lx, ly, ls, ls);
    }
  } else {
    var hi = AssetLoader.images.hpFull;
    var hs = 35 * r.scale;
    var hx = originX + 182 * r.scale + shakeX;
    var hy = originY + 240 * r.scale + shakeY;
    var preferBlue = Math.round(HudState.health) > 0 && Math.round(HudState.health) >= HudState.healthMax;
    if (!drawHpIcon(hi, hx, hy, hs, preferBlue)) {
      ctx.fillStyle = '#0f0'; ctx.fillRect(hx, hy, hs, hs);
    }
  }
  var showAmmo = HudState.hero !== 'archstiletto' && HudState.hero !== 'archstiletto_boss';
  if (showAmmo) {
    // primary clip ammo: 04b09 33.3px at (254.5, 228.5)
    var ammoSize = Math.round(33.3 * r.scale);
    ctx.font = ammoSize + 'px "04b09"';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#fff';
    ctx.fillText(Math.round(HudState.ammoCurrent) + (HudState.hero === 'juliet' ? '%' : '|'), originX + 254.5 * r.scale, originY + 228.5 * r.scale);
    // reserve ammo: 04b09 16px at (283, 224)
    var resSize = Math.round(16 * r.scale);
    ctx.font = resSize + 'px "04b09"';
    if (HudState.hero !== 'juliet') ctx.fillText(Math.round(HudState.ammoMax), originX + 283 * r.scale, originY + 224 * r.scale);
  }
  if (HudState.hero === 'collier') {
    var pipImg = AssetLoader.images.abilityPip;
    var pipS = 17.37 * r.scale;
    var pipCount = Math.min(HudState.abilityCharges, HudState.abilityChargeMax);
    // triangular arrangement per Figma, centers at (149.66,223.51), (144.71,243.05), (163.27,236.24)
    var pipPositions = [
      { x: originX + 149.66 * r.scale, y: originY + 223.51 * r.scale },
      { x: originX + 144.71 * r.scale, y: originY + 243.05 * r.scale },
      { x: originX + 163.27 * r.scale, y: originY + 236.24 * r.scale }
    ];
    for (var i = 0; i < 3; i++) {
      var p = pipPositions[i];
      ctx.save();
      ctx.translate(p.x, p.y);
      ctx.globalAlpha = 0.34 * (i < pipCount ? 0.7 : 0.2);
      if (pipImg && pipImg.complete && pipImg.naturalWidth > 0) {
        ctx.drawImage(pipImg, -pipS / 2, -pipS / 2, pipS, pipS);
      } else {
        ctx.fillStyle = i < pipCount ? 'rgba(255,255,255,0.7)' : 'rgba(255,255,255,0.2)';
        ctx.fillRect(-pipS / 2, -pipS / 2, pipS, pipS);
      }
      ctx.globalAlpha = 1;
      ctx.restore();
    }
  } else {
    // Figma abilityChargesGeneric (188:188), in the same rotated cluster.
    var generic = AssetLoader.images.abilityChargesGeneric;
    var tracksCooldown = HudState.hero === 'vagrant' || HudState.hero === 'archstiletto' || HudState.hero === 'archstiletto_boss';
    var coolingDown = tracksCooldown && HudState.abilityCooldown > 0;
    // Juliet's node shows her banked charge: grayed out while nothing is stored.
    var julietStored = HudState.hero === 'juliet' ? Math.floor(HudState.abilityStored * 100) : -1;
    ctx.save();
    // Match Collier's available/spent pip transparency.
    if (tracksCooldown) ctx.globalAlpha = 0.34 * (coolingDown ? 0.2 : 0.7);
    else if (julietStored >= 0) ctx.globalAlpha = 0.34 * (julietStored > 0 ? 0.7 : 0.2);
    if (generic && generic.complete && generic.naturalWidth > 0) {
      ctx.drawImage(generic, originX + 124 * r.scale, originY + 216 * r.scale,
        38.45 * r.scale, 38.45 * r.scale);
    }
    ctx.restore();
    if (julietStored >= 0) {
      // Charge level percent, right-aligned just left of the node.
      ctx.font = Math.round(20 * r.scale) + 'px "04b09"';
      ctx.textAlign = 'right';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = julietStored > 0 ? '#fff' : 'rgba(255,255,255,0.25)';
      ctx.fillText(julietStored + '%', originX + 120 * r.scale, originY + 235.2 * r.scale);
    }
  }
  if (HudState.reloadSeconds > 0) {
    ctx.font = Math.round(20 * r.scale) + 'px "Iosevka Charon Mono Bold"';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#e5e5eb';
    ctx.fillText(HudState.reloadSeconds.toFixed(1), originX + 267 * r.scale, originY + 241 * r.scale);
  }
  ctx.restore();
}

function drawResourcePanel(layout) {
  var r = calcAnchorPos(layout);
  var s = canvasScale;
  var res = HudState;
  var exInd = AssetLoader.images.exIndicator;
  if (res.resourceType === 'rage') {
    // The boss's gauge: the EX graphic becomes the name of the chosen Install.
    var installLabel = res.bossInstallMode === 1 ? 'VANISH' : 'RAGE';
    ctx.save();
    ctx.font = Math.round(24 * canvasScale) + 'px "standard_07_57"';
    ctx.textAlign = 'left';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#fff';
    ctx.strokeStyle = 'rgba(0,0,0,0.6)';
    ctx.lineWidth = Math.max(1, 3 * canvasScale);
    ctx.strokeText(installLabel, 71 * canvasScale, 970.5 * canvasScale);
    ctx.fillText(installLabel, 71 * canvasScale, 970.5 * canvasScale);
    ctx.restore();
  } else if (exInd && exInd.complete && exInd.naturalWidth > 0) {
    ctx.drawImage(exInd, 71 * canvasScale, 954 * canvasScale, 86 * canvasScale, 33 * canvasScale);
  }
  var uni = AssetLoader.images.gaugeEmpty;
  if (uni && uni.complete && uni.naturalWidth > 0) {
    var us = canvasScale;
    ctx.drawImage(uni, 63 * us, 921.7 * us, 482 * us, 31.6 * us);
    var full = AssetLoader.images.gaugeFull;
    var fraction = Math.max(0, Math.min(1, res.resource / Math.max(1, res.resourceMax)));
    if (fraction > 0 && full && full.complete && full.naturalWidth > 0) {
      ctx.save();
      ctx.beginPath();
      ctx.rect(63 * us, 921.7 * us, 482 * us * fraction, 31.6 * us);
      ctx.clip();
      ctx.drawImage(full, 63 * us, 921.7 * us, 482 * us, 31.6 * us);
      ctx.restore();
    }
  }
  // draw EX gauge number and MAX text on top
  drawGrooveNumber(res.resourceCount, 304 * canvasScale, 945.5 * canvasScale);
  if (res.resourceAtMax) {
    ctx.font = Math.round(36 * canvasScale) + 'px "Helvetica Neue 97 Black Condensed Oblique"';
    ctx.strokeText('MAX', 467 * canvasScale, 917 * canvasScale);
    ctx.fillText('MAX', 467 * canvasScale, 917 * canvasScale);
  }
}

// Share the Groove Gauge's number styling with the arena countdown.
function drawGrooveNumber(value, x, y) {
  var countSize = Math.round(96 * canvasScale);
  ctx.font = countSize + 'px "Helvetica Neue 97 Black Condensed Oblique"';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillStyle = '#fff';
  ctx.strokeStyle = 'rgba(0,0,0,0.5)';
  ctx.lineWidth = Math.max(1, 4 * canvasScale);
  ctx.strokeText(String(value), x, y);
  ctx.fillText(String(value), x, y);
}

var countdownStartedAt = -1;
var countdownPose = [1, 1];

function sampleMeleeCountdownCurve(keys, frame) {
  for (var i = 1; i < keys.length; i++) {
    var a = keys[i - 1], b = keys[i];
    if (frame < b[0]) {
      if (a[2] === 1) return a[1]; // HSD_A_OP_CON
      return a[1] + (b[1] - a[1]) * (frame - a[0]) / (b[0] - a[0]); // HSD_A_OP_LIN
    }
  }
  return keys[keys.length - 1][1];
}

function updateCountdownAnimation(now) {
  countdownPose[0] = countdownPose[1] = 1;
  if (HudState.countdown <= 0 || !window.MELEE_COUNTDOWN) return;
  // Start when the first frame can draw, so initial font/asset loading cannot
  // swallow Melee's five-frame pulse. Repeated arena snapshots never restart it.
  if (countdownStartedAt < 0) countdownStartedAt = now;
  var motion = window.MELEE_COUNTDOWN;
  var clip = motion.clips[String(HudState.countdown)] || motion.clips['5'];
  var frame = Math.min(motion.lastFrame, Math.max(0,
    Math.floor((now - countdownStartedAt) * motion.fps / (1000 * HudState.countdownStep))));
  countdownPose[0] = sampleMeleeCountdownCurve(clip.x, frame) / motion.referenceScale[0];
  countdownPose[1] = sampleMeleeCountdownCurve(clip.y, frame) / motion.referenceScale[1];
}

function drawCountdown() {
  if (HudState.countdown > 0) {
    ctx.save();
    ctx.translate(viewportW / 2, viewportH / 2);
    ctx.scale(countdownPose[0], countdownPose[1]);
    drawGrooveNumber(HudState.countdown, 0, 0);
    ctx.restore();
  }
}

function drawCountdownLayer() {
  var s = canvasScale;
  drawHudLayer('countdown', {x: 0, y: viewportH / 2 - 128 * s, w: viewportW, h: 256 * s},
    [HudState.countdown, countdownPose], drawCountdown);
}

function drawTelemetry(layout) {
  if (!HudSettings.showTelemetry) return;
  var r = calcAnchorPos(layout);
  var s = canvasScale;
  var cdData = HudState.cooldowns;
  var icons = [AssetLoader.images.circlesExt1, AssetLoader.images.deployedCode, AssetLoader.images.deblur];
  var iconKeys = ['circlesExt1', 'deployedCode', 'deblur'];
  var cxPositions = [146, 206, 266];
  var ci = 20 * s;
  for (var i = 0; i < Math.min(cdData.length, 3); i++) {
    var cd = cdData[i];
    var cx = r.x + cxPositions[i] * s;
    var cy = r.y + 39 * s;
    // circular background
    ctx.save();
    ctx.beginPath();
    ctx.arc(cx, cy, ci / 2, 0, Math.PI * 2);
    ctx.closePath();
    ctx.clip();
    var icon = icons[i];
    if (icon && icon.complete && icon.naturalWidth > 0) {
      ctx.globalAlpha = cd.ready ? 1 : 0.5;
      ctx.drawImage(icon, cx - ci / 2, cy - ci / 2, ci, ci);
      ctx.globalAlpha = 1;
    } else {
      ctx.fillStyle = cd.ready ? 'rgba(100,255,100,0.3)' : 'rgba(255,200,100,0.3)';
      ctx.fillRect(cx - ci / 2, cy - ci / 2, ci, ci);
    }
    ctx.restore();
    // circular border
    ctx.strokeStyle = 'rgba(255,255,255,0.2)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.arc(cx, cy, ci / 2, 0, Math.PI * 2);
    ctx.stroke();
    // countdown text
    if (!cd.ready) {
      ctx.fillStyle = '#e5e5eb';
      ctx.font = Math.round(11 * s) + 'px "Helvetica Neue 97 Black Condensed"';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(cd.value > 0 ? (cd.value < 10 ? cd.value.toFixed(1) : String(Math.round(cd.value))) : '', cx, cy + 2 * s);
    }
  }
}

// ============================================================
// Main Render Loop
// ============================================================
function renderFull() {
  resizeCanvas();
  updateHpShake(performance.now());
  ctx.clearRect(0, 0, viewportW, viewportH);
  if (!HudState.visible) return;
  updateCountdownAnimation(performance.now());
  if (HudState.countdownOnly) { drawCountdown(); return; }

  // Draw pre-rendered static background (ring + other static elements)
  ensureStaticBg();
  if (staticBgCanvas) ctx.drawImage(staticBgCanvas, 0, 0, viewportW, viewportH);

  // Dynamic elements (text, bars, timers) drawn every frame
  drawDecorativeRing(HUD_LAYOUT.ring);
  drawMatchHeader(HUD_LAYOUT.matchHeader);
  drawCenterStatus(HUD_LAYOUT.centerStatus);
  drawCrosshair(HUD_LAYOUT.crosshair);
  drawResourcePanel(HUD_LAYOUT.resourcePnl);
  drawTelemetry(HUD_LAYOUT.telemetry);
  if (HudState.freezeTag && HudState.frozen) drawFreezeTagStatus();
  drawCountdown();

  if (HudSettings.debug) {
    drawDebugCluster('ring', HUD_LAYOUT.ring);
    drawDebugCluster('matchHeader', HUD_LAYOUT.matchHeader);
    drawDebugCluster('centerStatus', HUD_LAYOUT.centerStatus);
    drawDebugCluster('crosshair', HUD_LAYOUT.crosshair);
    drawDebugCluster('resourcePnl', HUD_LAYOUT.resourcePnl);
    drawDebugCluster('telemetry', HUD_LAYOUT.telemetry);
    ctx.fillStyle = 'rgba(0,0,0,0.5)';
    ctx.fillRect(0, 0, 240, 80 * canvasScale);
    ctx.fillStyle = '#aaa';
    ctx.font = (10 * canvasScale) + 'px monospace';
    ctx.textAlign = 'left';
    ctx.textBaseline = 'top';
    ctx.fillText('Canvas HUD - Phase 1-8', 4, 4);
    ctx.fillText('Viewport: ' + viewportW + 'x' + viewportH + ' scale:' + canvasScale.toFixed(3), 4, 18 * canvasScale + 4);
    ctx.fillText('Assets: ' + (AssetLoader.loaded ? 'loaded' : 'loading'), 4, 36 * canvasScale + 4);
    ctx.fillText('FPS: ' + fps.toFixed(0), 4, 54 * canvasScale + 4);
  }
}

// Retain each widget in a small native-density canvas. WebCore's damage and
// texture sub-upload paths can then update just that widget, including clearing
// its old transparent pixels. The decorative ring stays in the base canvas.
var hudLayers = {};
var hudLayerSettings = '';
var hudBaseKey = '';

function invalidateHudLayers() {
  hudBaseKey = '';
  staticBgDirty = true;
  Object.keys(hudLayers).forEach(function (name) { hudLayers[name].key = ''; });
}

function setHudLayersVisible(visible) {
  Object.keys(hudLayers).forEach(function (name) {
    var style = hudLayers[name].canvas.style;
    var display = visible && (!HudState.countdownOnly || name === 'countdown') ? 'block' : 'none';
    if (style.display !== display) style.display = display;
  });
}

function drawHudLayer(name, bounds, values, draw) {
  var x = Math.floor(bounds.x), y = Math.floor(bounds.y);
  var w = Math.max(1, Math.ceil(bounds.x + bounds.w) - x);
  var h = Math.max(1, Math.ceil(bounds.y + bounds.h) - y);
  var key = JSON.stringify([x, y, w, h, dpr, values]);
  var layer = hudLayers[name];
  if (!layer) {
    var element = document.createElement('canvas');
    element.id = 'hud-' + name;
    element.style.pointerEvents = 'none';
    document.body.appendChild(element);
    layer = hudLayers[name] = { canvas: element, ctx: element.getContext('2d'), key: '' };
  }
  if (layer.key === key) return;
  layer.key = key;
  var element = layer.canvas;
  var pixelW = Math.round(w * dpr), pixelH = Math.round(h * dpr);
  if (element.width !== pixelW || element.height !== pixelH) {
    element.width = pixelW;
    element.height = pixelH;
  }
  element.style.left = x + 'px';
  element.style.top = y + 'px';
  element.style.width = w + 'px';
  element.style.height = h + 'px';
  var baseContext = ctx;
  ctx = layer.ctx;
  ctx.save();
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, pixelW, pixelH);
  ctx.setTransform(dpr, 0, 0, dpr, -x * dpr, -y * dpr);
  draw();
  ctx.restore();
  ctx = baseContext;
}

function render() {
  resizeCanvas();
  if (!allReady()) return;
  var settingsKey = JSON.stringify([HudSettings, HudState.visible, HudState.countdownOnly, HUD_LAYOUT]);
  if (settingsKey !== hudLayerSettings) {
    hudLayerSettings = settingsKey;
    invalidateHudLayers();
  }
  setHudLayersVisible(HudState.visible && !HudSettings.debug);
  if (HudSettings.debug) { renderFull(); return; }
  updateHpShake(performance.now());
  var baseKey = JSON.stringify([canvas.width, canvas.height, HudState.visible, HudState.countdownOnly, HudSettings.showDecorativeRing, HudSettings.hudScale]);
  if (hudBaseKey !== baseKey) {
    hudBaseKey = baseKey;
    ctx.clearRect(0, 0, viewportW, viewportH);
    if (HudState.visible && !HudState.countdownOnly && HudSettings.showDecorativeRing) {
      ensureStaticBg();
      ctx.drawImage(staticBgCanvas, 0, 0, viewportW, viewportH);
    }
  }
  if (!HudState.visible) return;
  updateCountdownAnimation(performance.now());
  var s = canvasScale;
  if (HudState.countdownOnly) {
    drawCountdownLayer();
    return;
  }
  function layoutBounds(name, padding) {
    var r = calcAnchorPos(HUD_LAYOUT[name]);
    padding = (padding || 4) * s;
    return { x: r.x - padding, y: r.y - padding, w: r.w + 2 * padding, h: r.h + 2 * padding };
  }
  drawHudLayer('speed', {x: viewportW / 2 - 65 * s, y: 900 * s, w: 130 * s, h: 56 * s},
    [HudSettings.showDecorativeRing, Math.min(999, Math.max(0, Math.floor(HudState.speed)))],
    function () { drawDecorativeRing(HUD_LAYOUT.ring); });
  drawHudLayer('match', {x: 0, y: 0, w: viewportW, h: calcAnchorPos(HUD_LAYOUT.matchHeader).h + 4 * s},
    [HudState.duelWarmup, HudState.archstiletto, HudState.archPhase, HudState.bossHealth,
      HudState.bossHealthMax, Math.ceil(HudState.bossTimeRemaining), HudState.challengersAlive,
      HudState.captureOpen, HudState.captureProgress, HudState.captureSide, HudState.captureContested,
      HudState.bossInstall, HudState.bossInstallMode, Math.ceil(HudState.bossInstallTime), Math.floor(HudState.bossRage),
      HudState.matchTimeSeconds, HudState.playerOne, HudState.playerTwo,
      (Math.round(HudState.playerOne.health) === 1 || Math.round(HudState.playerTwo.health) === 1) ? hpLowPulse : -1],
    function () { drawMatchHeader(HUD_LAYOUT.matchHeader); });
  drawHudLayer('center', layoutBounds('centerStatus', 104),
    [HudState.healthVisualState, HudState.health, HudState.healthMax, hpShakeOx, hpShakeOy,
      hpShakeFlashRed, hpShakeTimer > 0, HudState.healthVisualState === 'low' ? hpLowPulse : -1,
      HudState.hero, HudState.ammoCurrent, HudState.ammoMax,
      HudState.abilityCharges, HudState.abilityChargeMax, HudState.abilityCooldown, HudState.reloadSeconds.toFixed(1),
      Math.floor(HudState.abilityStored * 100)],
    function () { drawCenterStatus(HUD_LAYOUT.centerStatus); });
  drawHudLayer('crosshair', layoutBounds('crosshair', 4 + 50 * Math.max(0, HudSettings.crosshairScale - 1)),
    [], function () { drawCrosshair(HUD_LAYOUT.crosshair); });
  drawHudLayer('resource', {x: 0, y: 865 * s, w: 560 * s, h: 150 * s},
    [HudState.resource, HudState.resourceMax, HudState.resourceType, HudState.resourceCount, HudState.resourceAtMax, HudState.bossInstallMode], function () { drawResourcePanel(HUD_LAYOUT.resourcePnl); });
  drawHudLayer('telemetry', layoutBounds('telemetry'), HudState.cooldowns,
    function () { drawTelemetry(HUD_LAYOUT.telemetry); });
  drawHudLayer('freeze', {x: viewportW / 2 - 344 * s, y: viewportH * 0.76 - 34 * s, w: 688 * s, h: 103 * s},
    [HudState.freezeTag, HudState.frozen, HudState.thawPercent, HudState.freezeSuddenDeath],
    function () { if (HudState.freezeTag && HudState.frozen) drawFreezeTagStatus(); });
  drawCountdownLayer();
}

// ============================================================
// FTE Engine Bridge
// ============================================================
function fteQuery(cmd) {
  if (typeof fte_query !== 'function') return null;
  try { return fte_query(cmd); } catch (e) { return null; }
}

function cvarNum(name, fallback) {
  var raw = fteQuery('cvar:' + name);
  if (raw === '' || raw == null) raw = fteQuery('get_cvar ' + name);
  var n = parseFloat(raw);
  return isNaN(n) ? fallback : n;
}

function queryHud() {
  var raw = fteQuery('gethud');
  if (!raw) {
    raw = fteQuery('getstats');
    if (!raw) return null;
    try {
      var stats = JSON.parse(raw);
      return { health: typeof stats[0] === 'number' ? stats[0] : 100, ammo: typeof stats[3] === 'number' ? stats[3] : 0, ammoCurrent: 0, ammoMax: 0, timer: '00:00', speed: 0, charges: 0, scoreLeft: 0, scoreRight: 0, player1: '', player2: '' };
    } catch (e) { return null; }
  }
  try { return JSON.parse(raw); } catch (e) { return null; }
}

function applyHudData(data) {
  if (!data) return;
  HudState.duelWarmup = data.duelWarmup === true;
  if (typeof data.health === 'number') {
    if (_prevHudHealth != null && data.health < _prevHudHealth) startHpShake();
    HudState.health = data.health;
    _prevHudHealth = data.health;
  }
  if (typeof data.healthMax === 'number') HudState.healthMax = Math.max(1, data.healthMax);
  if (typeof data.ammoCurrent === 'number') HudState.ammoCurrent = Math.max(0, Math.round(data.ammoCurrent));
  if (typeof data.ammoMax === 'number') HudState.ammoMax = Math.max(0, Math.round(data.ammoMax));
  else if (typeof data.ammo === 'number') HudState.ammoMax = Math.max(0, Math.round(data.ammo));
  if (typeof data.charges === 'number') HudState.abilityCharges = Math.max(0, Math.min(HudState.abilityChargeMax, Math.round(data.charges)));
  if (data.timer) {
    var parts = data.timer.split(':');
    HudState.matchTimeSeconds = parseInt(parts[0]) * 60 + parseInt(parts[1]);
  }
  if (typeof data.speed === 'number') HudState.speed = data.speed;
  if (data.scoreLeft != null) HudState.playerOne.score = data.scoreLeft;
  if (data.scoreRight != null) HudState.playerTwo.score = data.scoreRight;
  // Groove state travels through the supported gethud/native-push bridge.
  if (typeof data.resource === 'number' && typeof data.resourceMax === 'number') {
    HudState.resourceType = data.groove === 0 ? 'drive' : (data.groove === 2 ? 'rage' : 'ex');
    HudState.resourceMax = Math.max(1, data.resourceMax);
    HudState.resource = Math.max(0, Math.min(HudState.resourceMax, data.resource));
    HudState.resourceAtMax = HudState.resource >= HudState.resourceMax;
    HudState.resourceCount = HudState.resourceAtMax ? 1 : 0;
  }
  if (data.reload != null) HudState.reloadSeconds = Math.max(0, Number(data.reload) || 0);
  if (data.player1 != null) HudState.playerOne.name = data.player1;
  if (data.player2 != null) HudState.playerTwo.name = data.player2;
  var hpRound = Math.round(HudState.health);
  if (hpRound <= 0) HudState.healthVisualState = 'dead';
  else if (hpRound === 1) HudState.healthVisualState = 'low';
  else HudState.healthVisualState = 'normal';
}

window.WebCoreHud_Receive = function (data) {
  applyHudData(data);
};

function applyArenaHudData(arena) {
  var countdown = arena && arena.active ? Math.max(0, Math.round(Number(arena.countdown) || 0)) : 0;
  if (countdown !== HudState.countdown) {
    HudState.countdown = countdown;
    countdownStartedAt = -1;
  }
  HudState.countdownStep = Math.max(0.05, Number(arena && arena.countdownStep) || 1);
  // Only the HUD host sets this lane; getarena polling preserves its choice.
  if (arena && typeof arena.countdownOnly === 'boolean') HudState.countdownOnly = arena.countdownOnly;
  // local.hero is the queued menu pick, which can change before respawn.
  // Boss-only pushes and transient entity gaps omit spawnedHero.
  var spawnedHero = arena && arena.local && arena.local.spawnedHero;
  if (typeof spawnedHero === 'string' && spawnedHero) {
    if (HudState.hero !== spawnedHero.toLowerCase().replace(/^hero_/, '')) HudState.abilityCooldown = 0;
    HudState.hero = spawnedHero.toLowerCase().replace(/^hero_/, '');
    if (typeof arena.local.abilityCooldown === 'number') {
      HudState.abilityCooldown = Math.max(0, arena.local.abilityCooldown);
    }
    if (HudState.hero === 'juliet' && typeof arena.local.shotPercent === 'number')
      HudState.ammoCurrent = arena.local.shotPercent;
    HudState.abilityStored = Math.max(0, Math.min(1, Number(arena.local.abilityStored) || 0));
  }
  // The native plugin exposes getarena, not arbitrary cvar reads.
  HudState.archstiletto = !!(arena && arena.active && arena.mode === 'archstiletto');
  HudState.archPhase = HudState.archstiletto ? arena.phase : 'WARMUP';
  var boss = HudState.archstiletto && arena.boss ? arena.boss : {};
  HudState.bossHealth = Math.max(0, Number(boss.health) || 0);
  HudState.bossHealthMax = Math.max(1, Number(boss.maxHealth) || 100);
  HudState.challengersAlive = Math.max(0, Math.round(Number(boss.challengersAlive) || 0));
  HudState.bossTimeRemaining = Math.max(0, Number(boss.timeRemaining) || 0);
  HudState.captureOpen = !!Number(boss.captureOpen);
  HudState.captureProgress = Number(boss.captureProgress) || 0;
  HudState.captureSide = Number(boss.captureSide) || 0;
  HudState.captureContested = !!Number(boss.captureContested);
  // Boss Installs: active kind (1 Rage, 2 Vanish), countdown pick, timer, Rage meter.
  HudState.bossInstall = Math.max(0, Math.round(Number(boss.install) || 0));
  HudState.bossInstallMode = Math.max(0, Math.round(Number(boss.installMode) || 0));
  HudState.bossInstallTime = Math.max(0, Number(boss.installTime) || 0);
  HudState.bossRageMax = Math.max(1, Number(boss.rageMax) || 100);
  HudState.bossRage = Math.max(0, Math.min(HudState.bossRageMax, Number(boss.rage) || 0));
  var players = arena && arena.hudPlayers;
  if (players && players.length) {
    var targets = [HudState.playerOne, HudState.playerTwo];
    for (var i = 0; i < targets.length && i < players.length; i++) {
      var source = players[i];
      if (!source) continue;
      if (source.name != null && source.name !== '') targets[i].name = source.name;
      targets[i].gaugeType = 'ex';
      targets[i].gaugeMax = Math.max(1, Number(source.gaugeMax) || 1);
      targets[i].gaugeValue = Math.max(0, Math.min(targets[i].gaugeMax, Number(source.gaugeValue) || 0));
      targets[i].healthMax = Math.max(1, Number(source.healthMax) || 1);
      targets[i].health = Math.max(0, Math.min(targets[i].healthMax, Number(source.health) || 0));
    }
  }
}

// Native push avoids synchronous queries from animation callbacks outside
// the host update window. The normal gethud push still supplies personal HUD.
window.WebCoreHud_ReceiveArena = function (arena) {
  applyArenaHudData(arena);
};

function refreshState() {
  applyHudData(queryHud());
  var arena = null;
  try { arena = JSON.parse(fteQuery('getarena') || 'null'); } catch (e) {}
  if (arena) applyArenaHudData(arena);
  HudState.freezeTag = !!(arena && arena.active && arena.mode === 'freezetag');
  HudState.frozen = !!(HudState.freezeTag && arena.local && arena.local.frozen);
  HudState.thawPercent = HudState.freezeTag && arena.local ? Math.max(0, Math.min(100, Number(arena.local.thawPercent) || 0)) : 0;
  HudState.freezeSuddenDeath = !!(HudState.freezeTag && arena.phase === 'SUDDEN DEATH');


  var clip = cvarNum('webcore_hud_clip', -1);
  var reserve = cvarNum('webcore_hud_ammo_max', -1);
  if (clip >= 0) HudState.ammoCurrent = Math.round(clip);
  if (reserve >= 0) HudState.ammoMax = Math.round(reserve);

  HudState.reloadSeconds = Math.max(0, cvarNum('webcore_hud_reload', HudState.reloadSeconds));

  HudState.cooldowns = [];
  for (var i = 0; i < 3; i++) {
    var cd = cvarNum('webcore_hud_cooldown_' + i, -1);
    if (cd >= 0) HudState.cooldowns.push({ id: 'cd' + i, value: cd, maximum: 10, ready: cd <= 0, visible: true });
  }

}

// ============================================================
// Init ? wait for fonts + assets (like ql-menu)
// ============================================================
var hudFontReady = false;
if (document.fonts && document.fonts.load) {
  Promise.all([
    document.fonts.load('12px "04b09"'),
    document.fonts.load('12px "Helvetica Neue 97 Black Condensed"'),
    document.fonts.load('12px "Helvetica Neue 97 Black Condensed Oblique"'),
    document.fonts.load('12px "Iosevka Charon Mono Bold"'),
    document.fonts.load('12px "Iosevka Charon Mono Medium"'),
    document.fonts.load('12px "Trade Gothic Next LT Pro BdCn"'),
  ]).then(function () { hudFontReady = true; })
    .catch(function () { hudFontReady = true; });
} else {
  hudFontReady = true;
}

function allReady() {
  return AssetLoader.loaded && hudFontReady;
}

function boot() {
  resizeCanvas();
  refreshState();
  if (!allReady()) { setTimeout(boot, 16); return; }
  render();
}

AssetLoader.load(function (missing) {
  if (missing.length > 0) {
    if (HudSettings.debug) console.warn('Canvas HUD: missing assets:', missing);
  }
  // trigger first render if already booted
  if (hudFontReady) render();
});

window.addEventListener('resize', function () { resizeCanvas(); });

boot();
(function tick(now) {
  frameCount++;
  if (!lastFpsTime) lastFpsTime = now;
  if (now - lastFpsTime >= 1000) {
    fps = frameCount * 1000 / (now - lastFpsTime);
    frameCount = 0;
    lastFpsTime = now;
  }
  refreshState();
  render();
  requestAnimationFrame(tick);
})(performance.now());

/* Inside the existing letterboxed HUD canvas. */
function drawFreezeTagStatus() {
  var s = canvasScale;
  var x = viewportW * 0.5;
  var y = viewportH * 0.76;
  var title = 'FROZEN';
  var hint = HudState.freezeSuddenDeath ? 'No thawing in sudden death' : 'Teammate rescue: ' + Math.floor(HudState.thawPercent) + '%';
  ctx.save();
  ctx.fillStyle = 'rgba(10,24,36,0.8)';
  ctx.fillRect(x - 340 * s, y - 30 * s, 680 * s, 95 * s);
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillStyle = '#e6f2ff';
  ctx.font = Math.round(30 * s) + 'px "standard_07_57"';
  ctx.fillText(title, x, y);
  ctx.font = Math.round(18 * s) + 'px "standard_07_57"';
  ctx.fillText(hint, x, y + 34 * s);
  if (!HudState.freezeSuddenDeath) {
    ctx.fillStyle = '#e6f2ff';
    ctx.fillRect(x - 340 * s, y + 61 * s, 680 * s * HudState.thawPercent / 100, 4 * s);
  }
  ctx.restore();
}
