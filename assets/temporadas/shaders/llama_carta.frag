#version 440

// llama_carta.frag — fuego que sube por detrás de una carta o de un abanico de
// cartas (DecoracionPoker.qml). Mismo ruido y misma paleta que llama.frag (el
// marco), pero sobre una base recta con los bordes laterales fundidos.
//
//   base   : altura (0 abajo .. 1 arriba) desde la que nace la llama
//   ancho  : semiancho de la hoguera (0..0.5)
//   alto   : lo que sube la llama por encima de la base
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float base;
    float ancho;
    float alto;
} ubuf;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float ruido(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * ruido(p);
        p = p * 2.03 + vec2(1.7, 9.2);
        a *= 0.5;
    }
    return v;
}

void main() {
    float t = ubuf.time;
    float x = qt_TexCoord0.x - 0.5;
    float y = 1.0 - qt_TexCoord0.y;
    float h = (y - ubuf.base) / ubuf.alto;              // 0 en la base, 1 en la punta

    // El aire mueve la llama más cuanto más sube.
    x += (ruido(vec2(y * 5.0 - t * 1.7, t * 0.6)) - 0.5) * 0.16 * clamp(h, 0.0, 1.0);
    float lado = abs(x) / ubuf.ancho;

    vec2 p = vec2(x * 9.0, y * 5.0 - t * 1.9);
    float n = fbm(p + fbm(p * 1.3 + vec2(0.0, -t)) * 1.6);

    // Hoguera: más alta en el centro, comida por el ruido en las puntas.
    float perfil = 1.0 - 0.45 * lado * lado;
    float dens = perfil - h * 0.86 + (n - 0.5) * 1.35;
    float forma = smoothstep(0.10, 0.62, dens);
    forma *= smoothstep(1.12, 0.72, lado) * smoothstep(-0.06, 0.26, h);
    // Nada llega al borde del recuadro.
    forma *= smoothstep(0.0, 0.05, qt_TexCoord0.y) * smoothstep(0.5, 0.45, abs(qt_TexCoord0.x - 0.5));

    vec3 color = mix(vec3(0.45, 0.06, 0.01), vec3(1.0, 0.42, 0.07), smoothstep(0.15, 0.65, forma));
    color = mix(color, vec3(1.0, 0.88, 0.48), smoothstep(0.55, 1.15, dens) * smoothstep(0.6, 1.0, forma));
    float alfa = forma * 0.92 * ubuf.qt_Opacity;
    fragColor = vec4(color * alfa, alfa);
}
