/* Observe actual network role changes before prediction can mask a bad hull. */
.bool archHullWasBoss;
.bool archHullReportedRestore;
__wrap void Entity_EntityUpdate(float type, float isNew)
{
    ncPlayer pl=(ncPlayer)self;
    prior(type,isNew);
    if (type != ENT_PLAYER || pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)) return;
    if (pl.declclass == "hero_archstiletto_boss") {
        if (pl.mins != VEC_HULL_MIN || pl.maxs != VEC_HULL_MAX)
            error(sprintf("ARCH_HULL_FAIL: boss mins=%v maxs=%v",pl.mins,pl.maxs));
        pl.archHullWasBoss=true;
    } else if (pl.archHullWasBoss) {
        if (pl.scale != 1 || pl.mins != VEC_HULL_MIN || pl.maxs != VEC_HULL_MAX)
            error(sprintf("ARCH_HULL_FAIL: restored mins=%v maxs=%v scale=%g",pl.mins,pl.maxs,pl.scale));
        if (!pl.archHullReportedRestore) {
            print(sprintf("ARCH_HULL_RESTORED: ent=%g local=%i mins=%v maxs=%v\n",
                pl.entnum,(int)(pl.entnum==player_localnum+1),pl.mins,pl.maxs));
            pl.archHullReportedRestore=true;
        }
    }
}
