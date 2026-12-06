/* Parallel Play runtime. Templates are immutable spawn records; translated
 * instances own their entities. The RuleC director owns match policy only. */
#define PP_MAX_INSTANCES 9
#define PP_MAX_ENTITIES 1024
var string g_ppSpawnData[PP_MAX_ENTITIES];
var string g_ppClass[PP_MAX_ENTITIES];
var int g_ppEntityCount;
var vector g_ppOffset[PP_MAX_INSTANCES];
var bool g_ppReady[PP_MAX_INSTANCES];
var bool g_ppFailed[PP_MAX_INSTANCES];
var int g_ppGeneration[PP_MAX_INSTANCES];
var entity g_ppGeometry[PP_MAX_INSTANCES];
var vector g_ppStep;
var vector g_ppMins;
var vector g_ppMaxs;
var string g_ppModel;
var bool g_ppInitialized;

/* These belong to the player lifecycle, not the arena's map generation.
 * Projectiles also have client owners, so ownership alone is insufficient. */
bool PP_IsClientAttachment(entity ent)
{
    return ent.owner && is.Client(ent.owner) &&
        (ent._isItem || ent.classname == "NSXRSpace" || ent.classname == "NSXRInput");
}

/* Observing changes visibility, never participation or gameplay ownership. */
bool PP_IsObserver(entity ent)
{
    if (!is.Client(ent)) return false;
    ncClient client = (ncClient)ent;
    return client.IsRealSpectator() || client.IsFakeSpectator();
}

void PP_UpdateSpectatorView(entity ent)
{
    if (!g_ppInitialized || !PP_IsObserver(ent)) return;
    ncSpectator spec = (ncSpectator)ent;
    entity target = edict_num(spec.m_spectatingEntity);
    if (Spectator_IsValidChaseTarget(ent, target))
        ent.dimension_see = (float)(1i << target.pp_instance);
    /* Keep our own CSQC spectator entity visible in the viewed dimension. */
    ent.dimension_seen = (float)((int)ent.dimension_seen | (int)ent.dimension_see);
}

void PP_Assign(entity ent, int instance)
{
    if (!g_ppInitialized || !ent) return;
    float observerView = PP_IsObserver(ent) ? ent.dimension_see : 0;
    ent.pp_instance = instance;
    ent.pp_generation = g_ppGeneration[instance];
    int mask = 1i << instance;
    ent.dimension_solid = (float)mask;
    ent.dimension_hit = (float)(mask | 1i);
    /* Movement settings belong to the world, including every arena. PVS flags
     * alone do not bypass the engine's dimension visibility filter. */
    ent.dimension_seen = ent == g_pmoveVars ? (float)((1i << PP_MAX_INSTANCES) - 1i) : (float)mask;
    /* Retain the last arena in free-fly if a target dies/disconnects. */
    ent.dimension_see = observerView ? observerView : (float)mask;
    PP_UpdateSpectatorView(ent);
}

bool PP_Compatible(entity a, entity b)
{
    if (!g_ppInitialized || !a || !b) return true;
    /* Weapons can be framework-owned without their own instance record.
     * Projectiles retain their explicit origin even if their owner moves. */
    for (int n = 0; n < 4 && !a.pp_generation && a.owner; n++) a = a.owner;
    for (int n = 0; n < 4 && !b.pp_generation && b.owner; n++) b = b.owner;
    if (b.pp_generation && b.pp_generation != g_ppGeneration[b.pp_instance]) return false;
    return (a.pp_instance == b.pp_instance);
}

void PP_Inherit(entity ent, entity source)
{
    if (!g_ppInitialized || !ent || !source) return;
    PP_Assign(ent, source.pp_instance);
    ent.pp_generation = source.pp_generation;
}

float PP_EffectMask(vector position, entity source)
{
    if (!g_ppInitialized) return dimension_send;
    for (int n = 0; n < 4 && source && !source.pp_generation && source.owner; n++) source = source.owner;
    if (source && source.pp_generation) {
        if (source.pp_generation != g_ppGeneration[source.pp_instance]) return 0;
        return (float)(1i << source.pp_instance);
    }
    for (int instance = 0; instance < PP_MAX_INSTANCES; instance++) {
        if (!g_ppReady[instance]) continue;
        vector localPosition = position - g_ppOffset[instance];
        if (localPosition[0] >= g_ppMins[0] && localPosition[0] <= g_ppMaxs[0] &&
            localPosition[1] >= g_ppMins[1] && localPosition[1] <= g_ppMaxs[1]) return (float)(1i << instance);
    }
    return dimension_send;
}

