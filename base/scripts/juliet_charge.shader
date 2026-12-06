juliet_charge/view_glow
{
    cull disable
    sort additive
    {
        map textures/vfx_zoo/glow
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}

juliet_charge/view_ring
{
    cull disable
    sort additive
    {
        map textures/vfx_zoo/ring
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}

juliet_charge/world_glow
{
    cull disable
    sort additive
    {
        map textures/vfx_zoo/glow
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}

juliet_charge/world_ring
{
    cull disable
    sort additive
    {
        map textures/vfx_zoo/ring
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
        depthFunc lequal
    }
}


