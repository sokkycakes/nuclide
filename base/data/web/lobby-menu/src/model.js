// Normalize both the old name-array snapshot and the current session snapshot.
export function normalize(data) {
  if (!data || typeof data !== 'object') throw new Error('Invalid lobby state.');
  const players = (Array.isArray(data.players) ? data.players : []).filter(Boolean).map((p, i) => {
    if (typeof p === 'object') return p;
    const ready = p.indexOf('[READY]') === 0;
    const name = ready ? p.slice(7).trim() : p;
    return { seat: i, name, ready, connected: true, host: name === data.host };
  });
  const settings = data.settings || {};
  return {
    ...data, players, phase: String(data.phase || '').toUpperCase(),
    sessionId: data.sessionId || '', room: data.roomCode || data.room || '',
    localSeat: data.localSeat == null ? -1 : data.localSeat,
    max: data.max || 16, map: data.map || '',
    ruleset: settings.ruleset || data.ruleset || '',
    availableMaps: Array.isArray(data.availableMaps) ? data.availableMaps : [],
    startBlockedReason: data.startBlockedReason || '',
    serverType: settings.servertype || data.serverType || 'LISTEN SERVER',
    timelimit: settings.timelimit == null ? '' : settings.timelimit,
    fraglimit: settings.fraglimit == null ? '' : settings.fraglimit,
    // Host-local Duel round length (seconds, 0 = arena default); appended by the plugin.
    roundTime: data.roundTime == null ? '' : data.roundTime,
    // Host-local arena match win limit (0 = off); appended by the plugin.
    matchWinLimit: data.matchWinLimit == null ? '' : data.matchWinLimit,
    parallelPlay: settings.parallel_play === '1' || settings.parallel_play === 1 || settings.parallel_play === true,
    canLeave: data.canLeave !== false,
    canConfigure: !!(data.active && data.isHost && data.canChangeMap),
    canChat: !!data.canChat,
    chat: Array.isArray(data.chat) ? data.chat : [],
    network: data.network || data.transport || '',
    receivedAt: Date.now()
  };
}

export const EMPTY = normalize({ active: false, players: [] });
export function localPlayer(s) { return s.players.find(p => p.seat === s.localSeat); }
export function countdown(s) {
  if (s.phase !== 'COUNTDOWN') return '';
  const now = (s.serverTime || 0) + (Date.now() - s.receivedAt) / 1000;
  const seconds = Math.max(0, Math.ceil((s.countdownEnd || 0) - now));
  return seconds ? 'Starting in ' + seconds + '…' : 'Starting…';
}

export const RULESETS = [
  { id: 'DUEL', name: 'Duel', prefix: 'duel_' },
  { id: 'ARCHSTILETTO', name: 'Archstiletto', prefix: 'arch_' },
  { id: 'FREEZETAG', name: 'Freeze Tag', prefix: 'ft_' }
];
export function rulesetTitle(id) { const mode = RULESETS.find(m => m.id === id); return mode ? mode.name : id || '—'; }
export function eligibleMaps(s) {
  const mode = RULESETS.find(m => m.id === s.ruleset);
  if (!mode) return [];
  return [...new Set(s.availableMaps)].filter(id => typeof id === 'string' &&
    id.startsWith(mode.prefix) && id.replace(/\.map$/, '').length > mode.prefix.length && /^[a-z0-9_-]+(?:\.map)?$/.test(id) &&
    !/test|dev|prototype|incomplete/.test(id)).sort().map(id => ({ id, name: mapTitle(id) }));
}
export function mapTitle(id) {
  if (!id) return 'No eligible map';
  const raw = /\.map$/.test(id);
  const name = id.replace(/\.map$/, '').replace(/^(duel_|arch_|ft_)/, '').split(/[_-]/).map(word => word.charAt(0).toUpperCase() + word.slice(1)).join(' ');
  return name + (raw ? ' (.map)' : '');
}
