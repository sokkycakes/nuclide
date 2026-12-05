// One posed model-space gradient across every mesh, with a geometric coat mask.
!!ver 100 150
!!permu SKELETAL
!!permu FRAMEBLEND
!!permu FOG
!!permu FAKESHADOWS
!!cvardf r_glsl_pcf
!!cvarf r_joker_gradient_dark=0.24
!!cvarf r_joker_gradient_light=1.0
!!samps 1
!!samps =FAKESHADOWS shadowmap
#include "sys/defs.h"
#include "glsl/challenger_grade.h"
varying vec2 tc;
varying float model_height;
varying float jacket_mask;
varying float shape_light;
#ifdef FAKESHADOWS
varying vec4 shadow_tc;
#endif
#ifdef VERTEX_SHADER
#include "sys/skeletal.h"
void main()
{
    vec3 p,n,s,t;
    gl_Position = skeletaltransform_wnst(p,n,s,t);
    tc = v_texcoord;
    model_height = p.z;
    jacket_mask = v_colour.r;
    // Gentle form shading keeps the face readable without hard toon bands.
    shape_light = 0.8 + 0.2 * max(dot(normalize(n), normalize(vec3(0.5,-0.3,0.8))), 0.0);
#ifdef FAKESHADOWS
    shadow_tc = l_cubematrix * vec4(p,1.0);
#endif
}
#endif
#ifdef FRAGMENT_SHADER
#include "sys/fog.h"
#ifdef FAKESHADOWS
#include "sys/pcf.h"
#endif
uniform float cvar_r_joker_gradient_dark;
uniform float cvar_r_joker_gradient_light;
void main()
{
    // Keep the existing hair/face cutout silhouettes, discard painted RGB.
    if (texture2D(s_t0,tc).a < 0.5) discard;
    float height = smoothstep(-36.006,42.263,model_height);
    float shade = mix(cvar_r_joker_gradient_dark,cvar_r_joker_gradient_light,height);
    vec3 tint = mix(e_uppercolour,e_lowercolour,clamp(jacket_mask,0.0,1.0));
    vec4 color = vec4(tint * shade * shape_light,1.0);
#ifdef FAKESHADOWS
    color.rgb *= ShadowmapFilter(s_shadowmap,shadow_tc);
#endif
    color *= e_colourident;
#ifdef CHALLENGER
    color.rgb = ChallengerGrade(color.rgb);
#endif
    gl_FragColor = fog4(color);
}
#endif
