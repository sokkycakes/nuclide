'use strict';
const $ = id => document.getElementById(id);
const canvas = $('canvas');
let runtimeReady = false, starting = false, loaded = false, previousMenu = '', selected = '';
let build;
const logs = [];
function log(message) {
  logs.push(String(message));
  if (logs.length > 150) logs.shift();
  $('log').textContent = logs.join('\n');
}
function fail(message) {
  log(message);
  $('status').textContent = String(message);
  $('front').hidden = false;
  $('launch').hidden = false;
  $('pause').hidden = true;
  starting = false;
}
function command(text) {
  if (runtimeReady) Module.ccall('Stiletto_Command', null, ['string'], [text]);
}
function cvar(name) {
  return runtimeReady ? Module.ccall('Stiletto_Cvar', 'string', ['string'], [name]) : '';
}
function number(name, fallback = 0) {
  const value = cvar(name);
  return value === '' || !Number.isFinite(Number(value)) ? fallback : Number(value);
}
function arenaData() {
  try { return JSON.parse(cvar('webcore_arena_snapshot') || '{"active":false}'); }
  catch (_) { return {active: false}; }
}
function hudData() {
  const groove = number('webcore_hud_groove', 1);
  const resource = groove === 0 ? 'drive' : 'ex';
  return {
    health: number('webcore_hud_health'), healthMax: number('webcore_hud_health_max', 100),
    ammo: number('webcore_hud_ammo'), ammoCurrent: number('webcore_hud_clip'),
    ammoMax: number('webcore_hud_ammo_max'), charges: number('webcore_hud_charges'),
    timer: cvar('webcore_hud_timer') || '0:00', speed: number('webcore_hud_speed'),
    scoreLeft: number('webcore_hud_score_left'), scoreRight: number('webcore_hud_score_right'),
    player1: cvar('webcore_hud_player1'), player2: cvar('webcore_hud_player2'),
    duelWarmup: number('webcore_hud_duel_warmup') !== 0, groove,
    resource: number('webcore_hud_' + resource), resourceMax: number('webcore_hud_' + resource + '_max', groove === 0 ? 1000 : 100),
    reload: number('webcore_hud_reload')
  };
}
const heroes = ['hero_collier', 'hero_vagrant', 'hero_archstiletto', 'hero_juliet'];
function query(request) {
  if (request === 'gethud') return JSON.stringify(hudData());
  if (request === 'getarena') return JSON.stringify(arenaData());
  if (/^(?:cvar:|get_cvar )webcore_hud_[a-z0-9_]+$/.test(request)) return cvar(request.replace(/^(?:cvar:|get_cvar )/, ''));
  if (request.startsWith('arena_action:')) {
    const action = request.slice(13);
    const actions = {join:'cmd joinTeam 1', play:'cmd play', choosehero:'cmd choosehero', ready:'cmd ready',
      unready:'cmd notready', close:'webcore_closemenu', spectate:'cmd spectate\nwebcore_closemenu'};
    let text = actions[action];
    if (action.startsWith('hero:') && heroes.includes(action.slice(5))) text = 'cmd selecthero ' + action.slice(5);
    if (!text) return '{"ok":false}';
    command(text);
    return '{"ok":true}';
  }
  if (request === 'cbuf:webcore_closemenu') { command('webcore_closemenu'); return 'ok'; }
  if (/^localsound:misc\/menu[123](?:\.wav|\.ogg)?$/.test(request)) {
    command('play ' + request.slice(11).replace(/\.(wav|ogg)$/, '')); return 'ok';
  }
  return '';
}
window.Stiletto = {command, query, cvar};

