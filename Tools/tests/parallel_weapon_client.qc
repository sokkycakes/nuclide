/* Diagnostic client, linked only by the respawn integration test. */
__wrap void Entity_EntityUpdate(float type, float isNew)
{
    if (type == ENT_WEAPON && isNew) {
        print(sprintf("WEAPON_CTORS t=%g self=%i weapon=%i item=%i physics=%i surface=%i render=%i\n",
            time, (int)num_for_edict(self), (int)ncWeapon::ncWeapon,
            (int)ncItem::ncItem, (int)ncPhysicsEntity::ncPhysicsEntity,
            (int)ncSurfacePropEntity::ncSurfacePropEntity, (int)ncRenderableEntity::ncRenderableEntity));
        print(sprintf("WEAPON_BASE_CTORS entity=%i trigger=%i io=%i\n",
            (int)ncEntity::ncEntity, (int)ncTrigger::ncTrigger, (int)ncIO::ncIO));
    }
    prior(type, isNew);
}
