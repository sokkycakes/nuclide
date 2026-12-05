!!ver 110
!!samps 1
#include "sys/defs.h"
varying vec2 tc;
varying vec4 gs_tint;
#ifdef VERTEX_SHADER
void main() {
    tc = v_texcoord;
    gs_tint = v_colour;
    gl_Position = ftetransform();
}
#endif
#ifdef FRAGMENT_SHADER
void main() {
    vec4 texel = texture2D(s_t0, tc);
    vec3 rgb = clamp(texel.rgb * gs_tint.rgb * (255.0 / 128.0), vec3(0.0), vec3(1.0));
    float alpha = texel.a * gs_tint.a * (255.0 * 255.0 / (128.0 * 128.0));
    gl_FragColor = vec4(rgb * alpha, 1.0);
}
#endif
