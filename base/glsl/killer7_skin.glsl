// Killer7 FUJITA material path: vertex-lit RG lookup, then alpha-masked colour.
// See docs/workflows/killer7-character-shaders.md for source and adaptations.
!!ver 100 150
!!permu SKELETAL
!!permu FRAMEBLEND
!!permu FOG
!!permu UPPERLOWER
!!permu FAKESHADOWS
!!cvardf r_glsl_pcf
!!cvarf r_killer7_ambient=0.2
!!cvarf r_killer7_diffuse=1.0
!!cvarf r_killer7_keylight=1
!!cvar3f r_killer7_keydir=-0.45 0.55 0.7
!!samps 3
!!samps =UPPERLOWER upper lower
!!samps =FAKESHADOWS shadowmap
#include "sys/defs.h"
#include "glsl/challenger_grade.h"
varying vec2 tc;
varying vec2 ramp_tc;
varying vec3 grade_tc;
#ifdef FAKESHADOWS
varying vec4 shadow_tc;
#endif

#ifdef VERTEX_SHADER
#include "sys/skeletal.h"
uniform float cvar_r_killer7_ambient;
uniform float cvar_r_killer7_diffuse;
uniform float cvar_r_killer7_keylight;
uniform vec3 cvar_r_killer7_keydir;
void main()
{
    vec3 w, n, s, t;
    gl_Position = skeletaltransform_wnst(w, n, s, t);
#ifdef FAKESHADOWS
    shadow_tc = l_cubematrix * vec4(w, 1.0);
#endif
    tc = v_texcoord;
    // GX_DF_CLAMP, followed by GX_TG_SRTG / GX_TG_COLOR0. Lighting is
    // computed at vertices BEFORE interpolation, as on the original hardware.
    // Never apply Quake overbright AFTER the ramp.
    vec3 lighting;
    if (cvar_r_killer7_keylight > 0.0)
    {
        // Killer7 / NMH style: the character carries its own key light, so
        // the bands exist on fullbright or flat-ambient maps too.
        // keydir is the direction TOWARD the light. Mode 1: camera space
        // (x right, y up, z toward the viewer). Mode 2: world space.
        vec3 keyWorld = normalize(cvar_r_killer7_keydir);
        if (cvar_r_killer7_keylight < 2.0)
            keyWorld = normalize(vec3(dot(m_view[0].xyz, keyWorld),
                dot(m_view[1].xyz, keyWorld), dot(m_view[2].xyz, keyWorld)));
        // world -> model: multiply by the transposed model rotation.
        vec3 keyModel = normalize(vec3(dot(m_model[0].xyz, keyWorld),
            dot(m_model[1].xyz, keyWorld), dot(m_model[2].xyz, keyWorld)));
        float ndotl = max(dot(normalize(n), keyModel), 0.0);
        lighting = vec3(cvar_r_killer7_ambient + cvar_r_killer7_diffuse * ndotl);
    }
    else
    {
        // Engine lightgrid lighting. FTE's Quake ambient term is much
        // brighter than the authored GX scenes; the cvars bridge that.
        lighting = e_light_ambient * cvar_r_killer7_ambient
            + e_light_mul * cvar_r_killer7_diffuse * max(dot(normalize(n), e_light_dir), 0.0);
    }
    ramp_tc = clamp(lighting.rg, 0.0, 1.0);
    // Original projection gradient with its 0.33 camera-pitch dead zone.
    // Killer7 is Y-up; FTE is Z-up. m_view row 2 is camera-backward.
    float pitch = -m_view[2][2];
    float offset = 0.5 + sign(pitch) * 0.5 * max(abs(pitch) - 0.33, 0.0) / 0.67;
    grade_tc = vec3(gl_Position.xy * 0.5 + vec2(0.5, offset) * gl_Position.w, gl_Position.w);
}
#endif

#ifdef FRAGMENT_SHADER
#include "sys/fog.h"
#ifdef FAKESHADOWS
#include "sys/pcf.h"
#endif
void main()
{
    vec4 base = texture2D(s_t0, tc);
    if (base.a < 0.5) discard;
#ifdef UPPER
    vec4 upper = texture2D(s_upper, tc);
    base.rgb += upper.rgb * e_uppercolour * upper.a;
#endif
#ifdef LOWER
    vec4 lower = texture2D(s_lower, tc);
    base.rgb += lower.rgb * e_lowercolour * lower.a;
#endif
    // Team grading affects the material, not the cel ramp or its shadows.
#ifdef CHALLENGER
    base.rgb = ChallengerGrade(base.rgb);
#endif
    // Dan's TEX_COLORMAP_ALPHA_MASK gradation is a diffuse stage, before toon.
    vec4 grade = texture2D(s_t2, grade_tc.xy / grade_tc.z);
    base.rgb = mix(base.rgb, grade.rgb, grade.a);
    vec4 ramp = texture2D(s_t1, ramp_tc);
#ifdef ARCH_BOSS
    // Keep the authored cel bands; only the boss's shadow colour changes.
    ramp.rgb = vec3(0.5, 0.0, 0.0);
#endif
    // FUJITA MObjMakeTExp: (1 - TEXA) * diffuse + TEXA * TEXRGB.
    // Ramp alpha shades the colour; it never makes the character transparent.
    base.rgb = mix(base.rgb, ramp.rgb, ramp.a);
#ifdef FAKESHADOWS
    base.rgb *= ShadowmapFilter(s_shadowmap, shadow_tc);
#endif
    base *= e_colourident;
    gl_FragColor = fog4(base);
}
#endif
