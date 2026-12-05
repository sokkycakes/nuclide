models/player/joker_gradient
{
    cull disable
    surfaceparm nodlight
    program joker_gradient
    {
        map $diffuse
        rgbGen vertex
        alphaFunc GE128
        depthWrite
    }
}
