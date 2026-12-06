"""Allow late lobby guests to connect to the already published game."""
from pathlib import Path
import difflib

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer'
BACKUP = ROOT / 'worldsrc/build/lobby-dropin/engine-before'
BACKUP.mkdir(parents=True, exist_ok=True)

def update(relative, replacements):
    path = ENGINE / relative
    source = path.read_text()
    original = source
    for old, new in replacements:
        if new in source:
            continue
        assert source.count(old) == 1, (relative, old)
        source = source.replace(old, new)
    backup = BACKUP / path.name
    if not backup.exists():
        backup.write_text(original)
    if source != original:
        path.write_text(source)
    return ''.join(difflib.unified_diff(backup.read_text().splitlines(True),
        source.splitlines(True), fromfile='a/'+relative, tofile='b/'+relative))

patch = update('engine/common/lobby_session.c', [(
'''\treturn lobby.state >= LOBBY_STATE_COUNTDOWN;
}''',
'''\t/* A running match can accept drop-ins once its connection commit is ready.
\t * Keep countdown, map startup and shutdown closed to new arrivals. */
\tif (lobby.state == LOBBY_STATE_INGAME)
\t\treturn !lobby.start_published || lobby.start_published != lobby.start_nonce
\t\t\t|| !*lobby.listen_endpoint;
\treturn lobby.state >= LOBBY_STATE_COUNTDOWN;
}''')])

patch += update('engine/common/lobby_transport.c', [(
'''/* Per-peer start commit (LAN loopback vs LAN IP vs online rtc). */''',
'''static void Lobby_Transport_SendGameStartingToSeat(int seat, const char *mapname, const char *target)
{
\tchar msg[512];
\tint n;
\tif (!target || !*target)
\t\treturn;
\tlobby_msg_seq++;
\tn = Lobby_FmtMsg(msg, sizeof(msg), "G:-1:%s|%s", mapname ? mapname : "start", target);
\tif (n > 0)
\t\tLobby_Transport_SendReliableSeat(seat, msg, (size_t)n);
}

/* Per-peer start commit (LAN loopback vs LAN IP vs online rtc). */'''), (
'''\tchar msg[512];
\tint n;
\tconst char *target;
\tlobby_msg_seq++;
\tfor (i = 0; i < lobby_num_peers; i++)
\t{
\t\ttarget = target_for_peer ? target_for_peer(lobby_peer_seats[i], ctx) : NULL;
\t\tif (!target || !*target)
\t\t\ttarget = "127.0.0.1:27500";
\t\tn = Lobby_FmtMsg(msg, sizeof(msg), "G:-1:%s|%s",
\t\t\tmapname ? mapname : "start", target);
\t\tif (n > 0)
\t\t\tLobby_Transport_SendReliableAdr(&lobby_peer_addrs[i], msg, (size_t)n);
\t}''',
'''\tconst char *target;
\tfor (i = 0; i < lobby_num_peers; i++)
\t{
\t\ttarget = target_for_peer ? target_for_peer(lobby_peer_seats[i], ctx) : NULL;
\t\tif (!target || !*target)
\t\t\ttarget = "127.0.0.1:27500";
\t\tLobby_Transport_SendGameStartingToSeat(lobby_peer_seats[i], mapname, target);
\t}'''), (
'''\t\t\t\t\tLobby_Transport_PushRosterAdr(&net_from);
\t\t\t\t}''',
'''\t\t\t\t\tLobby_Transport_PushRosterAdr(&net_from);
\t\t\t\t\t/* Replay the published game only to this arrival, including join
\t\t\t\t\t * retries. Existing guests must not reconnect or restart the map. */
\t\t\t\t\tif (lobby.state == LOBBY_STATE_INGAME)
\t\t\t\t\t\tLobby_Transport_SendGameStartingToSeat(seat, lobby.start_map,
\t\t\t\t\t\t\tLobby_ConnectTargetForPeer(seat, NULL));
\t\t\t\t}''')])
(ROOT / 'docs/verification/2026-09-15-lobby-dropin-engine.patch').write_text(patch)
print('Applied lobby drop-in handoff; saved review patch.')
