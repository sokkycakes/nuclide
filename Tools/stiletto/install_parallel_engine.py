"""Apply the Parallel Play lobby bridge to the canonical FTE worktree.

Only known text anchors are changed; existing unrelated engine work is preserved.
"""
from pathlib import Path
import argparse

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--engine', type=Path, default=ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer')
    args = parser.parse_args()
    def update(relative, transform):
        path = args.engine / relative
        source = path.read_text()
        result = transform(source)
        if source != result:
            path.write_text(result)
            print('Updated', relative)
    def session(s):
        if 'parallelPlayVersion' in s: return s
        s=s.replace('"ruleset", "servertype", "timelimit", "fraglimit"', '"ruleset", "servertype", "timelimit", "fraglimit", "parallel_play"')
        s=s.replace('InfoBuf_SetKey(&lobby.settings, "fraglimit", "0");','InfoBuf_SetKey(&lobby.settings, "fraglimit", "0");\n    InfoBuf_SetKey(&lobby.settings, "parallel_play", "0");')
        s=s.replace('static const char *Lobby_StartBlockedReason(void)', '''static qboolean Lobby_ParallelAvailable(void)
{
    return !strcmp(InfoBuf_ValueForKey(&lobby.settings, "ruleset"), "DUEL") &&
        !strchr(Lobby_GetMap(), '.') && FS_FLocateFile(va("maps/%s.ftew", Lobby_GetMap()), FSLF_IFFOUND, NULL);
}

static const char *Lobby_StartBlockedReason(void)''')
        anchor='    if (!mode) return "Choose a supported ruleset.";'
        s=s.replace(anchor,anchor+'''
    if (atoi(InfoBuf_ValueForKey(&lobby.settings, "parallel_play")) && !Lobby_ParallelAvailable())
        return "Parallel Play requires a Duel map that supports arena instances. Choose an FTEW map or turn Parallel Play off.";''')
        s=s.replace('"1,\\\"max\\\":%i', '"1,\\\"parallelPlayVersion\\\":1,\\\"max\\\":%i')
        anchor='    if (!strcmp(key, "ruleset") && !Lobby_Mode(value))'
        s=s.replace(anchor,'''    if (!strcmp(key, "parallel_play") && strcmp(value, "0") && strcmp(value, "1")) return false;
'''+anchor)
        s=s.replace('|| !strcmp(key, "fraglimit"))\n\t{','|| !strcmp(key, "fraglimit") || !strcmp(key, "parallel_play"))\n\t{')
        anchor='        Cbuf_AddText(va("set g_gametype %s\\n", game), RESTRICT_LOCAL);'
        s=s.replace(anchor,anchor+'''
        Cbuf_AddText(va("set g_parallelPlay %i\\n", atoi(InfoBuf_ValueForKey(&lobby.settings, "parallel_play")) ? 1 : 0), RESTRICT_LOCAL);
        if (atoi(InfoBuf_ValueForKey(&lobby.settings, "parallel_play")))
            Cbuf_AddText("sv_bigcoords 1\\n", RESTRICT_LOCAL);''')
        s=s.replace('Cbuf_AddText(va("map %s\\n", mapname), RESTRICT_LOCAL);','Cbuf_AddText(va("map %s%s\\n", mapname, atoi(InfoBuf_ValueForKey(&lobby.settings, "parallel_play")) ? ".ftew" : ""), RESTRICT_LOCAL);')
        return s
    update('engine/common/lobby_session.c', session)
    update('engine/common/lobby_transport.c',lambda s:s if '"parallel_play"' in s else s.replace('"fraglimit", "maxplayers"','"fraglimit", "parallel_play", "maxplayers"'))
    # Derive counts from the whitelist, including the added field.
    update('engine/common/lobby_session.c', lambda s:s.replace('for (k = 0; k < 4; k++) {', 'for (k = 0; k < sizeof(keys) / sizeof(keys[0]); k++) {'))
    update('engine/common/lobby_transport.c', lambda s:s.replace('for (k = 0; k < 5; k++) {', 'for (k = 0; k < sizeof(keys) / sizeof(keys[0]); k++) {'))
    def plugin(s):
        if 'setparallel:' in s:return s
        return s.replace('        else if (!strncmp(action, "setlimits:", 10))','''        else if (!strncmp(action, "setparallel:", 12))
        {
            const char *value = action + 12;
            if (strcmp(value, "0") && strcmp(value, "1")) return 0;
            Q_snprintfz(line, sizeof(line), "lobby_set parallel_play %s\\n", value);
        }
        else if (!strncmp(action, "setlimits:", 10))''')
    update('plugins/webcore/webcore.c',plugin)
    def tests(s):
        if 'lobby_action:setparallel:1' in s: return s
        s=s.replace('{ "lobby_action:ready", "lobby_ready 1\\n" },',
            '{ "lobby_action:ready", "lobby_ready 1\\n" },\n'
            '            { "lobby_action:setparallel:1", "lobby_set parallel_play 1\\n" },\n'
            '            { "lobby_action:setparallel:0", "lobby_set parallel_play 0\\n" },')
        s=s.replace('const char *invalid[] = {', 'const char *invalid[] = { "lobby_action:setparallel:2", "lobby_action:setparallel:", "lobby_action:setparallel:1;quit", ')
        return s
    update('plugins/webcore/tests/webcore_plugin_test.c',tests)

if __name__=='__main__':main()
