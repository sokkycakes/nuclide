/* Killer7 character material; scope the override to the base hero draw so
 * guard/lunge/onion passes keep their own materials and entity state. */
#ifdef CLIENT
var bool autocvar_cg_killer7Cel = true;
/* Retained as an opt-in experiment. Normal Joker colors are baked texture layers. */
var bool autocvar_cg_jokerGradient = false;
float g_killer7CelShader;
float g_archBossCelShader;
float g_jokerGradientShader;
float g_heroPlayerSkins;

bool
HeroCel_HasPlayerColorLayers(entity actor)
{
    string modelName = actor.model;
    if (!STRING_SET(modelName))
        modelName = modelnameforindex(actor.modelindex);
    switch (modelName) {
    case "models/player/jennifer2/jennifer2.mdl":
    case "models/player/collier.iqm":
    case "models/player/joker.iqm":
    case "models/player/mhp3_hunter.iqm":
    case "models/player/archstiletto_boss.iqm":
    case "models/player/damus.iqm":
        return true;
    }
    return false;
}

bool
HeroCel_IsChallenger(entity actor, string modelName)
{
    /* CSQC player .team is not networked; use authoritative scoreboard userinfo.
     * Re-evaluate at draw time so boss rotation/team changes cannot leave a tint. */
    return modelName != "models/player/archstiletto_boss.iqm"
        && actor.entnum > 0
        && serverinfo.GetString("mode") == "archstiletto"
        && getplayerkeyfloat(actor.entnum - 1, "*team") == 2;
}

void
HeroCel_AddEntity(entity actor)
{
    float savedShader = actor.forceshader;
    if (!savedShader) {
        /* Networked players only carry modelindex; .model stays empty. */
        string modelName = actor.model;
        if (!STRING_SET(modelName))
            modelName = modelnameforindex(actor.modelindex);
        /* Skin color overrides preserve userinfo and ordinary cel lighting.
         * Keep the CHALLENGER grading materials on disk for future reuse. */
        switch (modelName) {
        case "models/player/jennifer2/jennifer2.mdl":
        case "models/player/collier.iqm":
    case "models/player/collier.iqm":
        case "models/player/joker.iqm":
        case "models/player/mhp3_hunter.iqm":
        case "models/player/archstiletto_boss.iqm":
        case "models/player/damus.iqm":
            string skinData = HeroPlayerSkinData(actor.modelindex, ((ncRenderableEntity)actor).m_geomsetField);
            if (HeroCel_IsChallenger(actor, modelName))
                skinData = strcat(skinData, "q1lower 0x2f3fb7\n");
            if (!g_heroPlayerSkins)
                g_heroPlayerSkins = hash_createtab(32, HASH_REPLACE);
            float skinHandle = hash_get(g_heroPlayerSkins, skinData, 0);
            if (!skinHandle) {
                skinHandle = loadcustomskin("", skinData);
                hash_add(g_heroPlayerSkins, skinData, skinHandle);
            }
            applycustomskin(actor, skinHandle);
            break;
        }
        if (autocvar_cg_jokerGradient && modelName == "models/player/joker.iqm") {
            if (!g_jokerGradientShader)
                g_jokerGradientShader = shaderforname("models/player/joker_gradient");
            actor.forceshader = g_jokerGradientShader;
        } else if (autocvar_cg_killer7Cel) switch (modelName) {
        case "models/player/jennifer2/jennifer2.mdl":
        case "models/player/collier.iqm":
    case "models/player/collier.iqm":
        case "models/player/joker.iqm":
        case "models/player/mhp3_hunter.iqm":
        case "models/player/damus.iqm":
            if (!g_killer7CelShader)
                g_killer7CelShader = shaderforname("models/player/killer7_cel");
            actor.forceshader = g_killer7CelShader;
            break;
        case "models/player/archstiletto_boss.iqm":
            if (!g_archBossCelShader)
                g_archBossCelShader = shaderforname("models/player/arch_boss_cel");
            actor.forceshader = g_archBossCelShader;
            break;
        }
    }
    addentity(actor);
    actor.forceshader = savedShader;
}
#endif
