// Wall-jump pulse ring, drawn flat on the wall by ncPlayer::UpdateDeadlockMoveFX.
// Texture: Deadlock particle_ring_wave_8 (wall_jump_dust_ring).
textures/particles/deadlock/walljump_ring
{
    cull disable
    sort additive
    surfaceParm nolightmap
    {
        map textures/particles/deadlock/dl_ring_dust.png
        rgbGen vertex
        alphaGen vertex
        blendFunc GL_SRC_ALPHA GL_ONE_MINUS_SRC_ALPHA
    }
}

// Wall-jump trail ribbons (ncPlayer::UpdateDeadlockMoveFX / DeadlockTrail_Render).
// Textures run S along the trail. Deadlock air_jump_trail: beam_generic_2.
textures/particles/deadlock/walljump_trail
{
    cull disable
    sort additive
    surfaceParm nolightmap
    {
        map textures/particles/deadlock/dl_beam.png
        rgbGen vertex
        alphaGen vertex
        blendFunc GL_SRC_ALPHA GL_ONE
    }
}

textures/particles/deadlock/walljump_trail_soft
{
    cull disable
    sort additive
    surfaceParm nolightmap
    {
        map textures/particles/deadlock/dl_beam_soft.png
        rgbGen vertex
        alphaGen vertex
        blendFunc GL_SRC_ALPHA GL_ONE
    }
}
