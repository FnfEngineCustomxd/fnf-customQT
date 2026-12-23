#pragma header

uniform float iTime;
uniform float intensity;
uniform float tinte;

float rand(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void main() {
    vec2 uv = openfl_TextureCoordv;
    float t = floor(iTime * 12.0);

    // Franjas horizontales que se desplazan
    float band = floor(uv.y * 24.0);
    float jump = step(0.82, rand(vec2(band, t)));
    uv.x += (rand(vec2(t, band)) - 0.5) * 0.09 * jump * intensity;

    // Bloques corruptos
    vec2 block = floor(uv * vec2(16.0, 9.0));
    float bad = step(0.95, rand(block + t));
    uv += vec2(0.03, 0.0) * bad * intensity;

    // Separacion de colores
    float ab = (0.003 + 0.009 * jump) * intensity;
    vec4 base = flixel_texture2D(bitmap, uv);
    float r = flixel_texture2D(bitmap, uv + vec2(ab, 0.0)).r;
    float b = flixel_texture2D(bitmap, uv - vec2(ab, 0.0)).b;
    vec3 col = vec3(r, base.g, b);

    // Tinte azul de pantallazo de Windows
    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    vec3 blue = mix(vec3(0.0, 0.25, 0.70), vec3(1.0), smoothstep(0.35, 0.95, lum));
    col = mix(col, blue, tinte);

    // Scanlines
    col *= 1.0 - 0.12 * step(0.5, fract(uv.y * 180.0)) * intensity;

    gl_FragColor = vec4(col * base.a, base.a);
}
