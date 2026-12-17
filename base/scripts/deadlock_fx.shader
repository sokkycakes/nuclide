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
