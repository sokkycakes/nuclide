// Preserve the source texture cutouts on the skeletal hunter model.
models/player/mhp3_hunter/face000_face
{
    cull disable
    diffusemap models/player/mhp3_hunter/face000_face.png
    program defaultskin#ALPHATEST=>=0.5
    {
        map models/player/mhp3_hunter/face000_face.png
        rgbGen lightingDiffuse
        alphaFunc GE128
        depthWrite
    }
}
models/player/mhp3_hunter/hair004_hair
{
    cull disable
    diffusemap models/player/mhp3_hunter/hair004_hair.png
    program defaultskin#ALPHATEST=>=0.5
    {
        map models/player/mhp3_hunter/hair004_hair.png
        rgbGen lightingDiffuse
        alphaFunc GE128
        depthWrite
    }
}
models/player/mhp3_hunter/wroggi_mail_chest_001
{
    cull disable
    diffusemap models/player/mhp3_hunter/wroggi_mail_chest_001.png
    program defaultskin#ALPHATEST=>=0.5
    {
        map models/player/mhp3_hunter/wroggi_mail_chest_001.png
        rgbGen lightingDiffuse
        alphaFunc GE128
        depthWrite
    }
}
