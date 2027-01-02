juliet_orb/body
{
    cull disable
    sort blend
    {
        map textures/juliet_orb/body
        blendFunc GL_SRC_ALPHA GL_ONE_MINUS_SRC_ALPHA
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}

juliet_orb/aura
{
    cull disable
    sort additive
    {
        map textures/juliet_orb/aura
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}

juliet_orb/arcs1
{
    cull disable
    sort additive
    {
        map textures/juliet_orb/arcs1
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}

juliet_orb/arcs2
{
    cull disable
    sort additive
    {
        map textures/juliet_orb/arcs2
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}

juliet_orb/arcs3
{
    cull disable
    sort additive
    {
        map textures/juliet_orb/arcs3
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}

juliet_orb/burst
{
    cull disable
    sort additive
    {
        map textures/juliet_orb/burst
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}
