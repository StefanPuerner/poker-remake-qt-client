#version 440

// mesa_tema.frag — el paño y el canto de temporada, encima de la mesa que pinta mesa.frag.
// Mismas dos formas que ella (píldora que llena el Item, o elipse mayor que la pantalla) y
// la misma cuenta de distancia al borde, así que casan al píxel. Lo que no lleva tema queda
// transparente: se puede tener el paño del Hielo con el canto de madera, o al revés.
//
//   paño  : fieltro (grano, pelo, luz de lámpara y sombra del canto) con el tema encima
//           fuego: brasas que laten bajo el paño · hielo: escarcha que entra desde el borde
//           rayo: nubes de tormenta y un relámpago lejano de vez en cuando
//   canto : fuego: madera carbonizada con grietas incandescentes · hielo: hielo con relieve y
//           costra de escarcha · rayo: chapa de acero con relieve
//
// El tiempo llega a saltos (TapeteTemporada.qml): entre salto y salto no se repinta.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u;             // px por unidad de diseño
    float elipse;        // 1 = elipse centro/radios; 0 = píldora
    float riel;          // ancho del canto en la píldora
    vec2 tam;
    vec2 centro;
    vec2 radios;
    float time;
    float pano;          // 0 nada, 1 fuego, 2 hielo, 3 rayo
    float canto;         // ídem
    float escalaTextura; // px que mide una tesela del material del canto
};
layout(binding = 1) uniform sampler2D albedo;
layout(binding = 2) uniform sampler2D normales;