bool SVPF_parallel_Init(void)
{
    if (g_ppInitialized) return true;
    g_ppModel = world.model;
    if (substring(g_ppModel, strlen(g_ppModel) - 5, 5) != ".ftew") {
        print("Parallel Play requires an FTEW arena.\n");
        return false;
    }
    entity probe = spawn();
    setmodel(probe, g_ppModel);
    g_ppMins = probe.mins - [128,128,512];
    g_ppMaxs = probe.maxs + [128,128,4096];
    g_ppStep = probe.maxs - probe.mins + [2048, 2048, 0];
    remove(probe);
    if (g_ppStep[0] > 65536 || g_ppStep[1] > 65536) {
        print("Parallel Play arena bounds exceed the supported placement size.\n");
        return false;
    }
    /* Capture before instantiating anything. Never copy live entity memory. */
    for (entity e = world; (e = nextent(e));) {
        ncEntity authored = (ncEntity)e;
        if (!authored._mapspawned || !STRING_SET(authored.m_rawSpawnData) || is.Client(e)) continue;
        if (e.classname == "worldspawn") continue;
        if (g_ppEntityCount >= PP_MAX_ENTITIES) {
            print("Parallel Play arena exceeds the entity budget.\n");
            return false;
        }
        g_ppSpawnData[g_ppEntityCount] = authored.m_rawSpawnData;
        g_ppClass[g_ppEntityCount++] = e.classname;
    }
    g_ppInitialized = true;
    dimension_send = (float)((1i << PP_MAX_INSTANCES) - 1i);
    g_ppReady[0] = true;
    g_ppGeneration[0] = 1;
    for (entity e = world; (e = nextent(e));) PP_Assign(e, 0);
    return true;
}

string PP_LocalName(string value, string prefix)
{
    if (!STRING_SET(value) || substring(value, 0, 1) == "!") return value;
    return strcat(prefix, value);
}

string PP_TransformSpawn(string source, int instance)
{
    string result = "{ ";
    string prefix = sprintf("pp%i_%i_", instance, g_ppGeneration[instance]);
    bool hasOrigin = false;
    /* Tokenization is repeated because vector parsing can replace argv(). */
    for (int n = 1; n < tokenize_console(source) - 1; n += 2) {
        string key = argv(n);
        string value = argv(n + 1);
        if (key == "origin") {
            value = sprintf("%v", stov(value) + g_ppOffset[instance]);
            hasOrigin = true;
        } else if (key == "targetname" || key == "target" || key == "killtarget"
            || key == "master" || key == "parentname" || key == "movewith") {
            value = PP_LocalName(value, prefix);
        } else if (substring(strtolower(key), 0, 2) == "on") {
            /* FTEW v1 emits one five-field connection per event. */
            int comma = strstrofs(value, ",");
            if (comma >= 0) value = strcat(PP_LocalName(substring(value, 0, comma), prefix), substring(value, comma, -1));
        }
        result = strcat(result, sprintf("%S %S ", key, value));
    }
    if (!hasOrigin) result = strcat(result, sprintf("\"origin\" \"%v\" ", g_ppOffset[instance]));
    return strcat(result, "}");
}

ncEntity PP_SpawnEntity(string className, string spawnData, int instance)
{
    entity savedSelf = self;
    string savedSpawnData = __fullspawndata;
    bool savedInitialized = g_ents_initialized;
    ncEntity ent = (ncEntity)spawn();
    self = ent;
    ent.classname = className;
    ent.spawnclass = className;
    ent.m_rawSpawnData = spawnData;
    ent._mapspawned = true;
    PP_Assign(ent, instance);
    __fullspawndata = "";
    g_ents_initialized = false;
    bool loaded = EntityDef_SwitchClass(ent, className) != __NULL__;
    if (!loaded && !wasfreed(ent)) {
        string constructor = strcat("spawnfunc_", className);
        if (!isfunction(constructor)) constructor = className;
        if (isfunction(constructor)) {
            callfunction(constructor);
            ent.classname = className;
            ent._loading = true;
            for (int n = 1; n < tokenize_console(spawnData) - 1; n += 2)
                ent.SpawnKey(argv(n), argv(n + 1));
            ent._loading = false;
            ent.Spawn();
            loaded = true;
        }
    }
    self = savedSelf;
    __fullspawndata = savedSpawnData;
    g_ents_initialized = savedInitialized;
    if (!loaded || wasfreed(ent)) {
        if (!wasfreed(ent)) remove(ent);
        print(sprintf("Parallel Play: cannot instantiate %S.\n", className));
        return __NULL__;
    }
    PP_Assign(ent, instance);
    return ent;
}

void PP_Clear(int instance)
{
    /* Includes delayed outputs and projectiles, but retains clients and geometry. */
    entity e = nextent(world);
    while (e) {
        entity following = nextent(e);
        if (e.pp_instance == instance && !is.Client(e) && e != g_ppGeometry[instance] &&
            !PP_IsClientAttachment(e)) {
            ncEntity object = (ncEntity)e;
            object.m_outputOnKilled = "";
            if (object.Destroy) object.Destroy(); else remove(e);
        }
        e = following;
    }
}

