/* Isolated editor server: world collision, no game events, weapons or HUD. */
#pragma target fte_5768
#pragma forcecrc 54730
#define QWSSQC
#include "../../../../src/common/fteextensions.qc"

void main(void) {}
void worldspawn(void) {}
void info_player_start(void) {}
void StartFrame(void) {}
void PlayerPreThink(void) {}
void PlayerPostThink(void) {}
void ClientConnect(void) {}
void ClientDisconnect(void) {}
void ClientKill(void) {}
void SetNewParms(void) {}
void SetChangeParms(void) {}
void PutClientInServer(void)
{
    self.health = 100;
    self.movetype = MOVETYPE_NOCLIP;
    self.solid = SOLID_NOT;
    setorigin(self, [0,-180,64]);
    self.view_ofs = [0,0,0];
}
