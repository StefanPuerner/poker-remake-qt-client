#version 440

// allin_fuego.frag — llamas que se levantan en todo el riel durante el all-in de
// fuego. Mismo fuego procedural que llama.frag (fBm con deformación de dominio),
// pero siguiendo el contorno de la mesa (píldora o elipse): el ruido fluye hacia fuera
// según la normal del contorno, sin costuras, y la llama nace en el riel y se apaga
// hacia fuera. `env` (0..1) es la curva de subida y bajada del efecto.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 size;
    vec2 centro;     // paño en elipse (la mesa de la partida)
    vec2 radios;
    float elipse;    // 0 = píldora que llena el Item
    float riel;      // ancho del canto en la píldora
    float k;         // px por unidad de dibujo (la mesa mide 600)
    float env;
    float azar;      // para que cada vez salgan otras llamas
};

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) { v += a * ruido(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
    return v;
}

void main() {
    if (env <= 0.001) { fragColor = vec4(0.0); return; }
    vec2 px = qt_TexCoord0 * size;
    float d;     // px hacia fuera desde el borde del paño
    vec2 n;      // normal del contorno, hacia fuera
    if (elipse > 0.5) {
        vec2 rel = px - centro;
        vec2 gr = rel / (radios * radios);
        float k0 = length(rel / radios), k1 = max(length(gr), 1e-6);
        d = k0 * (k0 - 1.0) / k1;
        n = gr / k1;
    } else {
        vec2 mitad = size * 0.5, rel = px - mitad;
        float r = mitad.y;
        vec2 q = abs(rel) - vec2(mitad.x - r, 0.0);
        d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r + riel;
        n = normalize(rel - vec2(clamp(rel.x, -(mitad.x - r), mitad.x - r), 0.0) + vec2(1e-4));
    }
    float t = time;
    // Altura sobre el canto: 0 en su mitad, positiva hacia fuera.
    float h = d / (28.0 * k) - 0.4;
    float sube = 1.0 - smoothstep(-0.4, 1.9 * env, h);
    float dentro = smoothstep(-1.4, -0.5, h);
    float caida = sube * dentro;
    if (caida <= 0.0) { fragColor = vec4(0.0); return; }

    vec2 p = px / (34.0 * k) - n * t * 2.2 + vec2(azar, azar * 0.37);
    float deform = fbm(p * 1.2 - n * t * 0.9);
    float llama = fbm(p + deform * 2.3);
    float forma = smoothstep(0.38, 0.8, llama * (0.55 + caida)) * caida * env;

    vec3 carbon = vec3(0.45, 0.07, 0.01);
    vec3 naranja = vec3(1.0, 0.45, 0.08);
    vec3 nucleo = vec3(1.0, 0.92, 0.6);
    vec3 col = mix(carbon, naranja, smoothstep(0.25, 0.65, forma));
    col = mix(col, nucleo, smoothstep(0.7, 1.0, forma));
    float a = clamp(forma * 1.2, 0.0, 1.0);
    fragColor = vec4(col * a, a) * qt_Opacity;
}
