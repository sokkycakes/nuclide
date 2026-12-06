textures/dirge/sparkle_atlas
{
    cull disable
    sort additive
    nomipmaps
    nopicmip
    program dirge_sparkle
    {
        clampmap textures/dirge/sparkle_atlas.png
        blendfunc GL_ONE GL_ONE
        rgbGen vertex
        alphaGen vertex
    }
}
