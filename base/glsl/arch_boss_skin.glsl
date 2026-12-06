// Boss-only charcoal material; original textures, cutouts and animated lighting.
!!ver 100 150
!!permu SKELETAL
!!permu FOG
!!samps diffuse
#include "sys/defs.h"
varying vec2 tc;
varying vec3 light;
#ifdef VERTEX_SHADER
#include "sys/skeletal.h"
void main() {
    vec3 w, n, s, t;
    gl_Position = skeletaltransform_wnst(w, n, s, t);
    tc = v_texcoord;
    light = e_light_ambient + e_light_mul * dot(n, e_light_dir);
}
#endif
#ifdef FRAGMENT_SHADER
#include "sys/fog.h"
void main() {
    vec4 texel = texture2D(s_diffuse, tc);
    if (texel.a < 0.5) discard;
    float gray = dot(texel.rgb, vec3(0.2126, 0.7152, 0.0722));
    float lighting = dot(max(light * e_lmscale.rgb, vec3(0.0)), vec3(0.2126, 0.7152, 0.0722));
    // Compress into charcoal while retaining seams, armor detail and shading.
    vec3 body = vec3((0.055 + gray * 0.36) * lighting);
    gl_FragColor = fog4(vec4(body, texel.a) * e_colourident);
}
#endif
