#version 440

// mesa.frag — la mesa entera en un solo efecto: paño (color, dibujo, foto o
// madera), pespunte, junquillo dorado y canto (cuero a juego o madera).
//
// Por qué un shader y no Rectangles + MultiEffect como hasta la 0.15:
//   - la mesa del móvil es una ELIPSE mayor que la pantalla, y un Rectangle solo
//     sabe hacer píldoras;
//   - cada capa con máscara era una textura del tamaño de la mesa (hasta seis);
//     aquí es una sola pasada y Tapete.qml la deja además cacheada;
//   - la luz, la sombra del canto y los filos salen de la misma distancia al
//     borde, así que siguen la curva exacta en vez de aproximarla.
//
// Unidades: px lógicos del Item. "u" escala los grosores (Tema.escala).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u;             // px por unidad de diseño
    float elipse;        // 1 = elipse centro/radios; 0 = píldora que llena el Item
    float riel;          // ancho del canto; en la elipse, "sin fin" (llena el resto)
    vec2 tam;            // tamaño del Item
    vec2 centro;         // centro del paño (elipse)
    vec2 radios;         // radios del paño (elipse)
    vec4 claro;          // paño bajo la lámpara
    vec4 oscuro;         // paño lejos de ella
    vec4 pespunte;       // rgb + opacidad
    vec4 oro;            // junquillo
    vec4 tintaDibujo;    // color del dibujo (rgb) + opacidad
    vec4 cuero;          // canto básico
    vec4 ajustePano;     // madera del paño: brillo, saturación, fuerza del tinte, -
    vec4 tintePano;
    vec4 ajusteRiel;     // madera del canto: ídem
    vec4 tinteRiel;
    vec2 repeticion;     // teselas por ancho y alto del Item
    vec2 escalaMadera;   // fracción de la imagen de madera que ocupa el Item
    vec2 escalaFoto;     // recorte tipo "cover"
    float conMadera;     // paño de madera
    float conFoto;
    float rielMadera;    // canto de madera en vez de cuero
    float detalle;       // 0 = miniatura: sin dibujo, pespunte ni grano
};

layout(binding = 1) uniform sampler2D madera;
layout(binding = 2) uniform sampler2D tesela;
layout(binding = 3) uniform sampler2D foto;

#ifndef TAMANO_GRANO
#define TAMANO_GRANO 1.0
#endif

float ruido(vec2 c) {
    return fract(52.9829189 * fract(dot(c, vec2(0.06711056, 0.00583715))));
}

vec3 vetear(vec2 uv, vec4 ajuste, vec3 tinte) {
    vec3 c = texture(madera, clamp(uv, 0.002, 0.998)).rgb;
    float g = dot(c, vec3(0.299, 0.587, 0.114));
    c = mix(vec3(g), c, 1.0 + ajuste.y);
    // Oscurecer multiplicando conserva la veta; restar brillo la empastaba.
    c *= 1.0 + ajuste.x;
    return mix(c, tinte * (g * 1.5), ajuste.z);
}

