textures/dirge/axe_trail
{
    cull disable
    sort additive
    nomipmaps
    nopicmip
    program dirge_axe_trail
    {
        clampmap textures/dirge/axe_trail.png
        blendfunc GL_ONE GL_ONE
        rgbGen vertex
        alphaGen vertex
    }
}

textures/dirge/axe_trail_view
{
    cull disable
    sort additive
    nomipmaps
    nopicmip
    program dirge_axe_trail_view
    {
        clampmap textures/dirge/axe_trail.png
        blendfunc GL_ONE GL_ONE
        rgbGen vertex
        alphaGen vertex
    }
}

