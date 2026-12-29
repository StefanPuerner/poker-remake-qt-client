#version 440

// aro_metal.frag — marco de avatar de metal torneado. Un degradado vertical (lo
// que había) parece plástico: en un aro de metal la luz se refleja en abanico y
// cada tramo brilla distinto según hacia dónde mira. Aquí son dos reflejos
// opuestos más un bisel (canto exterior, corona y canto interior).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float lado;          // px del Item (cuadrado)
    float interior;      // radio interior / radio exterior
    float giro;          // radianes: mueve los reflejos (platino, campeón)
    vec4 claro;
    vec4 medio;
    vec4 oscuro;
};

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * lado;
    float R = lado * 0.5;
    float r = length(p);
    float ang = atan(p.y, p.x) + giro;

    // Dos destellos anchos (arriba-izquierda y su opuesto) y dos finos.
    float ancho = pow(0.5 + 0.5 * cos(2.0 * (ang + 2.25)), 2.2);
    float fino = pow(0.5 + 0.5 * cos(ang + 2.0), 26.0) + 0.55 * pow(0.5 + 0.5 * cos(ang - 0.75), 34.0);
    vec3 c = mix(oscuro.rgb, medio.rgb, 0.25 + 0.75 * ancho);
    c = mix(c, claro.rgb, clamp(ancho * ancho * 0.75, 0.0, 1.0));
    c += fino * 0.42 * claro.rgb;

    // Bisel: t = 0 en el canto interior, 1 en el exterior.
    float ri = R * interior;
    float t = clamp((r - ri) / max(R - ri, 0.001), 0.0, 1.0);
    float luzArriba = -p.y / max(r, 0.001);
    c *= 1.0 + 0.30 * luzArriba * (t - 0.35);
    c *= mix(0.55, 1.0, smoothstep(0.0, 0.22, t)) * mix(1.0, 0.62, smoothstep(0.82, 1.0, t));

    float a = 1.0 - smoothstep(R - 1.0, R, r);
    fragColor = vec4(clamp(c, 0.0, 1.0) * a, a) * qt_Opacity;
}