bool SVPF_parallel_Acquire(int instance)
{
    if (!g_ppInitialized || instance <= 0 || instance >= PP_MAX_INSTANCES) return false;
    if (g_ppFailed[instance]) return false;
    if (g_ppReady[instance]) return true;
    /* Eight reusable neighbours, bounded around the original freeplay world. */
    vector cell = [0,0,0];
    switch (instance) {
    case 1: cell = [1,0,0]; break;
    case 2: cell = [-1,0,0]; break;
    case 3: cell = [0,1,0]; break;
    case 4: cell = [0,-1,0]; break;
    case 5: cell = [1,1,0]; break;
    case 6: cell = [-1,1,0]; break;
    case 7: cell = [1,-1,0]; break;
    default: cell = [-1,-1,0]; break;
    }
    g_ppOffset[instance] = [cell[0] * g_ppStep[0], cell[1] * g_ppStep[1], 0];
    g_ppGeneration[instance]++;
    ncRenderableEntity geometry = spawn(ncRenderableEntity);
    geometry.Spawn();
    geometry.classname = "parallel_arena_geometry";
    geometry.SetModel(g_ppModel);
    geometry.SetOrigin(g_ppOffset[instance]);
    geometry.SetMovetype(MOVETYPE_NONE);
    geometry.SetSolid(SOLID_BSP);
    geometry.pvsflags = PVSF_IGNOREPVS;
    geometry.SendFlags = -1;
    PP_Assign(geometry, instance);
    g_ppGeometry[instance] = geometry;
    for (int n = 0; n < g_ppEntityCount; n++) {
        ncEntity ent = PP_SpawnEntity(g_ppClass[n], PP_TransformSpawn(g_ppSpawnData[n], instance), instance);
        if (!ent) {
            PP_Clear(instance);
            geometry.Destroy();
            g_ppGeometry[instance] = world;
            g_ppFailed[instance] = true;
            print(sprintf("Parallel Play: arena %i entity creation failed.\n", instance));
            return false;
        }
        PP_Assign(ent, instance);
        /* Output helper entities are constructed by Spawned(). */
        for (entity child = world; (child = nextent(child));) if (child.owner == ent) PP_Inherit(child, ent);
    }
    g_ppReady[instance] = true;
    print(sprintf("Parallel Play: arena %i ready at %v (%i entities).\n", instance, g_ppOffset[instance], g_ppEntityCount));
    return true;
}

void SVPF_parallel_Assign(entity client, int instance)
{
    if (instance < 0 || instance >= PP_MAX_INSTANCES || !g_ppReady[instance]) return;
    /* Explicit participation changes reset an old observer camera. */
    if (is.Client(client)) ((ncSpectator)client).Unspectate();
    client.dimension_see = (float)(1i << instance);
    PP_Assign(client, instance);
    for (entity attachment = world; (attachment = nextent(attachment));)
        if (attachment.owner == client && PP_IsClientAttachment(attachment)) PP_Assign(attachment, instance);
    userinfo.SetInteger(client, "*arena_id", instance);
}

bool SVPF_parallel_Place(entity client, string spawnClass, int slot)
{
    int instance = client.pp_instance;
    entity selected = world;
    int count = 0;
    for (entity spot = world; (spot = find(spot, classname, spawnClass));) {
        if (spot.pp_instance != instance) continue;
        if (!selected || count == slot) selected = spot;
        count++;
    }
    if (!selected && spawnClass == "info_intermission") return SVPF_parallel_Place(client, "info_player_deathmatch", slot);
    if (!selected) return false;
    return Spawn_PlaceAtSpot(client, selected);
}

void SVPF_parallel_Reset(int instance)
{
    if (!g_ppInitialized || instance <= 0 || !g_ppReady[instance]) return;
    PP_Clear(instance);
    g_ppGeneration[instance]++;
    PP_Assign(g_ppGeometry[instance], instance);
    /* Inventory and input helpers survive with their owning client. */
    for (entity client = world; (client = nextent(client));)
        if (client.pp_instance == instance && (is.Client(client) ||
            PP_IsClientAttachment(client))) PP_Assign(client, instance);
    for (int n = 0; n < g_ppEntityCount; n++) {
        ncEntity ent = PP_SpawnEntity(g_ppClass[n], PP_TransformSpawn(g_ppSpawnData[n], instance), instance);
        if (!ent) continue;
        PP_Assign(ent, instance);
        for (entity child = world; (child = nextent(child));) if (child.owner == ent) PP_Inherit(child, ent);
    }
}

void SVPF_parallel_Frame(void)
{
    if (!g_ppInitialized) return;
    for (entity e = world; (e = nextent(e));) {
        if (PP_IsClientAttachment(e)) PP_Inherit(e, e.owner);
        if (!e.pp_generation && e.owner && e.owner.pp_generation) PP_Inherit(e, e.owner);
        if (is.Client(e)) {
            PP_Assign(e, e.pp_instance);
            vector localOrigin = e.origin - g_ppOffset[e.pp_instance];
            if (e.health > 0 && e.movetype == MOVETYPE_WALK &&
                (localOrigin[0] < g_ppMins[0] || localOrigin[0] > g_ppMaxs[0] ||
                 localOrigin[1] < g_ppMins[1] || localOrigin[1] > g_ppMaxs[1] ||
                 localOrigin[2] < g_ppMins[2] || localOrigin[2] > g_ppMaxs[2])) {
                ncEntity player = (ncEntity)e;
                player.Input(e, "Damage", "100000");
            }
        }
    }
}
