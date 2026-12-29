#version 440

// riel_relieve.frag — relieve para el riel de hielo y de metal: la normal se lee
// de un mapa de normales (ambientCG, CC0) y se ilumina con una luz fija desde
// arriba-izquierda. Además, un bisel de canto: el borde exterior cae a sombra y
// lleva un filo de luz, así el riel tiene volumen y no es una textura recortada.
//
// Uniforms (los declara ShaderEffect en BordeMesa.qml):
//   time   : segundos (el brillo del hielo o del metal se mueve muy despacio)
//   size   : tamaño del riel en px
//   grosor : ancho del riel en px
//   metal  : 0 = hielo (brillo suave y difuso), 1 = metal (brillo nítido)
//   radio  : radio de las esquinas (la mitad de la altura en el riel de píldora)
//   tinte  : color que se suma a los destellos especulares

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 size;
    float grosor;
    float metal;
    float radio;
    vec3 tinte;
} ubuf;
layout(binding = 1) uniform sampler2D albedo;
layout(binding = 2) uniform sampler2D normalMap;

void main() {
    vec2 uv = qt_TexCoord0;
    vec3 color = texture(albedo, uv).rgb;
    // El color se pone aquí: acero pavonado frío y hielo azul glaciar. Las texturas
    // de origen tiran a arena y a gris.
    float gris = dot(color, vec3(0.299, 0.587, 0.114));
    vec3 acero = mix(vec3(0.05, 0.055, 0.085), vec3(0.52, 0.57, 0.72), gris);
    vec3 glaciar = mix(vec3(0.03, 0.14, 0.27), vec3(0.80, 0.94, 1.0), smoothstep(0.12, 0.95, gris));
    color = mix(glaciar, acero, ubuf.metal);

    // Normal del mapa (convención GL: y hacia arriba) y normal del bisel.
    vec3 n = texture(normalMap, uv).rgb * 2.0 - 1.0;
    n.xy *= 0.9;
    n = normalize(n);

    // Forma real del riel: píldora (dos semicírculos unidos por rectas), igual que
    // la mesa de Tapete.qml. Distancia con signo al contorno y su gradiente.
    vec2 px = uv * ubuf.size;
    vec2 mitad = ubuf.size * 0.5;
    vec2 rel = px - mitad;
    vec2 q = abs(rel) - (mitad - vec2(ubuf.radio));
    vec2 qPos = max(q, vec2(0.0));
    float sdf = length(qPos) + min(max(q.x, q.y), 0.0) - ubuf.radio;
    float dBorde = -sdf;                                  // > 0 dentro del riel
    vec2 gradiente = normalize(qPos + vec2(1e-4)) * sign(rel);

    // Bisel: el borde exterior se inclina hacia fuera, siguiendo la curva de la
    // mesa, así que la luz cae en un lado y la sombra en el otro.
    float bisel = smoothstep(0.0, ubuf.grosor * 0.5, dBorde);
    vec3 normalBisel = normalize(vec3(-gradiente * (1.0 - bisel) * 0.9, 1.0));
    vec3 nf = normalize(n + normalBisel - vec3(0.0, 0.0, 1.0));

    vec3 L = normalize(vec3(-0.35, -0.55, 0.75));
    vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
    float difuso = max(dot(nf, L), 0.0);
    float brillo = pow(max(dot(nf, H), 0.0), mix(18.0, 60.0, ubuf.metal));
    float intensidadBrillo = mix(0.25, 0.9, ubuf.metal);
    float destello = brillo * intensidadBrillo * (0.85 + 0.15 * sin(ubuf.time * 0.8 + px.x * 0.05));

    vec3 sombra = color * 0.25;   // el canto cae a un tono del propio material, no a gris
    vec3 luz = color * (0.55 + 0.8 * difuso) + ubuf.tinte * destello;

    // Filo de luz en el canto superior y oscurecimiento en el exterior.
    float filo = 1.0 - smoothstep(0.0, 2.5, dBorde);
    float sombraExterior = smoothstep(0.0, 6.0, dBorde);
    vec3 final = mix(sombra, luz, sombraExterior);
    final += vec3(0.5, 0.6, 0.7) * filo * 0.35 * (0.5 + 0.5 * difuso);

    fragColor = vec4(final, 1.0) * ubuf.qt_Opacity;
}