float hash(vec2 p) {
    // Sin seno: con coordenadas de miles de px, en móvil el seno se queda sin precisión.
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
vec2 hash2(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}
float ruido(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 s = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), s.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), s.x), s.y);
}
float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++) { v += a * ruido(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
    return v;
}
// Distancia a la arista de Voronoi más cercana (F2 - F1). m: cuánto se mueven las celdas.
float arista(vec2 p, float m) {
    vec2 i = floor(p), f = fract(p);
    float f1 = 8.0, f2 = 8.0;
    for (int y = -1; y <= 1; y++)
        for (int x = -1; x <= 1; x++) {
            vec2 v = vec2(float(x), float(y));
            vec2 h = hash2(i + v);
            if (m > 0.0) h = 0.5 + 0.5 * sin(m + 6.2831 * h);
            float d = length(v + h - f);
            if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
        }
    return f2 - f1;
}

vec3 pintarPano(vec2 p, vec2 rel, vec2 semi, float dentro, float g) {
    float alto = elipse > 0.5 ? radios.y * 1.25 : tam.y;
    vec2 uv = p / alto;
    float lejos = length((rel / semi - vec2(0.0, elipse > 0.5 ? 0.30 : -0.12)) * vec2(0.92, 1.0));
    vec3 col;
    if (pano < 1.5) {
        col = mix(vec3(0.37, 0.065, 0.045), vec3(0.11, 0.022, 0.018), smoothstep(0.05, 1.15, lejos));
        float b = fbm(uv * 3.2 + vec2(time * 0.02, -time * 0.035));
        float pulso = 0.6 + 0.4 * sin(time * 0.7 + b * 7.0);
        col += vec3(1.0, 0.33, 0.07) * smoothstep(0.54, 0.80, b) * 0.13 * pulso;
        col += vec3(0.95, 0.28, 0.05) * exp(-dentro / (24.0 * g)) * (0.24 + 0.06 * sin(time * 2.0 + uv.x * 9.0));
    } else if (pano < 2.5) {
        col = mix(vec3(0.17, 0.43, 0.58), vec3(0.045, 0.14, 0.23), smoothstep(0.05, 1.15, lejos));
        float n = fbm(uv * 4.0 + 3.1);
        float alcance = (28.0 + 150.0 * n * n) * g;
        float frente = 1.0 - smoothstep(0.0, alcance, dentro);
        if (frente > 0.0) {
            float cristal = 1.0 - smoothstep(0.0, 0.06, arista(uv * 15.0, 0.0));
            float fino = 1.0 - smoothstep(0.0, 0.05, arista(uv * 38.0 + 5.0, 0.0));
            col = mix(col, vec3(0.86, 0.95, 1.0), frente * (0.42 + cristal * 0.35 + fino * 0.2));
        }
        // Algún destello que titila.
        vec2 celda = floor(p / (7.0 * u));
        float hs = hash(celda);
        if (hs > 0.991) {
            float r = 1.0 - smoothstep(0.0, 0.5, length(fract(p / (7.0 * u)) - 0.5));
            col += r * pow(max(0.0, sin(time * 1.3 + hs * 9000.0)), 12.0) * (0.45 + frente);
        }
    } else {
        col = mix(vec3(0.19, 0.145, 0.40), vec3(0.042, 0.033, 0.105), smoothstep(0.02, 1.10, lejos));
        float n = fbm(uv * 2.6 + vec2(time * 0.012, 0.0));
        float m = fbm(uv * 5.5 - vec2(time * 0.018, 3.0) + n);
        col += vec3(0.20, 0.20, 0.46) * smoothstep(0.38, 0.76, n * 0.6 + m * 0.5) * 0.45;
        float ciclo = time / 6.5;
        float fase = fract(ciclo) * 6.5;
        vec2 foco = p / tam - (vec2(0.1) + 0.8 * hash2(vec2(floor(ciclo), 4.0)));
        float golpe = exp(-fase * 4.0) + 0.6 * exp(-abs(fase - 0.4) * 9.0);
        col += vec3(0.38, 0.45, 0.95) * golpe * exp(-length(foco * vec2(tam.x / tam.y, 1.0)) * 3.0) * (0.25 + m) * 0.5;
        col += vec3(0.25, 0.32, 0.95) * exp(-dentro / (17.0 * g)) * 0.18;
    }
    float grano = (hash(floor(p)) - 0.5) * 0.07 + (ruido(p * 0.45) - 0.5) * 0.05;
    col *= 1.0 + grano + (fbm(uv * 7.0) - 0.5) * 0.12;
    return col * (1.0 - 0.50 * exp(-dentro / (15.0 * g)));
}

vec3 pintarCanto(vec2 p, float d, vec2 n, float g) {
    // Mismo volumen que el canto acolchado de mesa.frag: sube, corona y cae.
    float ancho = elipse > 0.5 ? 46.0 * g : max(riel, 1.0);
    float s = clamp(d / ancho, 0.0, 1.0);
    float corona = sin(3.14159 * pow(s, 0.72));
    float volumen = 0.62 + 0.46 * corona - 0.10 * n.y * (1.0 - s);
    if (elipse > 0.5) volumen = mix(volumen, 0.74, smoothstep(0.45, 1.0, s));

    vec2 uv = p / escalaTextura;
    vec3 base = texture(albedo, uv).rgb;
    float gris = dot(base, vec3(0.299, 0.587, 0.114));

    if (canto < 1.5) {
        vec2 q = p / (70.0 * u);
        float carbon = smoothstep(0.30, 0.58, fbm(q * 0.7 + 4.0));
        vec3 col = mix(vec3(0.17, 0.085, 0.045) * (0.45 + gris), vec3(0.04, 0.022, 0.016) * (0.7 + 0.6 * gris), carbon) * volumen * 1.25;
        vec2 deforma = vec2(fbm(q * 1.3), fbm(q * 1.3 + 7.3)) - 0.5;
        float a = arista(q * 1.25 + deforma * 1.3, 0.3 * time + 0.001);
        float fisura = (1.0 - smoothstep(0.0, 0.03 + 0.05 * fbm(q * 2.0), a)) * smoothstep(0.36, 0.52, fbm(q * 0.6 + 11.0));
        float latido = 0.7 + 0.3 * sin(time * 1.7 + 6.0 * fbm(q));
        float cerca = exp(-pow(d / (16.0 * g), 2.0));
        vec3 brasa = mix(vec3(0.85, 0.16, 0.02), vec3(1.0, 0.7, 0.25), smoothstep(0.35, 0.7, fbm(q * 1.4 + vec2(0.0, time * 0.12))));
        col += brasa * fisura * latido * (0.45 + 0.55 * cerca);
        return col + vec3(0.60, 0.12, 0.02) * cerca * 0.30 * latido;
    }

    float metal = canto > 2.5 ? 1.0 : 0.0;
    vec3 col = metal > 0.5 ? mix(vec3(0.05, 0.055, 0.085), vec3(0.50, 0.55, 0.70), gris)
                           : mix(vec3(0.03, 0.14, 0.27), vec3(0.80, 0.94, 1.0), smoothstep(0.12, 0.95, gris));
    vec3 nm = texture(normales, uv).rgb * 2.0 - 1.0;
    // La curva del canto inclina la normal: hacia dentro cerca del paño, hacia fuera pasada la corona.
    float cuesta = (elipse > 0.5 ? (1.0 - smoothstep(0.0, 0.7, s)) : 1.0 - 2.0 * s) * 0.7;
    vec3 nf = normalize(vec3(nm.xy * 0.9 - n * cuesta, 1.0));
    vec3 L = normalize(vec3(-0.35, -0.55, 0.75));
    vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
    float difuso = max(dot(nf, L), 0.0);
    float brillo = pow(max(dot(nf, H), 0.0), mix(18.0, 60.0, metal)) * mix(0.25, 0.9, metal);
    brillo *= 0.88 + 0.12 * sin(time * 0.8 + p.x * 0.05 / u);
    col = (col * (0.55 + 0.8 * difuso) + mix(vec3(0.87, 0.96, 1.0), vec3(0.85, 0.88, 0.95), metal) * brillo) * volumen;
    if (metal < 0.5) {
        // Costra de escarcha pegada al paño, de ancho irregular.
        float costra = (3.0 + 13.0 * fbm(p / (26.0 * u))) * g;
        float k = 1.0 - smoothstep(costra * 0.55, costra, d);
        col = mix(col, vec3(0.90, 0.965, 1.0) * (0.80 + 0.35 * ruido(p / (1.6 * u))), k * 0.72);
    } else {
        // Filo eléctrico donde la chapa toca el paño.
        col += vec3(0.20, 0.30, 0.95) * exp(-d / (6.0 * g)) * 0.35;
    }
    return col;
}

void main() {
    vec2 p = qt_TexCoord0 * tam;
    vec2 c = mix(tam * 0.5, centro, elipse);
    vec2 semi = mix(tam * 0.5 - vec2(riel), radios, elipse);
    vec2 rel = p - c;
    float d;
    vec2 n;
    if (elipse > 0.5) {
        vec2 q = rel / semi;
        float k0 = length(q);
        vec2 gr = rel / (semi * semi);
        float k1 = max(length(gr), 1e-6);
        d = k0 * (k0 - 1.0) / k1;
        n = gr / k1;
    } else {
        float r = min(semi.x, semi.y);
        vec2 q = abs(rel) - (semi - vec2(r));
        vec2 qp = max(q, vec2(0.0));
        d = length(qp) + min(max(q.x, q.y), 0.0) - r;
        n = normalize(qp + vec2(0.0, 1e-4)) * vec2(rel.x < 0.0 ? -1.0 : 1.0, rel.y < 0.0 ? -1.0 : 1.0);
    }
    float g = u * clamp(min(semi.x, semi.y) / (90.0 * u), 0.22, 1.0);
    float bisel = max(1.0, 5.0 * g);   // el junquillo dorado de mesa.frag queda a la vista

    vec3 col = vec3(0.0);
    float alfa = 0.0;
    if (d < 0.0) {
        if (pano > 0.5) { col = pintarPano(p, rel, semi, -d, g); alfa = 1.0 - smoothstep(-0.8, 0.0, d); }
    } else if (canto > 0.5 && d > bisel - 0.8) {
        col = pintarCanto(p, d - bisel, n, g);
        alfa = smoothstep(bisel - 0.8, bisel, d);
        if (elipse < 0.5) {
            float fuera = d - riel;
            col *= mix(1.0, 0.35, smoothstep(-4.2 * g, -1.0 * g, fuera));
            alfa *= 1.0 - smoothstep(-2.4 * g, -1.8 * g, fuera);   // el filo de fuera, el de mesa.frag
        }
    }
    fragColor = vec4(clamp(col, 0.0, 1.0) * alfa, alfa) * qt_Opacity;
}
