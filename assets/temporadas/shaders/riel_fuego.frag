#version 440

// riel_fuego.frag — madera del riel de la mesa en fuego: zonas carbonizadas
// irregulares (ruido de gran escala, no repetitivo) y grietas incandescentes
// (red de Voronoi) que laten despacio. Las grietas se concentran cerca del
// borde interior del riel, donde se ve el calor.
//
// Uniforms (los declara ShaderEffect en BordeMesa.qml):
//   time  : segundos
//   size  : tamaño del riel en px (ancho, alto)
//   grosor: ancho del riel en px (el borde interior cae en esa distancia)
//   src   : la madera base

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 size;
    float grosor;
} ubuf;
layout(binding = 1) uniform sampler2D src;

vec2 hash2(vec2 p) {
    p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
    return fract(sin(p) * 43758.5453);
}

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
    for (int i = 0; i < 4; i++) {
        v += a * ruido(p);
        p = p * 2.07 + vec2(3.1, 1.7);
        a *= 0.5;
    }
    return v;
}

// Distancia a la segunda arista más cercana (F2 - F1): cerca de 0 = una grieta.
float grieta(vec2 p, float t) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    float f1 = 8.0;
    float f2 = 8.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 vecino = vec2(float(x), float(y));
            vec2 punto = hash2(i + vecino);
            punto = 0.5 + 0.5 * sin(t * 0.3 + 6.2831 * punto);   // las células se mueven muy poco
            float d = length(vecino + punto - f);
            if (d < f1) { f2 = f1; f1 = d; }
            else if (d < f2) { f2 = d; }
        }
    }
    return f2 - f1;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec3 madera = texture(src, uv).rgb;

    // Carbonizado: zonas oscuras de forma irregular, sin patrón repetido.
    float carbon = smoothstep(0.34, 0.6, fbm(uv * vec2(3.0, 2.0) + vec2(0.0, 0.4)));
    vec3 negro = vec3(0.035, 0.02, 0.015);
    vec3 col = mix(madera, negro, carbon * 0.95);

    // Grietas incandescentes en una red de Voronoi, más intensas en las zonas
    // carbonizadas y hacia el borde interior.
    // Deformación de la red: las grietas serpentean en vez de formar una rejilla.
    vec2 deforma = vec2(fbm(uv * 6.0), fbm(uv * 6.0 + 7.3)) * 1.6;
    vec2 celda = (uv + (deforma - 0.8) * 0.06) * vec2(ubuf.size.x / 70.0, ubuf.size.y / 70.0);
    float g = grieta(celda, ubuf.time);
    // Anchura variable: algunas grietas finas, otras más marcadas.
    float ancho = 0.025 + 0.05 * fbm(uv * 9.0);
    float fisura = (1.0 - smoothstep(0.0, ancho, g)) * step(0.55, fbm(uv * 3.0 + 4.0) + 0.25);

    // Distancia al borde del riel, en px: el borde interior está en `grosor`.
    vec2 px = uv * ubuf.size;
    float dBorde = min(min(px.x, ubuf.size.x - px.x), min(px.y, ubuf.size.y - px.y));
    float cerca = exp(-pow((dBorde - ubuf.grosor) / 9.0, 2.0));

    float latido = 0.7 + 0.3 * sin(ubuf.time * 1.7 + fbm(uv * 4.0) * 6.0);
    float calor = smoothstep(0.3, 0.8, fbm(uv * 5.0 + vec2(0.0, ubuf.time * 0.12)));
    vec3 brasa = mix(vec3(0.85, 0.16, 0.02), vec3(1.0, 0.7, 0.25), calor);
    col += brasa * fisura * latido * (0.35 + 0.65 * carbon) * (0.4 + 0.6 * cerca);

    // Resplandor suave sobre el borde interior.
    col += vec3(0.6, 0.12, 0.02) * cerca * 0.25 * latido;

    fragColor = vec4(col, 1.0) * ubuf.qt_Opacity;
}
