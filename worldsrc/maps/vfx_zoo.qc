/* Gallery-only native controls. Does not modify weapons or inflict damage. */
#pragma target fte_5768
#includelist
../../src/rules.src
#endlist

var float autocvar_vfx_zoo_enabled = 1;
var float autocvar_vfx_zoo_view = -1;
var float autocvar_vfx_zoo_solo = 0;
var float lastEnabled = -1;
var float lastSolo = -1;
var float lastView = -2;

void CodeCallback_Precache(void)
{
    print("VFX_ZOO: native four-effect gallery loaded\n");
}
void CodeCallback_PlayerSpawn(entity player)
{
    sprint(player, PRINT_HIGH, "VFX Zoo: four looping displays. Walk up to inspect.\n");
    sprint(player, PRINT_HIGH, "Console: vfx_zoo_view 0..4 / vfx_zoo_solo 0..4 / vfx_zoo_enabled 0..1\n");
    lastView = -2;
}
void CodeCallback_FrameStart(void)
{
    if (lastEnabled != autocvar_vfx_zoo_enabled || lastSolo != autocvar_vfx_zoo_solo) {
        entity emitter = world;
        float index = 0;
        while ((emitter = find(emitter, ::classname, "info_particle_system"))) {
            index++;
            float enabled = autocvar_vfx_zoo_enabled && (!autocvar_vfx_zoo_solo || autocvar_vfx_zoo_solo == index);
            localcmd(sprintf("sv input %d %s\n", num_for_edict(emitter), enabled ? "Start" : "Stop"));
        }
        print(sprintf("VFX_ZOO: emitters=%g enabled=%g solo=%g\n",index,autocvar_vfx_zoo_enabled,autocvar_vfx_zoo_solo));
        lastEnabled = autocvar_vfx_zoo_enabled;
        lastSolo = autocvar_vfx_zoo_solo;
    }
    if (autocvar_vfx_zoo_view >= 0 && lastView != autocvar_vfx_zoo_view) {
        entity player = next.Player(world);
        if (!player || player.health <= 0) return;
        float view = bound(0,autocvar_vfx_zoo_view,4);
        vector spot = [0,-448,48];
        if (view) spot = [-576+(view-1)*384,-170,48];
        setorigin(player,spot);
        player.velocity = [0,0,0];
        player.angles = [0,90,0];
        player.v_angle = player.angles;
        player.fixangle = 1;
        lastView = autocvar_vfx_zoo_view;
        print(sprintf("VFX_ZOO: view=%g\n",view));
    }
}
