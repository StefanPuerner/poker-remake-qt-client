#version 440

// arco.frag — el tiempo de tu turno: el junquillo de la mesa encendido. La misma
// elipse que mesa.frag; se apaga de derecha a izquierda según "fraccion".

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u;
    float fraccion;
    vec2 tam;
    vec2 centro;
    vec2 radios;
    vec4 color;
};

void main() {
    vec2 p = qt_TexCoord0 * tam;
    vec2 rel = p - centro;
    vec2 q = rel / radios;
    float k0 = length(q);
    float k1 = max(length(rel / (radios * radios)), 1e-6);
    float d = k0 * (k0 - 1.0) / k1 - 2.5 * u;

    float x = p.x / tam.x;
    float encendido = 1.0 - smoothstep(fraccion - 0.004, fraccion + 0.004, x);
    float nucleo = 1.0 - smoothstep(1.7 * u, 1.7 * u + 0.8, abs(d));
    float halo = exp(-abs(d) / (7.0 * u));
    // Punta viva donde se está consumiendo.
    float punta = exp(-abs(p.x - fraccion * tam.x) / (16.0 * u)) * step(0.001, fraccion);

    vec3 c = mix(color.rgb, vec3(1.0, 0.96, 0.84), nucleo * 0.55 + punta * 0.4 * nucleo);
    float a = encendido * clamp(nucleo + halo * (0.42 + 0.5 * punta), 0.0, 1.0);
    fragColor = vec4(c * a, a) * qt_Opacity;
}
