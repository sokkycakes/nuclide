@tool
extends RefCounted
## Values remain in native FTE units and argument order. Optional arguments are
## never silently supplied: their absence can change engine defaults.
const CHOICES := {
	"type": ["normal", "texturedspark", "spark", "beam", "decal", "cdecal"],
	"blend": ["add", "addc", "blendalpha", "premul_blend", "premul_add", "premul_subtract", "subtract", "invmoda", "invmodc", "blendcolour", "rtsmoke"],
	"spawnmode": ["ball", "box", "circle", "spiral", "tracer", "uniformcircle", "telebox", "lavasplash"],
	"rampmode": ["none", "lerp", "nearest", "delta"]
}
const DEFAULTS := {
	"model":"\"\" frame=0 framerate=1 scalemin=1 scalemax=1 alpha=1 fullbright",
	"type":"normal", "texture":"textures/vfx_zoo/glow", "shader":"", "blend":"add", "tcoords":"0 0 1 1", "atlas":"4 0 3",
	"count":"1", "countspacing":"16", "die":"1", "scale":"16", "scalefactor":"1", "scaledelta":"0", "stretchfactor":"0.05",
	"alpha":"1", "alpharand":"0", "alphadelta":"-1", "rgbf":"1 1 1", "rgbrandf":"0 0 0", "rgbdeltaf":"0 0 0", "rgbdeltatime":"1",
	"spawnmode":"ball", "spawnorg":"0", "randomvel":"0", "veladd":"0", "orgadd":"0", "orgbias":"0 0 0", "velbias":"0 0 0",
	"orgwrand":"0 0 0", "velwrand":"0 0 0", "gravity":"0", "friction":"0", "rotation":"0 360 -30 30",
	"rampmode":"lerp", "ramp":"255 255 255 1 16", "cliptype":"", "clipbounce":"0.8", "clipcount":"1", "assoc":"",
	"lightradius":"128", "lightrgb":"1 0.5 0.1", "lighttime":"0.3", "lightradiusfade":"256", "lightshadows":"0",
	"beamtexstep":"32", "beamtexspeed":"0", "step":"8", "spawnchance":"1", "spawntime":"0"
}
const HELP := {
	"model":"Replaces this layer's sprites with native model instances. Models use their own material, scale, color and frame lifetime; sprite size/color ramps do not drive them.",
	"count":"Particles per emission. Additional native arguments are preserved.",
	"die":"Lifetime in seconds: MAXIMUM, then optional MINIMUM (FTE order).",
	"scale":"Minimum, optional maximum. FTE's historical scale is four times the rendered world size.",
	"scalefactor":"Distance scaling: 1 follows perspective like world geometry; 0 maintains screen size.",
	"scaledelta":"Native scale change per second.",
	"alpha":"Initial opacity.", "alphadelta":"Signed opacity change per second; negative values fade out.",
	"rgbf":"Initial RGB, 0..1. HDR values can be entered numerically.",
	"rgb":"Initial RGB, 0..255. Preserved in native units.",
	"ramp":"Evenly spaced lifetime stop: RGB (0..255), opacity, native scale, optional rotation.",
	"rampmode":"Lerp interpolates equally spaced stops over each particle's lifetime. Delta has different native semantics.",
	"spawnorg":"Emission radius: horizontal, optional vertical.",
	"randomvel":"Initial random speed: horizontal, optional vertical, in Quake units/second.",
	"velbias":"World velocity offset XYZ. FTE Z is UP. 32 Quake units = 1 Godot meter in this project.",
	"orgbias":"World position offset XYZ, in Quake units. FTE Z is UP.",
	"gravity":"Downward acceleration in Quake units/second squared. Negative rises.",
	"rotation":"Start minimum, start maximum, speed minimum, speed maximum, in degrees.",
	"texture":"Game-relative texture path, typically without extension. PNG, TGA and JPG thumbnails supported.",
	"tcoords":"UV rectangle, optional coordinate divisor, random range, and stride. Does not change texture pixels.",
	"cliptype":"Native effect spawned on collision. Use the same effect name for bounce behavior.",
	"lightrgb":"Dynamic light RGB intensity, independent of particle color; values above 1 supported.",
	"shader":"Native FTE shader name. Nested shader definitions remain available in Layer source.",
	"stretchfactor":"Spark stretch with velocity. Negative values give fixed length sparks."
}
const GROUPS := {
	"Appearance": ["type", "texture", "shader", "blend", "tcoords", "atlas", "scale", "scalefactor", "scaledelta", "stretchfactor", "alpha", "alphadelta", "alpharand", "rgb", "rgbf", "rgbrand", "rgbrandf", "rgbdelta", "rgbdeltaf", "rgbdeltatime", "rotation"],
	"Emission": ["count", "countspacing", "die", "spawnmode", "spawnorg", "spawnchance", "spawntime", "step"],
	"Motion & collision": ["randomvel", "veladd", "velbias", "orgadd", "orgbias", "velwrand", "orgwrand", "gravity", "friction", "cliptype", "clipbounce", "clipcount"],
	"Lifetime ramp": ["rampmode", "ramp", "rampindex", "rampindexlist"],
	"Light": ["lightradius", "lightrgb", "lighttime", "lightradiusfade", "lightshadows"],
	"Model": ["model", "count", "spawnmode", "spawnorg", "randomvel", "velbias", "gravity", "rotation"]
}
const OPTIONAL := {"scale":2, "die":2, "count":3, "randomvel":2, "spawnorg":2, "friction":3, "step":2, "ramp":6, "tcoords":7, "atlas":3}
const ARGUMENTS := {"scale":["Minimum", "Maximum"], "die":["Maximum (s)", "Minimum (s)"], "randomvel":["Horizontal", "Vertical"], "spawnorg":["Horizontal", "Vertical"], "ramp":["Red", "Green", "Blue", "Opacity", "Scale", "Rotation"], "rgbf":["Red", "Green", "Blue"], "rgb":["Red", "Green", "Blue"], "lightrgb":["Red", "Green", "Blue"], "rotation":["Start min", "Start max", "Speed min", "Speed max"], "velbias":["X", "Y", "Z (up)"], "orgbias":["X", "Y", "Z (up)"]}

static func tokens(line: String) -> PackedStringArray:
	return line.get_slice("//", 0).strip_edges().replace("\t", " ").split(" ", false)

static func numbers(values: PackedStringArray) -> bool:
	if values.is_empty(): return false
	for value in values:
		if not value.is_valid_float(): return false
	return true
