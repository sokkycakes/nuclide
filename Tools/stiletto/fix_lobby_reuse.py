"""Apply disconnect/reset fixes to the canonical engine, preserving other work."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
ENGINE=ROOT.parent/'workspace/fteqw/_worktrees/webcore-cpu-renderer'
BACKUP=ROOT/'worldsrc/build/lobby-reuse/source-before'
def update(name, transform):
    path=ENGINE/name; old=path.read_text(); new=transform(old)
    if new!=old:
        backup=BACKUP/name; backup.parent.mkdir(parents=True,exist_ok=True)
        if not backup.exists():backup.write_text(old)
        path.write_text(new)
        print('Updated',name)

def session(s):
    if 'game_client_attached' in s:return s
    s=s.replace('qboolean\t\t\tgame_registered;', 'qboolean\t\t\tgame_registered;\n\tqboolean game_client_attached;')
    old='''        Cvar_Set(&lobby_chat_cv, "[]");
		Cvar_Set(&lobby_snapshot_cv,
			"{\\"active\\":false,\\"revision\\":0,\\"players\\":[],\\"phase\\":\\"IDLE\\"}");
		return;'''
    new='''        Lobby_JsonEscape(esc, sizeof(esc), lobby.error);
        Q_snprintfz(json, sizeof(json), "{\\"active\\":false,\\"revision\\":0,\\"players\\":[],\\"phase\\":\\"IDLE\\",\\"error\\":%s}", esc);
        goto publish_snapshot;'''
    assert old in s
    s=s.replace(old,new).replace('\tCvar_Set(&lobby_snapshot_cv, json);','publish_snapshot:\n\tCvar_Set(&lobby_snapshot_cv, json);')
    old='''		Lobby_Close();
		return false;
	}

	/* Only the host owns seat 0 locally.'''
    new='''        Lobby_Close();
        Q_strncpyz(lobby.error, net == LOBBY_NET_LAN
            ? "Could not open the LAN lobby. Another game window may still be hosting on this port. Leave that lobby and try again."
            : "Could not create the lobby. Please try again.", sizeof(lobby.error));
        Lobby_SyncCvars();
        return false;
    }

	/* Only the host owns seat 0 locally.'''
    assert old in s;s=s.replace(old,new)
    old='''	memset(&lobby, 0, sizeof(lobby));
	InfoBuf_Clear(&lobby.settings, true);
}

qboolean Lobby_Join'''
    new='''	memset(&lobby, 0, sizeof(lobby));
    lobby.local_seat = -1;
    /* Publish after clearing: the close event previously left an active snapshot. */
    Lobby_SyncCvars();
}

void Lobby_OnGameDisconnected(void)
{
    /* connect/map setup also disconnects internally. Preserve the lobby until
     * it has actually attached to gameplay; explicit Leave is handled separately. */
    if (lobby.active && lobby.game_client_attached) Lobby_Close();
}

qboolean Lobby_Join'''
    assert old in s;s=s.replace(old,new)
    old='''	if (!lobby.active)
		return;

	if (lobby.is_host)
	{
		if (lobby.state == LOBBY_STATE_CREATING'''
    new='''	if (!lobby.active)
		return;
#ifdef HAVE_CLIENT
    if (lobby.state == LOBBY_STATE_INGAME && cls.state == ca_active &&
        !atoi(InfoBuf_ValueForKey(&cl.serverinfo, "background")))
        lobby.game_client_attached = true;
#endif

	if (lobby.is_host)
	{
		if (lobby.state == LOBBY_STATE_CREATING'''
    assert old in s;s=s.replace(old,new)
    return s

def client(s):
    if 'Lobby_OnGameDisconnected();' in s:return s
    s=s.replace('''	connectinfo.trying = false;

	SCR_SetLoadingStage(0);''','''    Lobby_OnGameDisconnected();
	connectinfo.trying = false;

	SCR_SetLoadingStage(0);''')
    old='''void CL_Disconnect_f (void)
{
#ifdef HAVE_SERVER'''
    new='''void CL_Disconnect_f (void)
{
    /* This function is also used by connect. Only a real user disconnect
     * cancels a pregame lobby or an in-progress lobby handoff. */
    if (!strcmp(Cmd_Argv(0), "disconnect")) Lobby_Close();
#ifdef HAVE_SERVER'''
    assert old in s;s=s.replace(old,new)
    return s

def menu(s):
    s=s.replace('''	if (!Lobby_Create(LOBBY_NET_LAN, true))
		Con_Printf("Lobby create failed\\n");''','''	if (!Lobby_Create(LOBBY_NET_LAN, true)) {
		Con_Printf("Lobby create failed\\n");
        return;
    }''')
    s=s.replace('''static void M_Menu_WebcoreLobby_f(void)
{
	webcore_menu_push''','''static void M_Menu_WebcoreLobby_f(void)
{
    if (!Lobby_IsActive()) return;
	webcore_menu_push''')
    return s

update('engine/common/lobby_session.c',session)
update('engine/common/lobby_session.h',lambda s:s if 'Lobby_OnGameDisconnected' in s else s.replace('void Lobby_Close(void);','void Lobby_Close(void);\nvoid Lobby_OnGameDisconnected(void);'))
update('engine/client/cl_main.c',client)
update('engine/client/m_webcore_menu.c',menu)
