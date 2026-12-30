// Guard Break stun stars (src/client/stun_stars.qc): untextured, vertex
// coloured, alpha blended and unlit so they read in dark corners.
textures/vfx/stun_star
{
	cull disable
	sort nearest
	{
		map $whiteimage
		blendFunc blend
		rgbGen vertex
		alphaGen vertex
	}
}
