// Clip Studio blend stack: #00C1FF, Vivid Light 10%, then Hue 25%.
// Cel materials apply this before their lighting ramp. Never changes userinfo.
#if defined(FRAGMENT_SHADER) && defined(CHALLENGER)
vec3 ChallengerGrade(vec3 color)
{
    vec3 base = clamp(color, 0.0, 1.0);
    // Vivid Light is color burn below .5 and color dodge above .5.
    // For this cyan, red is burn(0), green dodge(193/255), blue dodge(1).
    vec3 vivid = vec3(0.0, min(1.0, base.g / (2.0 * (1.0 - 193.0/255.0))), 1.0);
    base = mix(base, vivid, 0.10);
    // Nonseparable Hue: keep the base's saturation and weighted luminosity.
    float saturation = max(base.r, max(base.g, base.b)) - min(base.r, min(base.g, base.b));
    vec3 hue = vec3(0.0, 193.0/255.0, 1.0) * saturation;
    const vec3 lumWeights = vec3(0.30, 0.59, 0.11);
    float luminance = dot(base, lumWeights);
    hue += vec3(luminance - dot(hue, lumWeights));
    float lo = min(hue.r, min(hue.g, hue.b));
    float hi = max(hue.r, max(hue.g, hue.b));
    if (lo < 0.0) hue = vec3(luminance) + (hue - vec3(luminance)) * luminance / max(luminance - lo, 0.00001);
    if (hi > 1.0) hue = vec3(luminance) + (hue - vec3(luminance)) * (1.0-luminance) / max(hi-luminance, 0.00001);
    return mix(base, hue, 0.25);
}
#endif
