import { h } from 'preact';
import { useState } from 'preact/hooks';
import { Button } from './Button';
import { eligibleMaps, RULESETS, rulesetTitle, localPlayer } from '../model';

function defaultRounds(ruleset) {
  return { DUEL: 'best of 3', FREEZETAG: 'best of 3', ARCHSTILETTO: 'one round per boss turn' }[ruleset] || 'mode rules';
}

export function SettingsDialog({ kind, snapshot: s, close, run, onReady }) {
  const [time, setTime] = useState(s.timelimit === '' ? 0 : s.timelimit);
  const [frags, setFrags] = useState(s.fraglimit === '' ? 0 : s.fraglimit);
  const [round, setRound] = useState(s.roundTime === '' ? 0 : s.roundTime);
  const [matchWins, setMatchWins] = useState(s.matchWinLimit === '' ? 0 : s.matchWinLimit);
  const isDuel = s.ruleset === 'DUEL';
  const title = { map: 'Choose map', ruleset: 'Choose ruleset', server: 'Server type', options: 'Lobby options' }[kind];
  const local = localPlayer(s);
  const choices = kind === 'map' ? eligibleMaps(s) : RULESETS;
  function choose(action) { if (run(action)) close(false); }
  const limitsValid = /^\d{1,3}$/.test(String(time)) && Number(time) <= 180
    && /^\d{1,2}$/.test(String(frags)) && /^\d{1,2}$/.test(String(matchWins))
    && (!isDuel || (/^\d{1,3}$/.test(String(round)) && Number(round) <= 600));
  function applyLimits() {
    if (!run('setlimits:' + Number(time) + ':' + Number(frags))) return;
    if (isDuel && !run('setroundtime:' + Number(round))) return;
    if (!run('setmatchwins:' + Number(matchWins))) return;
    close(false);
  }
  return <div id="view-settings" className="dialog-backdrop" role="dialog" aria-modal="true" aria-labelledby="SettingsTitle">
    <Button className="dismiss-overlay" aria-label="Back to lobby" onClick={close} tabIndex={-1}/>
    <section className="dialog-panel">
      <h2 id="SettingsTitle">{title}</h2>
      {(kind === 'map' || kind === 'ruleset') && <div className="choice-list" id={kind === 'map' ? 'MapChoices' : 'RulesetChoices'}>
        {choices.map(item => <Button key={item.id} className="choice" data-map={kind === 'map' ? item.id : undefined}
          disabled={!s.canConfigure} aria-pressed={(kind === 'map' ? s.map : s.ruleset) === item.id}
          onClick={() => choose((kind === 'map' ? 'setmap:' : 'setruleset:') + item.id)}>{item.name}</Button>)}
        {kind === 'map' && !choices.length && <p>No eligible maps installed for {rulesetTitle(s.ruleset)}.</p>}
      </div>}
      {kind === 'server' && <div className="choice-list">
        <Button className="choice" aria-pressed="true" onClick={close}>Listen server</Button>
        <Button className="choice" disabled>Dedicated server</Button>
        <p>A player hosts this match. Dedicated server hosting is not available in this lobby.</p>
      </div>}
      {kind === 'options' && <div className="options-content">
        <div className="session-details">{s.network || 'Local'} lobby · {s.players.length} / {s.max} players</div>
        <Button className="choice" id="BtnOptionsReady" disabled={!s.canReady} onClick={onReady}>{local && local.ready ? 'Unready' : 'Ready'}</Button>
        <Button className="choice" id="ParallelPlay" role="switch" aria-checked={s.parallelPlay}
          disabled={!s.canConfigure || !s.parallelPlayVersion || (s.ruleset !== 'DUEL' && !s.parallelPlay)}
          onClick={() => run('setparallel:' + (s.parallelPlay ? '0' : '1'))}>Parallel Play: {s.parallelPlay ? 'On' : 'Off'}</Button>
        <p>Run simultaneous 1v1 matches in separate arenas. Available for supported Duel maps. Changes apply when the match starts.</p>
        <label className="limit-row">Server time limit <input id="TimeLimit" type="number" min="0" max="180" value={time} disabled={!s.canConfigure || !s.uiVersion} onInput={e => setTime(e.currentTarget.value)}/><span>minutes</span></label>
        <p>When the server time limit runs out the match ends, the final scoreboard is shown, and everyone returns to warmup on the same map.</p>
        {isDuel && <label className="limit-row">Round time <input id="RoundTime" type="number" min="0" max="600" value={round} disabled={!s.canConfigure || !s.uiVersion} onInput={e => setRound(e.currentTarget.value)}/><span>seconds</span></label>}
        {isDuel && <p>Duel rounds go to sudden death when the round time runs out. 0 uses the default (60 seconds).</p>}
        <label className="limit-row">Round win limit <input id="FragLimit" type="number" min="0" max="99" value={frags} disabled={!s.canConfigure || !s.uiVersion} onInput={e => setFrags(e.currentTarget.value)}/><span>rounds</span></label>
        <p>First to this many round wins takes the match. 0 keeps the mode default ({defaultRounds(s.ruleset)}).</p>
        <label className="limit-row">Match win limit <input id="MatchWinLimit" type="number" min="0" max="99" value={matchWins} disabled={!s.canConfigure || !s.uiVersion} onInput={e => setMatchWins(e.currentTarget.value)}/><span>matches</span></label>
        <p>The first player to win this many matches ends the session, like the time limit. 0 for unlimited.</p>
        {s.isHost && <Button className="choice" id="BtnApplyLimits" disabled={!s.canConfigure || !s.uiVersion || !limitsValid}
          onClick={applyLimits}>Apply limits</Button>}
      </div>}
      <Button id="BtnSettingsBack" className="dialog-back" onClick={close}>Back</Button>
    </section>
  </div>;
}
