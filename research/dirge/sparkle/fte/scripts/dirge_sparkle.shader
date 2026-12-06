textures/dirge/sparkle_atlas
{
    cull disable
    sort additive
    nomipmaps
    nopicmip
    program dirge_sparkle
    {
        map textures/dirge/sparkle_atlas.png
        blendfunc GL_SRC_ALPHA GL_ONE
        rgbGen vertex
        alphaGen vertex
    }
}