// Explicit args prevent URL text from becoming engine commands.
var Module = window.Module = {
  canvas,
  arguments: ['-nohome', '-manifest', 'base.fmf', '+exec', 'web.cfg'],
  files: {},
  print: log, printErr: log,
  setStatus: message => { if (message) $('status').textContent = message; },
  onAbort: reason => fail('Engine stopped: ' + reason),
  onRuntimeInitialized: () => { runtimeReady = true; }
};
// FTE's document-level key handlers must not consume browser form controls.
for (const type of ['keydown', 'keyup', 'keypress']) {
  document.addEventListener(type, event => {
    if (event.target.matches('input,select,textarea,button') || event.target.isContentEditable)
      event.stopImmediatePropagation();
  }, true);
}
function lock() {
  canvas.focus();
  const result = canvas.requestPointerLock();
  if (result && result.catch) result.catch(error => log(error.message));
}
async function boot() {
  if (loaded) return;
  $('play').disabled = $('join').disabled = true;
  $('status').textContent = 'Loading game data…';
  const response = await fetch('stiletto.pk3');
  if (!response.ok) throw new Error('Game data download failed: HTTP ' + response.status);
  const packageData = await response.arrayBuffer();
  if (packageData.byteLength !== build.packageBytes) throw new Error('Game data is incomplete. Reload to retry.');
  Module.files = {
    'base.fmf': new TextEncoder().encode('FTEMANIFEST 1\nGAME quake\nGAMEDIR base\ndisablehomedir 1\n').buffer,
    'base/pak0.pk3': packageData
  };
  loaded = true;
  const script = document.createElement('script');
  script.src = 'ftewebgl.js';
  script.onerror = () => fail('Could not load the browser engine. Reload to retry.');
  document.body.appendChild(script);
  await new Promise((resolve, reject) => {
    const end = Date.now() + 90000;
    const check = () => {
      if (runtimeReady && cvar('web_menu')) resolve();
      else if (Date.now() > end) reject(new Error('Engine startup timed out. See the build log.'));
      else setTimeout(check, 100);
    };
    check();
  });
  $('hud').src = 'ui/hud/index.html';
  $('arena').src = 'ui/ql-menu/index.html?mode=arena';
  $('play').disabled = $('join').disabled = false;
}
async function startGame(server) {
  if (starting) return;
  starting = true;
  try {
    if (server) {
      if (!/^wss?:\/\/[a-zA-Z0-9.\-\[\]:/]+$/.test(server)) throw new Error('Enter a ws:// or wss:// server address.');
      if (location.protocol === 'https:' && !server.startsWith('wss://')) throw new Error('This HTTPS page requires a wss:// server.');
    }
    await boot();
    command('webcore_closemenu');
    if (server) command('connect ' + server);
    else {
      selected = $('map').value;
      if (!build.maps.includes(selected) || !/^[a-zA-Z0-9_.-]+$/.test(selected)) throw new Error('Invalid map selection.');
      const mode = selected.startsWith('arch_') ? 'archstiletto' : 'duel';
      command('disconnect\nset bot_enable 1\nset bot_minClients 2\nset bot_hero vagrant\nset bot_skill 2\nset bot_stiletto 1\nset maxclients 16\nset coop 0\nset deathmatch 1\nset teamplay 0\nset g_gametype ' + mode + '\nmap ' + selected);
    }
    $('front').hidden = true;
    $('status').textContent = 'Loading arena…';
  } catch (error) { fail(error.message); }
  finally { starting = false; }
}
$('play').onclick = () => startGame('');
$('join').onclick = () => startGame($('server').value.trim());
$('resume').onclick = () => {
  command('webcore_closemenu');
  // The command executes on the next engine frame. Capture only after it has
  // released menu input, while this click's user activation is still available.
  const deadline = performance.now() + 1000;
  const captureWhenClosed = () => {
    if (!cvar('web_menu')) lock();
    else if (performance.now() < deadline) requestAnimationFrame(captureWhenClosed);
  };
  requestAnimationFrame(captureWhenClosed);
};
$('choose').onclick = () => command('webcore_closemenu\nshowTeamSelectionMenu');
$('leave').onclick = () => command('disconnect\nmenu_webcore title');
$('capture-button').onclick = lock;
canvas.addEventListener('contextmenu', event => event.preventDefault());
setInterval(() => {
  if (!runtimeReady || starting) return;
  const active = !!Module.ccall('Stiletto_Active', 'number', [], []);
  const consoleOpen = !!Module.ccall('Stiletto_Console', 'number', [], []);
  const menu = cvar('web_menu');
  const arenaOpen = active && menu === 'arena' && !consoleOpen;
  $('arena').hidden = !arenaOpen;
  $('front').hidden = consoleOpen || (active && (!menu || menu === 'arena'));
  $('launch').hidden = active;
  $('pause').hidden = !active;
  $('hud').hidden = !active;
  $('capture').hidden = !active || !!menu || consoleOpen || document.pointerLockElement === canvas;
  if ((menu || consoleOpen) && document.pointerLockElement) document.exitPointerLock();
  if (arenaOpen && previousMenu !== menu) $('arena').contentWindow.focus();
  previousMenu = menu;
  const rect = cvar('web_hud_rect').split(' ').map(Number);
  const values = rect.length === 4 && rect.every(Number.isFinite) ? rect : [0,0,1,1];
  ['left', 'top', 'width', 'height'].forEach((key, i) => $('hud').style[key] = (100 * values[i]) + '%');
}, 50);
fetch('build.json').then(response => {
  if (!response.ok) throw new Error('Build manifest is missing.');
  return response.json();
}).then(data => {
  build = data;
  for (const map of data.maps) {
    const option = document.createElement('option');
    option.value = map;
    option.textContent = map.replace(/\.(ftew|bsp)$/, '').replace(/_/g, ' ');
    $('map').appendChild(option);
  }
  $('status').textContent = 'Ready · ' + Math.ceil(data.packageBytes / 1048576) + ' MB download on first launch';
  $('play').disabled = $('join').disabled = false;
}).catch(error => fail(error.message));
