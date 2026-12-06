// Role-specific grading after the model's own texture/player colors and shading.
models/player/challenger_cel
{
    cull disable
    surfaceparm nodlight
    program killer7_skin#CHALLENGER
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
models/player/challenger_stock
{
    cull disable
    surfaceparm nodlight
    program defaultskin#CHALLENGER
    {
        map $diffuse
        rgbGen lightingDiffuse
        alphaFunc GE128
        depthWrite
    }
}
models/player/challenger_gradient
{
    cull disable
    surfaceparm nodlight
    program joker_gradient#CHALLENGER
    {
        map $diffuse
        rgbGen vertex
        alphaFunc GE128
        depthWrite
    }
}
