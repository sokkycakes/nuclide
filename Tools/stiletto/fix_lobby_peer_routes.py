"""Preserve LAN game routes and resolve ICE aliases on all local interfaces."""
from fix_lobby_network_discovery import replace

replace('engine/common/lobby_session.c', '''#ifdef HAVE_CLIENT
	/* Idempotent: ignore duplicate G: commits. */''', '''#ifdef HAVE_CLIENT
	char routed_target[160];
	/* Keep the working LAN route instead of the host's first virtual/IPv6 adapter. */
	if (lobby.network == LOBBY_NET_LAN && connect_target && *connect_target)
	{
		netadr_t peer, listener;
		if (NET_StringToAdr(Lobby_Transport_GetPeerAddress(0), 0, &peer) &&
			NET_StringToAdr(connect_target, 0, &listener) && listener.port &&
			(peer.type == NA_IP || peer.type == NA_IPV6) &&
			(listener.type == NA_IP || listener.type == NA_IPV6))
		{
			peer.port = listener.port;
			peer.prot = NP_DGRAM;
			peer.connum = 0;
			NET_AdrToString(routed_target, sizeof(routed_target), &peer);
			connect_target = routed_target;
		}
	}
	/* Idempotent: ignore duplicate G: commits. */''')

replace('engine/common/lobby_session.c', '''	m = NET_EnumerateAddresses(svs.sockets, gcon, flags, addr, params, 8);
	for (i = 0; i < m; i++)''', '''	m = NET_EnumerateAddresses(svs.sockets, gcon, flags, addr, params, 8);
	/* LAN transport is IPv4; its game listener may use a different port from IPv6. */
	if (lobby.network == LOBBY_NET_LAN)
		for (i = 0; i < m; i++)
			if (addr[i].type == NA_IP && addr[i].address.ip[0] != 127)
			{
				NET_AdrToString(buf, sizeof(buf), &addr[i]);
				Q_strncpyz(lobby.listen_endpoint, buf, sizeof(lobby.listen_endpoint));
				return true;
			}
	for (i = 0; i < m; i++)''')

replace('engine/common/net_ice.c', '''static SOCKET mdns_socket = INVALID_SOCKET;
/* Each ICE session answers mDNS using its own candidate sockets. */''', '''static SOCKET mdns_socket = INVALID_SOCKET;
static struct in_addr mdns_interfaces[64];
static int mdns_num_interfaces;

/* A default multicast route can point at a virtual adapter instead of Wi-Fi.
 * Keep private-address masking, but use every live ICE IPv4 interface. */
static void MDNS_JoinInterfaces(void)
{
	struct icestate_s *con;
	for (con = icelist; con; con = con->next)
	{
		netadr_t addr[64];
		struct ftenet_generic_connection_s *gcon[64];
		unsigned int flags[64];
		const char *params[64];
		ftenet_connections_t *collection = ICE_PickConnection(con);
		int i, j, count;
		if (!collection) continue;
		count = NET_EnumerateAddresses(collection, gcon, flags, addr, params, 64);
		for (i = 0; i < count && mdns_num_interfaces < 64; i++)
		{
			struct ip_mreq membership;
			if (addr[i].type != NA_IP || !addr[i].address.ip[0] || addr[i].address.ip[0] == 127) continue;
			memset(&membership, 0, sizeof(membership));
			membership.imr_multiaddr.s_addr = inet_addr("224.0.0.251");
			memcpy(&membership.imr_interface, addr[i].address.ip, 4);
			for (j = 0; j < mdns_num_interfaces; j++)
				if (mdns_interfaces[j].s_addr == membership.imr_interface.s_addr) break;
			if (j != mdns_num_interfaces) continue;
			if (!setsockopt(mdns_socket, IPPROTO_IP, IP_ADD_MEMBERSHIP,
				(const void *)&membership, sizeof(membership)))
				mdns_interfaces[mdns_num_interfaces++] = membership.imr_interface;
		}
	}
}

static void MDNS_SendPacket(const void *data, int length, const struct sockaddr *dest, int destsize)
{
	int i;
	if (dest->sa_family == AF_INET && mdns_num_interfaces &&
		((const struct sockaddr_in *)dest)->sin_addr.s_addr == inet_addr("224.0.0.251"))
	{
		struct in_addr reset;
		for (i = 0; i < mdns_num_interfaces; i++)
			if (!setsockopt(mdns_socket, IPPROTO_IP, IP_MULTICAST_IF,
				(const void *)&mdns_interfaces[i], sizeof(mdns_interfaces[i])))
				sendto(mdns_socket, data, length, 0, dest, destsize);
		reset.s_addr = INADDR_ANY;
		setsockopt(mdns_socket, IPPROTO_IP, IP_MULTICAST_IF, (const void *)&reset, sizeof(reset));
	}
	else
		sendto(mdns_socket, data, length, 0, dest, destsize);
}
/* Each ICE session answers mDNS using its own candidate sockets. */''')

replace('engine/common/net_ice.c', '''	mdns_socket = INVALID_SOCKET;
}

static void MDNS_GenChars''', '''	mdns_socket = INVALID_SOCKET;
	mdns_num_interfaces = 0;
}

static void MDNS_GenChars''')
replace('engine/common/net_ice.c', '''	if (mdns_socket != INVALID_SOCKET)
		return true;	//already got one''', '''	if (mdns_socket != INVALID_SOCKET)
	{
		MDNS_JoinInterfaces();
		return true;
	}''')
replace('engine/common/net_ice.c', '''	if (!success || 0 > setsockopt (mdns_socket, IPPROTO_IP, IP_ADD_MEMBERSHIP, (const void*)&mbrship, sizeof(mbrship))) success = false;''', '''	if (success) MDNS_JoinInterfaces();
	if (!mdns_num_interfaces && (!success || 0 > setsockopt (mdns_socket, IPPROTO_IP,
		IP_ADD_MEMBERSHIP, (const void*)&mbrship, sizeof(mbrship)))) success = false;''')
replace('engine/common/net_ice.c', '''				sendto(mdns_socket, resp, o-resp, 0, (struct sockaddr*)&dest, sz);''', '''				MDNS_SendPacket(resp, o-resp, (struct sockaddr*)&dest, sz);''')
replace('engine/common/net_ice.c', '''	sendto(mdns_socket, outmsg, o-outmsg, 0, (struct sockaddr*)&dest, sizeof(dest));''', '''	MDNS_SendPacket(outmsg, o-outmsg, (struct sockaddr*)&dest, sizeof(dest));''')
