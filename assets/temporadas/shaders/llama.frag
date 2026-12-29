#version 440

// llama.frag — llamas procedurales que suben desde el aro de un marco.
// Ruido fBm con deformación de dominio: la forma cambia de forma caótica,
// no una trayectoria fija. Solo se pinta FUERA del disco del aro (h > 0) y
// se apaga hacia fuera; la paleta va de rojo carbón a amarillo blanco en el núcleo.
//
// Uniforms (los declara ShaderEffect en EfectosMarco.qml):
//   time   : segundos, avanza sin parar
//   radio  : radio del aro en coordenadas normalizadas del item (0..0.5)
//
// Premultiplicado: el color ya va multiplicado por el alfa.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float radio;
} ubuf;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * ruido(p);
        p = p * 2.03 + vec2(1.7, 9.2);
        a *= 0.5;
    }
    return v;
}

void main() {
    vec2 uv = qt_TexCoord0 - vec2(0.5);
    float r = length(uv);
    float h = r - ubuf.radio;           // distancia hacia fuera desde el aro
    if (h < 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    // Coordenadas angulares sin costura: el círculo se recorre con cos/sin.
    vec2 dir = uv / max(r, 0.0001);
    vec2 ang = dir * 3.4;

    // Deformación de dominio: el movimiento sube y se retuerce.
    float t = ubuf.time;
    vec2 base = vec2(ang.x + ang.y * 0.4, h * 2.2 - t * 2.6);
    float deform = fbm(base * 1.1 + vec2(0.0, -t * 1.2));
    float llama = fbm(base + deform * 2.4);

    // Caída hacia fuera: la llama muere antes de llegar al borde del item.
    float caida = 1.0 - smoothstep(0.0, 0.20, h);
    float calor = llama * (0.6 + caida);
    float forma = smoothstep(0.42, 0.80, calor);
    float alfa = min(1.0, forma * caida * 1.25) * smoothstep(0.0, 0.04, h) * 0.96 * ubuf.qt_Opacity;

    // Paleta: carbón -> naranja -> amarillo en el núcleo.
    vec3 carbon = vec3(0.42, 0.06, 0.01);
    vec3 naranja = vec3(1.0, 0.45, 0.08);
    vec3 nucleo = vec3(1.0, 0.92, 0.55);
    // El color sale del calor SIN saturar: con "forma" (que se queda plana en 1) la
    // llama grande era una mancha amarilla lisa.
    vec3 color = mix(carbon, naranja, smoothstep(0.44, 0.72, calor));
    color = mix(color, vec3(1.0, 0.68, 0.18), smoothstep(0.70, 0.88, calor));
    color = mix(color, nucleo, smoothstep(0.86, 1.04, calor));

    fragColor = vec4(color * alfa, alfa);
}
