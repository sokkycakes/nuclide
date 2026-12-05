"""Fix LAN discovery and case-insensitive generated room codes in canonical FTE."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer'
BACKUP = ROOT / 'worldsrc/build/lobby-network/source-before'

def replace(relative, old, new):
    path = ENGINE / relative
    source = path.read_text()
    if new in source:
        return
    assert source.count(old) == 1, relative
    backup = BACKUP / relative
    backup.parent.mkdir(parents=True, exist_ok=True)
    if not backup.exists():
        backup.write_text(source)
    path.write_text(source.replace(old, new))
    print('Updated', relative)

replace('engine/client/net_master.c', '''	if (NET_StringToAdr(va("udp://127.0.0.1:%u", (unsigned)lobby_port), 0, &lobby_na))
	{
		int wait;
		Q_snprintfz(lobby_pkt, sizeof(lobby_pkt), "\\xff\\xff\\xff\\xffgetinfo");
		NET_SendPollPacket((int)strlen(lobby_pkt), lobby_pkt, lobby_na);''', '''	/* WebCore can query before the legacy browser initializes its masters.
	 * Send LAN discovery explicitly; a localhost probe only finds this PC. */
	Q_snprintfz(lobby_pkt, sizeof(lobby_pkt), "\\xff\\xff\\xff\\xffgetinfo");
	if (NET_StringToAdr(va("udp://255.255.255.255:%u", (unsigned)lobby_port), 0, &lobby_na))
		NET_SendPollPacket((int)strlen(lobby_pkt), lobby_pkt, lobby_na);
	if (NET_StringToAdr(va("udp://127.0.0.1:%u", (unsigned)lobby_port), 0, &lobby_na))
	{
		int wait;
		NET_SendPollPacket((int)strlen(lobby_pkt), lobby_pkt, lobby_na);''')

replace('engine/common/lobby_session.c', '''qboolean Lobby_Join(const char *room_or_address)
{
	if (!room_or_address || !*room_or_address)
		return false;
''', '''qboolean Lobby_Join(const char *room_or_address)
{
	char normalized_code[7];
	int i;
	if (!room_or_address || !*room_or_address)
		return false;

	/* Generated room codes are six hexadecimal digits. Broker paths are
	 * case-sensitive, but typing a displayed code must not be. Leave other
	 * room identifiers and address/URI paths unchanged. */
	if (strlen(room_or_address) == 6)
	{
		for (i = 0; i < 6; i++)
		{
			char c = room_or_address[i];
			if (c >= 'a' && c <= 'f') c -= 'a' - 'A';
			if (!((c >= '0' && c <= '9') || (c >= 'A' && c <= 'F'))) break;
			normalized_code[i] = c;
		}
		if (i == 6)
		{
			normalized_code[6] = 0;
			room_or_address = normalized_code;
		}
	}
''')
