import { h } from 'preact';
import { useEffect, useState } from 'preact/hooks';
import { mapTitle, rulesetTitle, serverSummary } from '../model';

function MapThumbnail({ map }) {
  const [loaded, setLoaded] = useState(false);
  const [source, setSource] = useState('');
  // Keep native asset requests inside the thumbnail directory. Source/runtime
  // variants of a map share its authored overview image.
  const valid = /^[a-z0-9_-]+(?:\.(?:map|ftew|bsp))?$/.test(map || '');
  const name = valid ? map.replace(/\.(?:map|ftew|bsp)$/, '') : '';
  useEffect(() => {
    if (!name) return;
    let active = true;
    const script = document.createElement('script');
    script.src = 'thumbnails/' + name + '.js?v=' + Date.now();
    script.onload = () => {
      if (!active) return;
      const images = window.FTE_LOBBY_THUMBNAILS || {};
      const image = images[name];
      if (typeof image === 'string' && image.indexOf('data:image/png;base64,') === 0) setSource(image);
      delete images[name];
    };
    script.onerror = () => {};
    document.body.appendChild(script);
    return () => { active = false; script.onload = script.onerror = null; script.remove(); };
  }, [name]);
  if (!source) return null;
  return <div className={'map-thumbnail' + (loaded ? ' is-loaded' : '')} aria-hidden="true">
    <img id="MapThumbnail" src={source} alt=""
      onLoad={() => setLoaded(true)} onError={() => setLoaded(false)}/>
    <div className="map-thumbnail-shade"/>
  </div>;
}

export function MapPreview({ snapshot: s }) {
  const line3 = [
    s.isHost && Number(s.matchWinLimit) > 0 ? 'First to ' + s.matchWinLimit + ' match wins' : '',
    s.active && s.hosting ? serverSummary(s) : ''
  ].filter(Boolean).join(' · ');
  return <section className="map-preview" aria-label="Selected map" data-figma-node="72:184">
    <MapThumbnail key={(s.sessionId || '') + ':' + s.map} map={s.map}/>
    <div className="map-summary">
      <div id="LblSummaryLine0">{s.ruleset ? rulesetTitle(s.ruleset, s) : 'Waiting for settings'}</div>
      <div id="LblSummaryLine1">{s.timelimit !== '' ? (Number(s.timelimit) ? s.timelimit + ' minute time limit' : 'No time limit') : ''}</div>
      <div id="LblSummaryLine2">{[
        s.fraglimit !== '' ? (Number(s.fraglimit) ? 'First to ' + s.fraglimit + ' rounds' : 'Default rounds') : '',
        s.ruleset === 'DUEL' && s.isHost && s.roundTime !== '' ? (Number(s.roundTime) || 60) + 's rounds' : ''
      ].filter(Boolean).join(' · ')}</div>
      {line3 && <div id="LblSummaryLine3">{line3}</div>}
    </div>
    <h1 id="ImgLevelImage">{mapTitle(s.map, s)}</h1>
  </section>;
}