void main() {
    vec2 p = qt_TexCoord0 * tam;

    // Distancia con signo al borde del paño (<0 dentro) y normal hacia fuera.
    vec2 c = mix(tam * 0.5, centro, elipse);
    vec2 semi = mix(tam * 0.5 - vec2(riel), radios, elipse);
    vec2 rel = p - c;
    float d;
    vec2 n;
    if (elipse > 0.5) {
        vec2 q = rel / semi;
        float k0 = length(q);
        vec2 g = rel / (semi * semi);
        float k1 = max(length(g), 1e-6);
        d = k0 * (k0 - 1.0) / k1;
        n = g / k1;
    } else {
        float r = min(semi.x, semi.y);
        vec2 q = abs(rel) - (semi - vec2(r));
        vec2 qp = max(q, vec2(0.0));
        d = length(qp) + min(max(q.x, q.y), 0.0) - r;
        n = normalize(qp + vec2(0.0, 1e-4)) * vec2(rel.x < 0.0 ? -1.0 : 1.0, rel.y < 0.0 ? -1.0 : 1.0);
    }

    // Grosores: en una mesa pequeña (miniatura, sala) no pueden comérsela.
    float g = u * clamp(min(semi.x, semi.y) / (90.0 * u), 0.22, 1.0);
    float aa = 0.7;

    // ── Paño ────────────────────────────────────────────────────────────
    // La lámpara cuelga sobre la mesa: centro claro, orillas en penumbra.
    vec2 foco = rel / semi - vec2(0.0, elipse > 0.5 ? 0.30 : -0.12);
    float lejos = clamp(length(foco * vec2(0.92, 1.0)), 0.0, 1.35);
    float luz = 1.0 - smoothstep(0.0, 1.25, lejos);
    vec3 pano = mix(oscuro.rgb * 0.80, claro.rgb * 1.10, luz);

    if (conMadera > 0.5) {
        pano = vetear((p - tam * 0.5) / tam * escalaMadera + 0.5, ajustePano, tintePano.rgb);
        pano *= mix(0.62, 1.12, luz);
    }
    if (conFoto > 0.5) {
        vec2 uv = clamp(rel / (semi * 2.0) * escalaFoto + 0.5, 0.0, 1.0);
        // Atenuada: la foto no puede competir con las cartas.
        pano = texture(foto, uv).rgb * mix(0.42, 0.74, luz);
    }
    if (detalle > 0.5 && tintaDibujo.a > 0.0) {
        float dib = texture(tesela, qt_TexCoord0 * repeticion).a * tintaDibujo.a;
        // El dibujo recibe la misma luz que el paño: fuera del foco se apaga.
        pano = mix(pano, tintaDibujo.rgb * mix(0.75, 1.0, luz), dib);
    }
    // Sombra que el canto proyecta sobre el paño.
    pano *= 1.0 - 0.50 * exp(d / (15.0 * g)) * step(d, 0.0);

    if (detalle > 0.5) {
        float hilo = 1.0 - smoothstep(0.55 * u, 0.55 * u + aa, abs(d + 13.0 * g));
        float surco = 1.0 - smoothstep(0.9 * u, 0.9 * u + 2.0 * aa, abs(d + 13.0 * g - 1.2 * u));
        pano = mix(pano, pano * 0.72, surco * 0.55 * step(0.01, pespunte.a));
        pano = mix(pano, pespunte.rgb, hilo * pespunte.a);
    }

    // ── Canto ───────────────────────────────────────────────────────────
    // Volumen de un canto acolchado: sube desde el junquillo, corona y cae.
    float ancho = elipse > 0.5 ? 46.0 * g : max(riel, 1.0);
    float s = clamp(d / ancho, 0.0, 1.0);
    float corona = sin(3.14159 * pow(s, 0.72));
    float haciaLuz = -n.y;            // la luz viene de arriba
    vec3 canto = cuero.rgb;
    if (rielMadera > 0.5)
        canto = vetear((p - tam * 0.5) / tam * escalaMadera + 0.5, ajusteRiel, tinteRiel.rgb);
    float volumen = 0.62 + 0.46 * corona + 0.10 * haciaLuz * (1.0 - s);
    if (elipse > 0.5) {
        // Sin final a la vista: tras la corona se aplana en vez de caer a negro.
        volumen = mix(volumen, 0.74, smoothstep(0.45, 1.0, s));
    }
    canto *= volumen;
    canto += (rielMadera > 0.5 ? vec3(1.0, 0.82, 0.60) : cuero.rgb * 2.6 + 0.05)
             * 0.11 * pow(corona, 6.0);

    // Junquillo dorado entre el paño y el canto: metal, así que el brillo cambia
    // según hacia dónde mira cada tramo.
    float ang = atan(n.y, n.x);
    float brillo = pow(0.5 + 0.5 * cos(2.0 * ang + 1.15), 3.0) * 0.75
                 + pow(0.5 + 0.5 * cos(ang + 2.0), 14.0) * 0.6;
    vec3 metal = mix(oro.rgb * 0.62, min(oro.rgb * 1.55 + 0.08, vec3(1.0)), clamp(brillo, 0.0, 1.0));

    float bisel = max(1.0, 5.0 * g);  // surco + junquillo + surco
    vec3 color = mix(pano, canto, smoothstep(-aa * 0.5, aa * 0.5, d - bisel * 0.5));
    float surcos = 1.0 - smoothstep(bisel * 0.5 - aa * 0.5, bisel * 0.5 + aa * 0.5, abs(d - bisel * 0.5));
    color = mix(color, vec3(0.05, 0.028, 0.012), surcos * 0.88);
    float medioOro = max(0.42, 0.85 * g);
    float lineaOro = 1.0 - smoothstep(medioOro, medioOro + aa, abs(d - bisel * 0.5));
    color = mix(color, metal, lineaOro);

    // Grano de fieltro: solo en paño y cuero, la madera ya tiene su veta.
    if (detalle > 0.5) {
        float textil = d < 0.0 ? (1.0 - max(conMadera, conFoto)) : (1.0 - rielMadera) * 0.55;
        float r = ruido(floor(gl_FragCoord.xy / TAMANO_GRANO)) - 0.5;
        color += r * mix(2.0, 26.0, textil) / 255.0;
    }

    float alfa = 1.0;
    if (elipse < 0.5) {
        // Borde exterior: canto oscuro y filo de luz dorada, ya con antialias.
        float fuera = d - riel;
        float filo = 1.0 - smoothstep(0.0, aa, abs(fuera + 2.6 * g) - 0.45 * g);
        color = mix(color, color * 0.35, smoothstep(-4.2 * g, -1.0 * g, fuera));
        color = mix(color, metal, filo * 0.55);
        alfa = 1.0 - smoothstep(-aa, 0.0, fuera);
    }
    fragColor = vec4(clamp(color, 0.0, 1.0) * alfa, alfa) * qt_Opacity;
}
