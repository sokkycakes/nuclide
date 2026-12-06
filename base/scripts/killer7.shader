// Shared forced material: $diffuse keeps each mesh's existing skin/HL atlas.
// Disable additive realtime-light passes: they would wash out the toon bands.
models/player/killer7_cel
{
    cull disable
    surfaceparm nodlight
    program killer7_skin
    {
        map $diffuse
        rgbGen lightingDiffuse
        alphaFunc GE128
        depthWrite
    }
    {
        clampmap $nearest:$nosrgb:textures/killer7/dan_toon.tga
    }
    {
        clampmap $linear:$nosrgb:textures/killer7/dan_gradation.tga
    }
}

// Boss keeps its charcoal skin, with red in the same authored shadow bands.
models/player/arch_boss_cel
{
    cull disable
    surfaceparm nodlight
    program killer7_skin#ARCH_BOSS
    {
        map $diffuse
        rgbGen lightingDiffuse
        alphaFunc GE128
        depthWrite
    }
    {
        clampmap $nearest:$nosrgb:textures/killer7/dan_toon.tga
    }
    {
        clampmap $linear:$nosrgb:textures/killer7/dan_gradation.tga
    }
}
