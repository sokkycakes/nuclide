"""Send Windows/Proton LAN browser broadcasts to every active IPv4 subnet."""
from fix_lobby_network_discovery import replace

replace('engine/client/net_master.c', '''		ret = sendto (pollsocketsList[FIRSTUDP4SOCKET+lastpollsockUDP4], data, len, 0, (struct sockaddr *)&addr, sizeof(struct sockaddr_in) );''', '''#if defined(_WIN32) && defined(SIO_GET_INTERFACE_LIST)
		/* A limited broadcast may only use a virtual adapter on Windows.
		 * Use each live subnet's directed broadcast, retaining the poll socket
		 * so replies arrive at the port that Master_CheckPollSockets reads. */
		if (bcast)
		{
			INTERFACE_INFO interfaces[64];
			DWORD bytes = 0;
			SOCKET sock = pollsocketsList[FIRSTUDP4SOCKET+lastpollsockUDP4];
			int i, sent = 0;
			if (!WSAIoctl(sock, SIO_GET_INTERFACE_LIST, NULL, 0, interfaces,
				sizeof(interfaces), &bytes, NULL, NULL))
				for (i = 0; i < (int)(bytes / sizeof(interfaces[0])); i++)
				{
					struct sockaddr_in target = *(struct sockaddr_in *)&addr;
					unsigned long ip = interfaces[i].iiAddress.AddressIn.sin_addr.s_addr;
					unsigned long mask = interfaces[i].iiNetmask.AddressIn.sin_addr.s_addr;
					if ((interfaces[i].iiFlags & (IFF_UP|IFF_BROADCAST)) != (IFF_UP|IFF_BROADCAST) ||
						(interfaces[i].iiFlags & (IFF_LOOPBACK|IFF_POINTTOPOINT)) ||
						interfaces[i].iiAddress.AddressIn.sin_family != AF_INET ||
						!ip || !mask || mask == INADDR_BROADCAST)
						continue;
					target.sin_addr.s_addr = ip | ~mask;
					if (sendto(sock, data, len, 0, (struct sockaddr *)&target, sizeof(target)) >= 0)
						sent++;
				}
			if (sent) return true;
		}
#endif
		ret = sendto (pollsocketsList[FIRSTUDP4SOCKET+lastpollsockUDP4], data, len, 0, (struct sockaddr *)&addr, sizeof(struct sockaddr_in) );''')
