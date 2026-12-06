/* Figma TwV4BjYuoh7tbV28O6NP2I / 183:264 and 186:385, 1024 x 768 coordinates.
 * Canvas 2D keeps this screen compatible with the in-process WebCore renderer.
 * All actions and snapshots belong to app.js; this module only presents them.
 */
window.createArenaEntry = function (ctx, load, hit, action, invalidate) {
  "use strict";
  const packed = window.ARENA_ENTRY_ASSETS || {};
  const art = {};
  Object.keys(packed).forEach(function (name) {
    if (name !== "name-font") art[name] = load(packed[name]);
  });

  // Use the shipped condensed Trade Gothic without introducing CSS @font-face.
  let nameFont = '"TradeGothicW02-BoldCn20", "Arial Narrow", sans-serif';
  if (window.FontFace && document.fonts && packed["name-font"]) {
    const face = new FontFace("Arena Player Name", 'url("' + packed["name-font"] + '")');
    face.load().then(function (loaded) {
      document.fonts.add(loaded);
      nameFont = '"Arena Player Name", "TradeGothicW02-BoldCn20", sans-serif';
      invalidate();
    }).catch(function () { /* Registered native font remains the fallback. */ });
  }

  function image(name, x, y, w, h, alpha) {
    const img = art[name];
    if (!img || !img.complete || !img.naturalWidth) return;
    ctx.save();
    ctx.globalAlpha = alpha == null ? 1 : alpha;
    ctx.drawImage(img, x, y, w, h);
    ctx.restore();
  }

  function rounded(x, y, w, h, r) {
    ctx.beginPath();
    ctx.moveTo(x + r, y);
    ctx.arcTo(x + w, y, x + w, y + h, r);
    ctx.arcTo(x + w, y + h, x, y + h, r);
    ctx.arcTo(x, y + h, x, y, r);
    ctx.arcTo(x, y, x + w, y, r);
    ctx.closePath();
  }

  function label(value, x, baseline, size, color, align, maxWidth, family, weight) {
    // Escape server color markup for the same plain-name presentation as Figma.
    let str = String(value == null ? "" : value).replace(/\^[0-9]/g, "");
    ctx.save();
    ctx.font = (weight || 400) + " " + size + "px " + (family || '"standard_07_57", monospace');
    ctx.textAlign = align || "left";
    ctx.textBaseline = "alphabetic";
    ctx.fillStyle = color || "#d9d9d9";
    if (maxWidth && ctx.measureText(str).width > maxWidth) {
      while (str.length && ctx.measureText(str + "...").width > maxWidth) str = str.slice(0, -1);
      str += "...";
    }
    ctx.fillText(str, x, baseline);
    ctx.restore();
  }

  function button(id, title, x, y, w, h, primary, hover, selected) {
    // The shared input system uses QL's 640 x 480 virtual coordinates.
    const hot = hit(id, x * 0.625, y * 0.625, w * 0.625, h * 0.625, function () { action(id); });
    const active = hot || hover === id || selected;
    ctx.fillStyle = primary ? (active ? "#ffffff" : "#d9d9d9") : (active ? "#555b62" : "#383838");
    ctx.fillRect(x, y, w, h);
    ctx.lineWidth = 3;
    ctx.strokeStyle = primary || active ? "#ffffff" : "#727272";
    ctx.strokeRect(x + 1.5, y + 1.5, w - 3, h - 3);
    const size = primary ? 36 : 24;
    label(title, x + w / 2, y + (h + size * 0.875) / 2, size,
      primary ? "#1e1e1e" : "#d9d9d9", "center", w - 18);
  }

  // Figma's static concentric shader, evaluated once on the CPU. Its parameters
  // are shape=circle, ringCount=2, falloff=.6, center=(100%,50%), radius=50%.
  // Cache the alpha field so the CPU menu doesn't evaluate it every frame.
  const rings = document.createElement("canvas");
  rings.width = 831;
  rings.height = 158;
  const ringCtx = rings.getContext("2d");
  const pixels = ringCtx.createImageData(rings.width, rings.height);
  function smooth(a, b, x) {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
  }
  for (let y = 0; y < rings.height; y++) {
    for (let x = 0; x < rings.width; x++) {
      const px = (x + 0.5 - rings.width) / rings.height;
      const py = (y + 0.5 - rings.height / 2) / rings.height;
      const distance = Math.sqrt(px * px + py * py);
      const position = (distance * 2) % 1;
      const blend = Math.min(3 * (Math.abs(px) + Math.abs(py)) / (Math.max(distance, 0.0001) * rings.height), 0.2499);
      const band = smooth(0, blend, position) * (1 - smooth(0.5 - blend, 0.5, position));
      const i = (y * rings.width + x) * 4;
      pixels.data[i] = pixels.data[i + 1] = pixels.data[i + 2] = 255;
      pixels.data[i + 3] = Math.round(255 * band * Math.exp(-distance * 0.6));
    }
  }
  ringCtx.putImageData(pixels, 0, 0);

  const symbol = document.createElement("canvas");
  symbol.width = 217;
  symbol.height = 326;
  let symbolReady = false;
  function arenaSymbol() {
    if (!symbolReady && ["arena-symbol.png", "slot.svg"].every(function (name) {
      return art[name] && art[name].complete && art[name].naturalWidth > 0;
    })) {
      const symbolCtx = symbol.getContext("2d");
      symbolCtx.drawImage(art["arena-symbol.png"], 0, 25.48, 216.021, 274.734);
      symbolCtx.drawImage(art["slot.svg"], 60.93, 0, 93.055, 93.055);
      symbolCtx.drawImage(art["slot.svg"], 60.93, 232.64, 93.055, 93.055);
      symbolReady = true;
    }
    ctx.save();
    ctx.globalAlpha = 0.57;
    ctx.drawImage(symbol, 157, 265);
    ctx.restore();
  }

  function paintHeader() {
    // Repeated, rotated logo exports sit beneath the blue-gray header glaze.
    for (let group = 0; group < 2; group++) {
      const x = 365 + group * 272;
      [26.95, 118.62, 210.02].forEach(function (offset, i) {
        ctx.save();
        ctx.translate(x + offset + 65.563, 94.39);
        ctx.rotate(Math.PI / 2);
        image("logo-frame-" + (3 - i) + ".svg", 0, 0, 147.795, 65.563, 0.46 * 0.35);
        ctx.restore();
      });
      [0, 91.67, 183.05].forEach(function (offset) {
        ctx.save();
        ctx.translate(x + offset + 49.728, 96.06);
        ctx.rotate(Math.PI / 2);
        image("tomboy-logo.png", 0, 0, 135.571, 49.728, 0.46 * 0.35);
        ctx.restore();
      });
    }
    ctx.save();
    ctx.globalAlpha = 0.69 * 0.13;
    ctx.drawImage(rings, 95, 83);
    ctx.globalAlpha = 0.69;
    const tint = ctx.createLinearGradient(95, 162, 926, 109);
    tint.addColorStop(0.038, "#516678");
    tint.addColorStop(1, "rgba(150,190,222,0)");
    ctx.fillStyle = tint;
    ctx.fillRect(95, 83, 831, 158);
    ctx.fillStyle = "#000";
    ctx.fillRect(95, 236, 831, 5);
    ctx.restore();
  }

  const headerCanvas = document.createElement("canvas");
  headerCanvas.width = 831;
  headerCanvas.height = 158;
  let headerKey = "";
  function header() {
    const key = ["logo-frame-1.svg", "logo-frame-2.svg", "logo-frame-3.svg", "tomboy-logo.png"]
      .map(name => art[name] && art[name].naturalWidth || 0).join(",");
    if (key !== headerKey) {
      const target = ctx;
      ctx = headerCanvas.getContext("2d");
      ctx.clearRect(0, 0, 831, 158);
      ctx.save();
      ctx.translate(-95, -83);
      paintHeader();
      ctx.restore();
      ctx = target;
      headerKey = key;
    }
    ctx.drawImage(headerCanvas, 95, 83);
  }

  function playerPlate(name, second) {
    const y = second ? 433 : 351;
    if (!second) {
      image("player-plate.png", 287, y, 256, 75);
    } else {
      // Same plate geometry with the lower slot's lavender fill and bottom corners.
      ctx.save();
      rounded(287, y, 256, 75, 12);
      ctx.fillStyle = "#1e1e1e";
      ctx.fill();
      ctx.fillRect(287, y, 256, 12);
      rounded(293, y + 6, 244, 63, 6);
      ctx.clip();
      ctx.fillStyle = "#a7a4ff";
      ctx.fillRect(293, y + 6, 244, 63);
      ctx.fillStyle = "rgba(92,76,255,0.25)";
      for (let stripe = y + 10; stripe < y + 69; stripe += 11) ctx.fillRect(293, stripe, 244, 4);
      ctx.restore();
    }
    ctx.fillStyle = "#d9d9d9";
    ctx.fillRect(303.52, y + 10.87, 222.97, 26.63);
    label(name || "Waiting for player", 315.44, y + 32, 24, "#000", "left", 199, nameFont);
  }

  const heroNames = { hero_collier: "Collier", hero_vagrant: "Vagrant", hero_archstiletto: "Archstiletto", hero_juliet: "Juliet" };
  let pickerVisible = false;
  let draftHero = "";
  let lastPreview = "";
  let confirmAfter = 0;

  function preview(hero) {
    const idle = String(hero && hero.idle || "0").split(",")[0];
    const request = hero && hero.model ? hero.id + ":" + hero.model + ":" + idle : "clear";
    if (request !== lastPreview) {
      action("preview:" + request);
      lastPreview = request;
    }
  }

  function characterSelect(a, hover, message) {
    const heroes = (Array.isArray(a.heroes) ? a.heroes : []).filter(function (h) {
      return Object.prototype.hasOwnProperty.call(heroNames, h.id);
    }).slice(0, 4);
    if (!pickerVisible || !heroes.some(function (h) { return h.id === draftHero; })) {
      const current = heroes.find(function (h) { return h.id === a.local.hero; });
      draftHero = (current || heroes[0] || {}).id || "";
      confirmAfter = 0;
    }
    pickerVisible = true;
    const selected = heroes.find(function (h) { return h.id === draftHero; });
    preview(selected);
    ctx.save();
    ctx.scale(0.625, 0.625);
    rounded(111, 97, 802, 525, 12);
    ctx.fillStyle = "#686868";
    ctx.fill();
    ctx.save();
    rounded(119.02, 102.25, 785.96, 514.5, 12);
    ctx.fillStyle = "#383838";
    ctx.fill();
    ctx.clip();
    // The exported artwork is a shared placeholder. The engine draws the live
    // selected model in Figma's separate (543,56,438,614) 3dviewport afterward.
    image("character-backdrop.png", 479, 199, 525, 569);
    ctx.save();
    ctx.beginPath();
    ctx.rect(95, 83, 831, 116);
    ctx.clip();
    header();
    ctx.restore();
    ctx.fillStyle = "rgba(0,0,0,0.69)";
    ctx.fillRect(119, 194, 786, 5);
    label(a.mode === "archstiletto" ? "ARCHSTILETTO" : a.mode === "freezetag" ? "FREEZE TAG" : "DUEL", 136, 149, 32);
    image("character-breadcrumb.png", a.mode === "archstiletto" ? 390 : a.mode === "freezetag" ? 325 : 225, 117, 19.5, 36);
    label("Character Select", a.mode === "archstiletto" ? 430 : a.mode === "freezetag" ? 365 : 265, 152, 40);

    heroes.forEach(function (hero, i) {
      const x = 143 + i % 2 * 151.2;
      const y = 219 + Math.floor(i / 2) * 67.2;
      const id = "pick:" + hero.id;
      const hot = hit(id, x * 0.625, y * 0.625, 132 * 0.625, 48 * 0.625, function () {
        draftHero = hero.id;
        confirmAfter = 0;
        preview(hero);
      });
      const active = hero.id === draftHero;
      if (active || hot) {
        ctx.fillStyle = active ? "#542e42" : "#494949";
        ctx.fillRect(x, y, 132, 48);
      }
      const border = ctx.createLinearGradient(0, y, 0, y + 48);
      border.addColorStop(0.226, active ? "#ff73bb" : hot ? "#d9d9d9" : "#5c5c5c");
      border.addColorStop(1, active ? "#b60060" : hot ? "#777777" : "#424242");
      ctx.strokeStyle = border;
      ctx.lineWidth = 3.6;
      ctx.strokeRect(x + 1.8, y + 1.8, 128.4, 44.4);
      label(hero.id === "hero_juliet" ? "JULIET" : heroNames[hero.id], x + 66, y + 33.6, 19.2, "#d9d9d9", "center", 122);
    });

    const enabled = !!selected && performance.now() >= confirmAfter;
    const hotConfirm = enabled && hit("confirmHero", 146 * 0.625, 484 * 0.625, 273 * 0.625, 66.662 * 0.625, function () {
      if (performance.now() < confirmAfter) return;
      if (action("hero:" + draftHero)) {
        confirmAfter = performance.now() + 750;
        setTimeout(invalidate, 750);
      }
    });
    ctx.fillStyle = enabled ? hotConfirm ? "#ff2697" : "#f5007f" : "#6b4c5c";
    ctx.fillRect(146, 484, 273, 66.662);
    const confirmBorder = ctx.createLinearGradient(0, 484, 0, 551);
    confirmBorder.addColorStop(0.226, enabled ? "#ff73bb" : "#927181");
    confirmBorder.addColorStop(1, "#662e4b");
    ctx.strokeStyle = confirmBorder;
    ctx.lineWidth = 6;
    ctx.strokeRect(149, 487, 267, 60.662);
    label("CONFIRM", 282.5, 535, 36, "#fff", "center");
    if (!heroes.length) label("No heroes available", 143, 374, 20, "#d9d9d9");
    ctx.restore();

    const backHot = hit("returnToQueue", 248 * 0.625, 562 * 0.625, 230 * 0.625, 37 * 0.625, function () {
      preview(null);
      action("returnToQueue");
    });
    ctx.fillStyle = backHot ? "#fff" : "#d9d9d9";
    ctx.fillRect(248, 562, 230, 37);
    const backBorder = ctx.createLinearGradient(0, 562, 0, 599);
    backBorder.addColorStop(0.226, "#fff");
    backBorder.addColorStop(1, "#666");
    ctx.strokeStyle = backBorder;
    ctx.lineWidth = 3;
    ctx.strokeRect(249.5, 563.5, 227, 34);
    label("RETURN TO QUEUE", 363, 591, 24, "#1e1e1e", "center", 222);
    // Use a wide, heavy system face until the bespoke display face ships.
    const title = selected ? heroNames[selected.id] : "";
    ctx.save();
    ctx.translate(911, 617);
    ctx.font = '900 64px "Arial Black", Arial, sans-serif';
    ctx.scale(Math.min(1.14, 415 / Math.max(1, ctx.measureText(title).width)), 1);
    label(title, 0, 0, 64, "rgba(70,70,70,0.68)", "right", 0, '"Arial Black", Arial, sans-serif', 900);
    ctx.restore();
    hit("close", 810 * 0.625, 623 * 0.625, 106 * 0.625, 44 * 0.625, function () { action("close"); });
    image("back.png", 818, 638, 54, 22, hover === "close" ? 1 : 0.8);
    image("key-esc.png", 872, 623, 44, 44, hover === "close" ? 1 : 0.8);
    if (message) label(message, 512, 702, 18, "#d9d9d9", "center", 780);
    ctx.restore();
  }

  return {
    draw: function (snapshot, hover, message) {
      const a = snapshot || {};
      const local = a.local || {};
      const state = Number(local.state || 0);
      const needsHero = !!local.needsHero;
      if (a.active && needsHero) {
        characterSelect(a, hover, message);
        return;
      }
      if (pickerVisible) {
        preview(null);
        pickerVisible = false;
      }
      const canReady = state === 0 && !!local.hero && !needsHero;
      const players = Array.isArray(a.players) ? a.players : [];
      ctx.save();
      ctx.scale(0.625, 0.625);
      rounded(111, 97, 802, 525, 12);
      ctx.fillStyle = "#686868";
      ctx.fill();
      ctx.save();
      rounded(119.02, 102.25, 785.96, 514.5, 12);
      ctx.fillStyle = "#383838";
      ctx.fill();
      ctx.clip();
      header();
      label(a.mode === "archstiletto" ? "ARCHSTILETTO" : a.mode === "freezetag" ? "FREEZE TAG" : "DUEL", 136, 154, 40);
      label(a.map || "Connecting...", 136, 210, 48, "#d9d9d9", "left", 744);
      arenaSymbol();
      playerPlate(players[0], false);
      playerPlate(players[1], true);
      if (!a.active) {
        label("Waiting for arena state...", 878, 290, 24, "#fff", "right", 312);
      } else {
        const count = Math.max(0, Math.floor(Number(a.readyCount) || 0));
        label(count + (count === 1 ? " player in queue" : " players in queue"), 878, 290, 24, "#fff", "right", 322);
        label(a.mode === "archstiletto" ? "1 vs many - 2 players to start" : a.mode === "freezetag" ? "2v2 - 4 players to start" : "---", 878, 321, a.mode === "duel" ? 24 : 20, "#fff", "right");
        label(a.phase || "WARMUP", 878, 356, 24, "#fff", "right", 312);
        label(a.round || "", 878, 389, 18, "#b8b8b8", "right", 312);
        if (state === 1 || state === 3) {
          button("choosehero", "CHOOSE HERO", 608, 475.34, 273, 66.66, true, hover);
          button("spectate", "LEAVE QUEUE", 665, 551, 216, 37, false, hover);
        } else if (canReady) {
          button("ready", "READY UP", 608, 426, 273, 66.66, true, hover);
          button("choosehero", "CHOOSE HERO", 665, 502, 216, 37, false, hover);
          button("spectate", "LEAVE QUEUE", 665, 551, 216, 37, false, hover);
        } else {
          button(state === 2 ? "play" : "join", "JOIN QUEUE", 608, 475.34, 273, 66.66, true, hover);
          button("spectate", "SPECTATE", 697, 551, 184, 37, false, hover);
        }
      }
      ctx.restore();
      hit("close", 810 * 0.625, 623 * 0.625, 106 * 0.625, 44 * 0.625, function () { action("close"); });
      image("back.png", 818, 638, 54, 22, hover === "close" ? 1 : 0.8);
      image("key-esc.png", 872, 623, 44, 44, hover === "close" ? 1 : 0.8);
      if (message) label(message, 512, 702, 18, "#d9d9d9", "center", 780);
      ctx.restore();
    }
  };
};
