// DecoracionPoker.qml (móvil) — propuestas de decoración de temporada que SON objetos de
// póker (fichas, cartas, manos) con el tratamiento animado de cada tema. Todo se
// dibuja en un Canvas con semillas fijas: sin texturas externas, nítido a
// cualquier tamaño. Cada variante es un caso de pintar(); se eligen en el banco.
//
// Fuego : ficha_brasa, as_llamas, rey_brasas, trio_ases_fuego, pila_fundida, picas_lava
// Hielo : ficha_congelada, reina_escarcha, escalera_hielo, diamante_hielo,
//         carta_bloque_hielo, ficha_carambanos
// Rayo  : ficha_electrica, as_cargado, trio_sietes_arco, trebol_tormenta,
//         pila_chispa, poker_reyes
import QtQuick

Item {
    id: deco
    property string variante: "ficha_brasa"
    /// false: quieto, para listas y miniaturas (cada dibujo animado repinta su lienzo).
    property bool animado: true
    width: 150
    height: 150

    readonly property string tema: {
        var fuego = ["ficha_brasa", "as_llamas", "rey_brasas", "trio_ases_fuego", "pila_fundida", "picas_lava"];
        var hielo = ["ficha_congelada", "reina_escarcha", "escalera_hielo", "diamante_hielo", "carta_bloque_hielo", "ficha_carambanos"];
        if (fuego.indexOf(variante) >= 0) return "fuego";
        if (hielo.indexOf(variante) >= 0) return "hielo";
        return "rayo";
    }

    onVarianteChanged: lienzo.requestPaint()   // quieta, nadie más la repinta

    property real t: 0
    property real ultimo: Date.now()
    property var parts: []

    Timer {
        interval: 33
        repeat: true
        running: deco.visible && deco.animado
        onTriggered: {
            var ahora = Date.now();
            var dt = Math.min((ahora - deco.ultimo) / 1000, 0.05);
            deco.ultimo = ahora;
            deco.t += dt;
            deco.avanzar(dt);
            lienzo.requestPaint();
        }
    }

    // Fuego de verdad por detrás de las cartas (llama_carta.frag): dibujado con curvas
    // se veía anguloso y con el resplandor recortado.
    ShaderEffect {
        anchors.fill: parent
        visible: deco.variante === "as_llamas" || deco.variante === "trio_ases_fuego"
        readonly property bool trio: deco.variante === "trio_ases_fuego"
        property real time: deco.t
        property real base: trio ? 0.16 : 0.12
        property real ancho: trio ? 0.44 : 0.31
        property real alto: trio ? 0.78 : 0.86
        fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/shaders/llama_carta.frag.qsb"
    }

    // ── Partículas: brasas que suben (fuego) y destellos que caen (hielo) ─────
    function avanzar(dt) {
        var w = width, h = height;
        if (tema === "fuego" && Math.random() < 22 * dt)
            parts.push({ x: w * (0.3 + 0.4 * Math.random()), y: h * (0.55 + 0.2 * Math.random()),
                         vx: (Math.random() - 0.5) * 20, vy: -25 - Math.random() * 35,
                         vida: 0.8 + Math.random() * 0.7, edad: 0, tam: 0.8 + Math.random() * 1.4 });
        if (tema === "hielo" && Math.random() < 6 * dt)
            parts.push({ x: w * Math.random(), y: -4, vx: 0, vy: 10 + Math.random() * 10,
                         vida: 6, edad: 0, tam: 0.8 + Math.random() * 1.2, fase: Math.random() * 6.28 });
        var vivas = [];
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i];
            p.edad += dt;
            if (p.edad >= p.vida || p.y > h + 4) continue;
            if (tema === "fuego") p.vx += (Math.random() - 0.5) * 120 * dt;
            if (tema === "hielo") p.x += Math.sin(t * 1.5 + p.fase) * 8 * dt;
            p.x += p.vx * dt;
            p.y += p.vy * dt;
            vivas.push(p);
        }
        parts = vivas;
    }

    // ── Utilidades ───────────────────────────────────────────────────────────
    function h1(n) { var x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); }

    function rr(ctx, x, y, w, h, r) {
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.lineTo(x + w - r, y);
        ctx.arcTo(x + w, y, x + w, y + r, r);
        ctx.lineTo(x + w, y + h - r);
        ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
        ctx.lineTo(x + r, y + h);
        ctx.arcTo(x, y + h, x, y + h - r, r);
        ctx.lineTo(x, y + r);
        ctx.arcTo(x, y, x + r, y, r);
        ctx.closePath();
    }

    readonly property var estilos: ({
        "fuego": { f1: "#3a1408", f2: "#110503", borde: "#ff7a1a", tinta: "#ffcf7a", palo: "#ff5a1f", halo: "rgba(255,110,30," },
        "hielo": { f1: "#f2fbff", f2: "#9ccbe8", borde: "#ffffff", tinta: "#1d3e6f", palo: "#2a6fc4", halo: "rgba(160,220,255," },
        "rayo":  { f1: "#252b3d", f2: "#0b0e16", borde: "#9fb2ff", tinta: "#eef2ff", palo: "#cfdcff", halo: "rgba(70,140,255," }
    })

    // Carta: centro (cx, cy), giro en radianes, rango y palo como texto.
    function carta(ctx, cx, cy, w, h, giro, rango, palo, est, colorPalo) {
        ctx.save();
        ctx.translate(cx, cy);
        ctx.rotate(giro);
        // Halo del tema alrededor de la carta.
        rr(ctx, -w / 2 - 3, -h / 2 - 3, w + 6, h + 6, 8);
        ctx.fillStyle = est.halo + (0.22 + 0.08 * Math.sin(t * 3)) + ")";
        ctx.fill();
        rr(ctx, -w / 2, -h / 2, w, h, 6);
        var g = ctx.createLinearGradient(0, -h / 2, 0, h / 2);
        g.addColorStop(0, est.f1);
        g.addColorStop(1, est.f2);
        ctx.fillStyle = g;
        ctx.fill();
        ctx.lineWidth = 1.4;
        ctx.strokeStyle = est.borde;
        ctx.stroke();
        ctx.fillStyle = est.tinta;
        ctx.font = "bold " + Math.round(h * 0.2) + "px '" + Tema.fuenteElegante + "'";
        ctx.textAlign = "left";
        ctx.textBaseline = "top";
        ctx.fillText(rango, -w / 2 + 4, -h / 2 + 3);
        ctx.fillStyle = colorPalo || est.palo;
        Temporadas.trazarPalo(ctx, palo, 0, h * 0.07, h * 0.36); ctx.fill();
        ctx.restore();
    }

    // Ficha vista de frente: aro de color con muescas, centro y palo.
    function ficha(ctx, cx, cy, r, base, muesca, centro, palo, colorPalo) {
        ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2);
        ctx.fillStyle = base; ctx.fill();
        for (var i = 0; i < 8; i++) {
            var a = i / 8 * Math.PI * 2;
            ctx.save();
            ctx.translate(cx, cy); ctx.rotate(a);
            ctx.fillStyle = muesca;
            ctx.fillRect(r * 0.72, -r * 0.13, r * 0.28, r * 0.26);
            ctx.restore();
        }
        ctx.beginPath(); ctx.arc(cx, cy, r * 0.62, 0, Math.PI * 2);
        ctx.fillStyle = centro; ctx.fill();
        ctx.setLineDash ? ctx.setLineDash([3, 3]) : null;
        ctx.beginPath(); ctx.arc(cx, cy, r * 0.54, 0, Math.PI * 2);
        ctx.strokeStyle = muesca; ctx.lineWidth = 1; ctx.stroke();
        ctx.setLineDash ? ctx.setLineDash([]) : null;
        ctx.fillStyle = colorPalo;
        Temporadas.trazarPalo(ctx, palo, cx, cy, r * 0.62); ctx.fill();
    }

    // Pila de fichas vista en perspectiva: cada ficha es un cilindro (cara de arriba
    // elíptica y canto curvo), con las muescas repartidas alrededor y escorzadas en
    // el canto, sombreado de luz lateral y un leve descuadre entre fichas.
    // Devuelve el centro de la cara de arriba de cada ficha (de abajo a arriba).
    function pila(ctx, cx, yBase, r, n, base, muesca, centro, palo, colorPalo) {
        var k = 0.36, grosor = r * 0.24, tops = [];
        // Sombra de contacto bajo la pila.
        var gs = ctx.createRadialGradient(cx, yBase + grosor, 0, cx, yBase + grosor, r * 1.3);
        gs.addColorStop(0, "rgba(0,0,0,0.55)");
        gs.addColorStop(1, "rgba(0,0,0,0)");
        ctx.save(); ctx.translate(0, yBase + grosor); ctx.scale(1, 0.3);
        ctx.fillStyle = gs; ctx.fillRect(cx - r * 1.4, -r * 1.4, r * 2.8, r * 2.8);
        ctx.restore();
        for (var i = 0; i < n; i++) {
            var x = cx + (h1(i * 4.7) - 0.5) * r * 0.12;
            var y = yBase - i * grosor;
            var giro = h1(i * 9.1) * 6.28;
            cilindro(ctx, x, y, r, grosor, k, base, muesca, giro);
            tops.push({ x: x, y: y });
        }
        // Cara de arriba de la última ficha, con su centro y su palo.
        var tx = tops[n - 1].x, ty = tops[n - 1].y;
        caraFicha(ctx, tx, ty, r, k, base, muesca, centro, palo, colorPalo, h1((n - 1) * 9.1) * 6.28);
        return tops;
    }

    function puntoElipse(cx, cy, r, k, a) { return { x: cx + Math.cos(a) * r, y: cy + Math.sin(a) * r * k }; }

    // Canto de una ficha: banda entre la elipse de arriba (cy) y la de abajo (cy + grosor).
    function cilindro(ctx, cx, cy, r, grosor, k, base, muesca, giro) {
        ctx.beginPath();
        for (var s = 0; s <= 24; s++) {
            var a = Math.PI - s / 24 * Math.PI;           // mitad de delante, de izquierda a derecha
            var p = puntoElipse(cx, cy + grosor, r, k, a);
            if (s === 0) ctx.moveTo(cx - r, cy); 
            ctx.lineTo(p.x, p.y);
        }
        for (var s2 = 0; s2 <= 24; s2++) {
            var a2 = s2 / 24 * Math.PI;
            var p2 = puntoElipse(cx, cy, r, k, a2);
            ctx.lineTo(p2.x, p2.y);
        }
        ctx.closePath();
        var g = ctx.createLinearGradient(cx - r, 0, cx + r, 0);
        g.addColorStop(0, Qt.darker(base, 2.2));
        g.addColorStop(0.32, Qt.lighter(base, 1.25));
        g.addColorStop(0.6, base);
        g.addColorStop(1, Qt.darker(base, 2.6));
        ctx.fillStyle = g;
        ctx.fill();
        // Muescas del canto: solo las de delante, más estrechas cuanto más de lado.
        for (var m = 0; m < 8; m++) {
            var c = giro + m / 8 * Math.PI * 2, d = 0.17;
            var sc = Math.sin(c);
            if (Math.sin(c - d) <= 0 && Math.sin(c + d) <= 0) continue;
            var a0 = Math.max(0.0001, Math.min(Math.PI - 0.0001, ((c - d) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI)));
            var a1 = Math.max(0.0001, Math.min(Math.PI - 0.0001, ((c + d) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI)));
            if (a1 <= a0) continue;
            var q0 = puntoElipse(cx, cy, r, k, a0), q1 = puntoElipse(cx, cy, r, k, a1);
            ctx.beginPath();
            ctx.moveTo(q0.x, q0.y); ctx.lineTo(q1.x, q1.y);
            ctx.lineTo(q1.x, q1.y + grosor); ctx.lineTo(q0.x, q0.y + grosor);
            ctx.closePath();
            var luz = 0.55 + 0.45 * Math.max(0, Math.sin((a0 + a1) / 2)) * (1 - Math.abs(Math.cos((a0 + a1) / 2 + 0.5)) * 0.5);
            ctx.globalAlpha = luz;
            ctx.fillStyle = muesca;
            ctx.fill();
            ctx.globalAlpha = 1;
        }
        // Filo: línea clara en el borde de arriba y oscura en el de abajo.
        ctx.beginPath();
        for (var e = 0; e <= 24; e++) { var pe = puntoElipse(cx, cy, r, k, e / 24 * Math.PI); if (e === 0) ctx.moveTo(pe.x, pe.y); else ctx.lineTo(pe.x, pe.y); }
        ctx.strokeStyle = "rgba(255,255,255,0.25)"; ctx.lineWidth = 0.8; ctx.stroke();
        ctx.beginPath();
        for (var e2 = 0; e2 <= 24; e2++) { var pf = puntoElipse(cx, cy + grosor, r, k, e2 / 24 * Math.PI); if (e2 === 0) ctx.moveTo(pf.x, pf.y); else ctx.lineTo(pf.x, pf.y); }
        ctx.strokeStyle = "rgba(0,0,0,0.5)"; ctx.lineWidth = 0.8; ctx.stroke();
    }

    // Cara de arriba de una ficha en perspectiva (elipse con muescas, centro y palo).
    function caraFicha(ctx, cx, cy, r, k, base, muesca, centro, palo, colorPalo, giro) {
        ctx.save();
        ctx.translate(cx, cy);
        ctx.scale(1, k);
        ctx.beginPath(); ctx.arc(0, 0, r, 0, Math.PI * 2);
        ctx.fillStyle = base; ctx.fill();
        for (var i = 0; i < 8; i++) {
            ctx.save(); ctx.rotate(giro + i / 8 * Math.PI * 2);
            ctx.fillStyle = muesca; ctx.fillRect(r * 0.72, -r * 0.13, r * 0.28, r * 0.26);
            ctx.restore();
        }
        ctx.beginPath(); ctx.arc(0, 0, r * 0.62, 0, Math.PI * 2);
        ctx.fillStyle = centro; ctx.fill();
        ctx.beginPath(); ctx.arc(0, 0, r * 0.54, 0, Math.PI * 2);
        ctx.strokeStyle = muesca; ctx.lineWidth = 1.2; ctx.stroke();
        ctx.fillStyle = colorPalo;
        Temporadas.trazarPalo(ctx, palo, 0, 0, r * 0.66); ctx.fill();
        // Brillo de la luz sobre la cara.
        var gb = ctx.createLinearGradient(-r, -r, r, r);
        gb.addColorStop(0, "rgba(255,255,255,0.22)"); gb.addColorStop(0.5, "rgba(255,255,255,0)");
        ctx.beginPath(); ctx.arc(0, 0, r, 0, Math.PI * 2); ctx.fillStyle = gb; ctx.fill();
        ctx.restore();
    }

    // Rayo entre a y b: zigzag por desplazamiento en punto medio, con semilla que
    // cambia cada 70 ms; halo azul, núcleo blanco y punto en cada extremo.
    function rayo(ctx, a, b, amp, semilla, alfa) {
        var pts = [a, b];
        var s = semilla;
        for (var nivel = 0; nivel < 4; nivel++) {
            var nuevo = [];
            for (var i = 0; i < pts.length - 1; i++) {
                var p = pts[i], q = pts[i + 1];
                var dx = q.x - p.x, dy = q.y - p.y, l = Math.sqrt(dx * dx + dy * dy) || 1;
                var off = (h1(s++) - 0.5) * 2 * amp / (nivel + 1);
                nuevo.push(p);
                nuevo.push({ x: (p.x + q.x) / 2 - dy / l * off, y: (p.y + q.y) / 2 + dx / l * off });
            }
            nuevo.push(pts[pts.length - 1]);
            pts = nuevo;
        }
        ctx.lineJoin = "round";
        ctx.beginPath(); ctx.moveTo(pts[0].x, pts[0].y);
        for (var k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y);
        ctx.globalAlpha = 0.45 * alfa; ctx.strokeStyle = "rgb(50,130,255)"; ctx.lineWidth = 5; ctx.stroke();
        ctx.globalAlpha = alfa; ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1.3; ctx.stroke();
        ctx.fillStyle = "#ffffff";
        ctx.beginPath(); ctx.arc(a.x, a.y, 1.8, 0, Math.PI * 2); ctx.fill();
        ctx.beginPath(); ctx.arc(b.x, b.y, 1.8, 0, Math.PI * 2); ctx.fill();
        ctx.globalAlpha = 1;
    }

    // Varios rayos que parpadean: cada par se enciende o no en cada golpe.
    function rayos(ctx, pares, amp, apagado) {
        var golpe = Math.floor(t * 14);
        var umbral = apagado === undefined ? 0.45 : apagado;
        for (var i = 0; i < pares.length; i++) {
            if (h1(golpe * 7.1 + i * 3.3) < umbral) continue;
            rayo(ctx, pares[i][0], pares[i][1], amp, golpe * 31 + i * 97, 0.9);
        }
    }

    // Fuego por capas detrás del objeto: resplandor de base, lenguas exteriores
    // rojo-naranja, lenguas interiores amarillas más cortas y jirones que se
    // desprenden de las puntas y se apagan al subir. Mezcla aditiva.

    function brasas(ctx) {
        ctx.save();
        ctx.globalCompositeOperation = "lighter";
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i], v = 1 - p.edad / p.vida;
            ctx.globalAlpha = v;
            ctx.fillStyle = v > 0.5 ? "#ffe39a" : "#ff7a1a";
            ctx.beginPath(); ctx.arc(p.x, p.y, p.tam, 0, Math.PI * 2); ctx.fill();
        }
        ctx.restore();
    }

    function nieve(ctx) {
        ctx.fillStyle = "#ffffff";
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i];
            ctx.globalAlpha = 0.75;
            ctx.beginPath(); ctx.arc(p.x, p.y, p.tam, 0, Math.PI * 2); ctx.fill();
        }
        ctx.globalAlpha = 1;
    }

    // Destellos de escarcha fijos que titilan (estrella de 4 puntas).
    function destellos(ctx, puntos) {
        for (var i = 0; i < puntos.length; i++) {
            var b = Math.pow(0.5 + 0.5 * Math.sin(t * 2.3 + i * 2.1), 3);
            var x = puntos[i][0], y = puntos[i][1], r = 2 + 4 * b;
            ctx.globalAlpha = 0.2 + 0.8 * b;
            ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(x - r, y); ctx.lineTo(x + r, y);
            ctx.moveTo(x, y - r); ctx.lineTo(x, y + r);
            ctx.stroke();
        }
        ctx.globalAlpha = 1;
    }

    // Escarcha que trepa desde una esquina: ramas finas con semilla fija.
    function escarcha(ctx, x, y, dirX, dirY, largo) {
        ctx.strokeStyle = "rgba(255,255,255,0.85)";
        ctx.lineWidth = 0.9;
        for (var i = 0; i < 5; i++) {
            var a = Math.atan2(dirY, dirX) + (h1(i + x) - 0.5) * 1.4;
            var l = largo * (0.5 + 0.5 * h1(i * 3 + y));
            var ex = x + Math.cos(a) * l, ey = y + Math.sin(a) * l;
            ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(ex, ey); ctx.stroke();
            for (var k = 1; k < 4; k++) {
                var bx = x + (ex - x) * k / 4, by = y + (ey - y) * k / 4, bl = l * 0.22;
                ctx.beginPath();
                ctx.moveTo(bx, by); ctx.lineTo(bx + Math.cos(a + 0.7) * bl, by + Math.sin(a + 0.7) * bl);
                ctx.moveTo(bx, by); ctx.lineTo(bx + Math.cos(a - 0.7) * bl, by + Math.sin(a - 0.7) * bl);
                ctx.stroke();
            }
        }
    }

    // Hielo pegado al objeto: una capa de escarcha (rime) irregular a lo largo del
    // borde y carámbanos translúcidos de forma irregular (estrechamientos, curva
    // leve, brillo en un lado) con una gota que se forma en la punta y cae.
    // bordeY(x) da la altura del borde del objeto en cada x.
    function carambanos(ctx, x0, x1, bordeY, n, largo) {
        // Carámbanos (detrás de la escarcha, que tapa su raíz).
        for (var i = 0; i < n; i++) {
            var x = x0 + (x1 - x0) * (i + 0.2 + 0.6 * h1(i * 5.1)) / n;
            var y = bordeY(x) - 1;
            var l = largo * (0.3 + 0.7 * h1(i * 7.3));
            var w = (x1 - x0) / n * (0.28 + 0.22 * h1(i * 2.9));
            var curva = (h1(i * 11.3) - 0.5) * w * 1.2;
            var izq = [], der = [], m = 10;
            for (var j = 0; j <= m; j++) {
                var f = j / m;
                var ancho = w * Math.pow(1 - f, 0.85) * (1 + 0.2 * Math.sin(f * 9 + i * 1.7));
                var cxj = x + curva * f * f;
                var yj = y + l * f;
                izq.push({ x: cxj - ancho, y: yj });
                der.push({ x: cxj + ancho * 0.85, y: yj });
            }
            ctx.beginPath();
            ctx.moveTo(izq[0].x, izq[0].y);
            for (var a = 1; a < izq.length; a++) ctx.lineTo(izq[a].x, izq[a].y);
            for (var b = der.length - 1; b >= 0; b--) ctx.lineTo(der[b].x, der[b].y);
            ctx.closePath();
            var g = ctx.createLinearGradient(x - w, 0, x + w, 0);
            g.addColorStop(0, "rgba(140,200,240,0.55)");
            g.addColorStop(0.3, "rgba(245,252,255,0.95)");
            g.addColorStop(0.55, "rgba(185,225,250,0.6)");
            g.addColorStop(1, "rgba(90,150,210,0.75)");
            ctx.fillStyle = g;
            ctx.fill();
            ctx.strokeStyle = "rgba(255,255,255,0.45)";
            ctx.lineWidth = 0.6;
            ctx.stroke();
            // Brillo interior en el lado iluminado.
            ctx.beginPath();
            ctx.moveTo(izq[1].x + w * 0.35, izq[1].y);
            ctx.lineTo(izq[Math.floor(m * 0.7)].x + w * 0.15, izq[Math.floor(m * 0.7)].y);
            ctx.strokeStyle = "rgba(255,255,255,0.8)";
            ctx.lineWidth = 0.8;
            ctx.stroke();
            // Gota: crece en la punta y cae.
            var punta = { x: x + curva, y: y + l };
            var ciclo = 2.5 + h1(i * 13) * 3, fase = ((t + h1(i * 17) * 5) % ciclo) / ciclo;
            var gy = fase < 0.7 ? punta.y + 1.5 : punta.y + 1.5 + (fase - 0.7) / 0.3 * 40;
            var gr = fase < 0.7 ? 0.6 + 1.1 * fase / 0.7 : 1.7;
            ctx.fillStyle = "rgba(220,242,255,0.9)";
            ctx.beginPath(); ctx.arc(punta.x, gy, gr, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = "rgba(255,255,255,0.9)";
            ctx.beginPath(); ctx.arc(punta.x - gr * 0.35, gy - gr * 0.35, gr * 0.35, 0, Math.PI * 2); ctx.fill();
        }
        // Escarcha pegada al borde: banda blanca irregular que sigue la forma.
        ctx.beginPath();
        var pasos = 40;
        for (var s = 0; s <= pasos; s++) {
            var xs = x0 + (x1 - x0) * s / pasos;
            var ys = bordeY(xs) - 2 - h1(s * 3.1) * 2;
            if (s === 0) ctx.moveTo(xs, ys); else ctx.lineTo(xs, ys);
        }
        for (var s2 = pasos; s2 >= 0; s2--) {
            var xb = x0 + (x1 - x0) * s2 / pasos;
            ctx.lineTo(xb, bordeY(xb) + 2 + h1(s2 * 7.7) * 3.5);
        }
        ctx.closePath();
        ctx.fillStyle = "rgba(240,250,255,0.92)";
        ctx.fill();
        // Cristalitos de la escarcha.
        for (var c = 0; c < 18; c++) {
            var xc = x0 + (x1 - x0) * h1(c * 2.3);
            var yc = bordeY(xc) + (h1(c * 5.9) - 0.5) * 4;
            ctx.fillStyle = "rgba(190,230,255,0.9)";
            ctx.fillRect(xc, yc, 1.2, 1.2);
        }
    }

    // Palo grande con relleno de lava que fluye y contorno incandescente.
    function paloLava(ctx, palo, cx, cy, tam) {
        Temporadas.trazarPalo(ctx, palo, cx, cy, tam * 0.8);
        ctx.lineJoin = "round";
        ctx.lineWidth = 6;
        ctx.strokeStyle = "rgba(255,90,20," + (0.35 + 0.15 * Math.sin(t * 3)) + ")";
        ctx.stroke();
        var d = (t * 0.25) % 1;
        var g = ctx.createLinearGradient(cx - tam / 2, cy - tam / 2, cx + tam / 2, cy + tam / 2);
        g.addColorStop(0, "#1a0503");
        g.addColorStop(Math.max(0.01, d * 0.6), "#ff4a10");
        g.addColorStop(Math.min(0.99, d * 0.6 + 0.2), "#ffd36a");
        g.addColorStop(Math.min(1, d * 0.6 + 0.4), "#ff4a10");
        g.addColorStop(1, "#1a0503");
        ctx.fillStyle = g;
        ctx.fill();
    }

    Canvas {
        id: lienzo
        anchors.fill: parent
        onPaint: deco.pintar(getContext("2d"))
    }

    function pintar(ctx) {
        ctx.reset();
        var w = width, h = height, cx = w / 2, cy = h / 2;
        var est = estilos[tema];
        var cw = w * 0.42, ch = cw * 1.4;

        switch (variante) {

        // ── FUEGO ─────────────────────────────────────────────────────────
        case "ficha_brasa":
            ficha(ctx, cx, cy, w * 0.34, "#1c0a05", "#ff6a1a", "#2a0f06", "S", "#ffb347");
            // Grietas incandescentes que laten en el aro.
            ctx.save(); ctx.globalCompositeOperation = "lighter";
            for (var i = 0; i < 6; i++) {
                var a = h1(i) * 6.28, l = w * 0.1;
                ctx.strokeStyle = "rgba(255,140,40," + (0.4 + 0.4 * Math.sin(t * 2 + i)) + ")";
                ctx.lineWidth = 1.2;
                ctx.beginPath();
                ctx.moveTo(cx + Math.cos(a) * w * 0.22, cy + Math.sin(a) * w * 0.22);
                ctx.lineTo(cx + Math.cos(a + 0.15) * (w * 0.22 + l), cy + Math.sin(a + 0.15) * (w * 0.22 + l));
                ctx.stroke();
            }
            ctx.restore();
            brasas(ctx);
            break;

        case "as_llamas":
            // Las llamas las pinta el shader de detrás.
            carta(ctx, cx, cy + 6, cw, ch, 0, "A", "S", est, "#ffb347");
            brasas(ctx);
            break;

        case "rey_brasas":
            carta(ctx, cx, cy, cw, ch, -0.08, "K", "H", est, "#ff4a10");
            // Bordes chamuscados: manchas negras en los cantos.
            ctx.save(); ctx.translate(cx, cy); ctx.rotate(-0.08);
            for (var j = 0; j < 7; j++) {
                var sx = (h1(j) - 0.5) * cw, sy = (h1(j + 9) < 0.5 ? -1 : 1) * ch / 2;
                var gr = ctx.createRadialGradient(sx, sy, 0, sx, sy, 10);
                gr.addColorStop(0, "rgba(0,0,0,0.8)");
                gr.addColorStop(0.6, "rgba(255,90,20," + (0.5 + 0.3 * Math.sin(t * 3 + j)) + ")");
                gr.addColorStop(1, "rgba(255,90,20,0)");
                ctx.fillStyle = gr;
                ctx.fillRect(sx - 10, sy - 10, 20, 20);
            }
            ctx.restore();
            brasas(ctx);
            break;

        case "trio_ases_fuego":
            for (var c = -1; c <= 1; c++)
                carta(ctx, cx + c * cw * 0.42, cy + Math.abs(c) * 5, cw * 0.82, ch * 0.82, c * 0.28, "A", ["S", "H", "C"][c + 1], est,
                      c === 0 ? "#ff4a10" : "#ffb347");
            brasas(ctx);
            break;

        case "pila_fundida":
            var rp = w * 0.27;
            var topsF = pila(ctx, cx, cy + h * 0.22, rp, 5, "#3a1206", "#ff6a1a", "#240904", "S", "#ffb347");
            // La ficha de arriba está al rojo: brilla y gotea oro fundido por el canto.
            var tf = topsF[topsF.length - 1];
            ctx.save(); ctx.globalCompositeOperation = "lighter";
            var gtf = ctx.createRadialGradient(tf.x, tf.y, 0, tf.x, tf.y, rp * 1.2);
            gtf.addColorStop(0, "rgba(255,120,30," + (0.35 + 0.1 * Math.sin(t * 4)) + ")");
            gtf.addColorStop(1, "rgba(255,80,20,0)");
            ctx.fillStyle = gtf; ctx.fillRect(tf.x - rp * 1.3, tf.y - rp * 1.3, rp * 2.6, rp * 2.6);
            ctx.restore();
            for (var d = 0; d < 4; d++) {
                var ang = 0.5 + d * 0.7;
                var px0 = tf.x + Math.cos(ang) * rp, py0 = tf.y + Math.sin(ang) * rp * 0.36 + rp * 0.2;
                var ciclo = 2 + h1(d) * 1.5, f = ((t + d * 0.7) % ciclo) / ciclo;
                var largoHilo = f * h * 0.3;
                var gh = ctx.createLinearGradient(0, py0, 0, py0 + largoHilo + 1);
                gh.addColorStop(0, "rgba(255,200,80,0.95)"); gh.addColorStop(1, "rgba(255,120,30,0.6)");
                ctx.strokeStyle = gh; ctx.lineWidth = 2.2; ctx.lineCap = "round";
                ctx.beginPath(); ctx.moveTo(px0, py0); ctx.lineTo(px0, py0 + largoHilo); ctx.stroke();
                ctx.fillStyle = "rgba(255,210,100,0.95)";
                ctx.beginPath(); ctx.arc(px0, py0 + largoHilo + 1.5, 2.2, 0, Math.PI * 2); ctx.fill();
            }
            brasas(ctx);
            break;

        case "picas_lava":
            paloLava(ctx, "S", cx, cy + 4, w * 0.75);
            brasas(ctx);
            break;

        // ── HIELO ─────────────────────────────────────────────────────────
        case "ficha_congelada":
            ficha(ctx, cx, cy, w * 0.34, "#cfe9f8", "#2a6fc4", "#eaf8ff", "D", "#2a6fc4");
            ctx.fillStyle = "rgba(255,255,255,0.35)";
            ctx.beginPath(); ctx.arc(cx, cy, w * 0.34, 0, Math.PI * 2); ctx.fill();
            escarcha(ctx, cx - w * 0.24, cy - w * 0.24, 1, 1, w * 0.18);
            escarcha(ctx, cx + w * 0.24, cy + w * 0.24, -1, -1, w * 0.16);
            destellos(ctx, [[cx - w * 0.15, cy - w * 0.1], [cx + w * 0.2, cy - w * 0.18], [cx + w * 0.05, cy + w * 0.22]]);
            break;

        case "reina_escarcha":
            carta(ctx, cx, cy, cw, ch, 0.06, "Q", "D", est, "#2a6fc4");
            ctx.save(); ctx.translate(cx, cy); ctx.rotate(0.06);
            escarcha(ctx, -cw / 2, -ch / 2, 1, 1, cw * 0.55);
            escarcha(ctx, cw / 2, ch / 2, -1, -1, cw * 0.5);
            ctx.restore();
            destellos(ctx, [[cx - cw * 0.3, cy - ch * 0.35], [cx + cw * 0.35, cy + ch * 0.3], [cx + cw * 0.2, cy - ch * 0.2]]);
            nieve(ctx);
            break;

        case "escalera_hielo":
            var rangos = ["10", "J", "Q", "K", "A"];
            var fondos = [];
            for (var e = 0; e < 5; e++) {
                var off = e - 2, gir = off * 0.16, pxe = cx + off * cw * 0.3, pye = cy - 8 + Math.abs(off) * 3;
                carta(ctx, pxe, pye, cw * 0.62, ch * 0.62, gir, rangos[e], "H", est, "#c4314f");
                fondos.push({ x: pxe - Math.sin(gir) * ch * 0.31, y: pye + Math.cos(gir) * ch * 0.31 });
            }
            // Borde de abajo del abanico, interpolado entre los pies de las cartas.
            var bordeEsc = function (x) {
                if (x <= fondos[0].x) return fondos[0].y;
                for (var z = 0; z < fondos.length - 1; z++)
                    if (x <= fondos[z + 1].x) {
                        var u = (x - fondos[z].x) / (fondos[z + 1].x - fondos[z].x);
                        return fondos[z].y + (fondos[z + 1].y - fondos[z].y) * u;
                    }
                return fondos[fondos.length - 1].y;
            };
            carambanos(ctx, fondos[0].x - cw * 0.18, fondos[4].x + cw * 0.18, bordeEsc, 9, h * 0.2);
            destellos(ctx, [[cx - cw * 0.6, cy - ch * 0.3], [cx + cw * 0.6, cy - ch * 0.25]]);
            break;

        case "diamante_hielo":
            // Rombo facetado: cuatro caras con tonos distintos y un brillo que barre.
            var r1 = w * 0.36;
            var caras = [["#eaf8ff", [cx, cy - r1], [cx, cy], [cx - r1 * 0.7, cy]],
                         ["#b9e1f7", [cx, cy - r1], [cx + r1 * 0.7, cy], [cx, cy]],
                         ["#7fb9e0", [cx - r1 * 0.7, cy], [cx, cy], [cx, cy + r1]],
                         ["#4d8fc9", [cx, cy], [cx + r1 * 0.7, cy], [cx, cy + r1]]];
            for (var q = 0; q < caras.length; q++) {
                ctx.fillStyle = caras[q][0];
                ctx.beginPath(); ctx.moveTo(caras[q][1][0], caras[q][1][1]);
                ctx.lineTo(caras[q][2][0], caras[q][2][1]); ctx.lineTo(caras[q][3][0], caras[q][3][1]);
                ctx.closePath(); ctx.fill();
            }
            ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1.2;
            ctx.beginPath(); ctx.moveTo(cx, cy - r1); ctx.lineTo(cx + r1 * 0.7, cy); ctx.lineTo(cx, cy + r1);
            ctx.lineTo(cx - r1 * 0.7, cy); ctx.closePath(); ctx.stroke();
            var fb = (t % 4) / 4;
            if (fb < 0.35) {
                var bx = cx - r1 + fb / 0.35 * r1 * 2;
                var gb = ctx.createLinearGradient(bx - 12, 0, bx + 12, 0);
                gb.addColorStop(0, "rgba(255,255,255,0)"); gb.addColorStop(0.5, "rgba(255,255,255,0.7)"); gb.addColorStop(1, "rgba(255,255,255,0)");
                ctx.save(); ctx.beginPath(); ctx.moveTo(cx, cy - r1); ctx.lineTo(cx + r1 * 0.7, cy); ctx.lineTo(cx, cy + r1);
                ctx.lineTo(cx - r1 * 0.7, cy); ctx.closePath(); ctx.clip();
                ctx.fillStyle = gb; ctx.fillRect(cx - r1, cy - r1, r1 * 2, r1 * 2); ctx.restore();
            }
            destellos(ctx, [[cx + r1 * 0.5, cy - r1 * 0.6], [cx - r1 * 0.6, cy + r1 * 0.5]]);
            nieve(ctx);
            break;

        case "carta_bloque_hielo":
            carta(ctx, cx, cy, cw * 0.85, ch * 0.85, -0.12, "A", "C", estilos["rayo"], "#cfdcff");
            // Bloque de hielo translúcido encima, con aristas claras y una grieta.
            rr(ctx, cx - cw * 0.62, cy - ch * 0.56, cw * 1.24, ch * 1.12, 8);
            var gi = ctx.createLinearGradient(cx - cw * 0.6, cy - ch * 0.5, cx + cw * 0.6, cy + ch * 0.5);
            gi.addColorStop(0, "rgba(220,245,255,0.55)"); gi.addColorStop(0.5, "rgba(150,210,245,0.25)"); gi.addColorStop(1, "rgba(220,245,255,0.5)");
            ctx.fillStyle = gi; ctx.fill();
            ctx.strokeStyle = "rgba(255,255,255,0.9)"; ctx.lineWidth = 1.4; ctx.stroke();
            ctx.strokeStyle = "rgba(255,255,255,0.6)"; ctx.lineWidth = 0.8;
            ctx.beginPath(); ctx.moveTo(cx + cw * 0.2, cy - ch * 0.56); ctx.lineTo(cx + cw * 0.05, cy - ch * 0.2);
            ctx.lineTo(cx + cw * 0.25, cy + ch * 0.05); ctx.stroke();
            destellos(ctx, [[cx - cw * 0.45, cy - ch * 0.4], [cx + cw * 0.5, cy + ch * 0.35]]);
            break;

        case "ficha_carambanos":
            ficha(ctx, cx, cy - h * 0.06, w * 0.32, "#cfe9f8", "#2a6fc4", "#eaf8ff", "C", "#2a6fc4");
            var rcf = w * 0.32, cyf = cy - h * 0.06;
            carambanos(ctx, cx - rcf * 0.85, cx + rcf * 0.85,
                       function (x) { var dx = x - cx; return cyf + Math.sqrt(Math.max(0, rcf * rcf - dx * dx)); }, 7, h * 0.24);
            destellos(ctx, [[cx - w * 0.12, cy - w * 0.2], [cx + w * 0.18, cy - w * 0.05]]);
            break;

        // ── RAYO ──────────────────────────────────────────────────────────
        case "ficha_electrica":
            var rf = w * 0.34;
            ficha(ctx, cx, cy, rf, "#1a1f2e", "#9fb2ff", "#252b3d", "C", "#cfdcff");
            // Rayos que saltan de muesca a muesca por fuera del aro.
            var paresF = [];
            for (var m = 0; m < 4; m++) {
                var a0 = m / 4 * 6.28 + 0.4, a1 = a0 + 0.9;
                paresF.push([{ x: cx + Math.cos(a0) * rf, y: cy + Math.sin(a0) * rf },
                             { x: cx + Math.cos(a1) * rf, y: cy + Math.sin(a1) * rf }]);
            }
            rayos(ctx, paresF, 10);
            break;

        case "as_cargado":
            carta(ctx, cx, cy, cw, ch, 0, "A", "C", est, "#cfdcff");
            rayos(ctx, [[{ x: cx - cw / 2, y: cy - ch * 0.3 }, { x: cx - cw / 2, y: cy + ch * 0.25 }],
                        [{ x: cx + cw / 2, y: cy - ch * 0.2 }, { x: cx + cw / 2, y: cy + ch * 0.35 }],
                        [{ x: cx - cw * 0.3, y: cy - ch / 2 }, { x: cx + cw * 0.3, y: cy - ch / 2 }]], 9);
            break;

        case "trio_sietes_arco":
            // Tres sietes: el trío se lee por las cartas; los rayos las unen.
            var pos = [];
            for (var s = -1; s <= 1; s++) {
                var px = cx + s * cw * 0.62, py = cy + Math.abs(s) * 6;
                carta(ctx, px, py, cw * 0.7, ch * 0.7, s * 0.12, "7", ["S", "H", "C"][s + 1], est,
                      s === 0 ? "#ff6b8a" : "#cfdcff");
                pos.push({ x: px, y: py - ch * 0.38 });
            }
            rayos(ctx, [[pos[0], pos[1]], [pos[1], pos[2]]], 12, 0.12);
            break;

        case "trebol_tormenta":
            Temporadas.trazarPalo(ctx, "C", cx, cy + 4, w * 0.62);
            ctx.lineJoin = "round";
            ctx.lineWidth = 5; ctx.strokeStyle = "rgba(70,140,255," + (0.3 + 0.2 * Math.sin(t * 6)) + ")";
            ctx.stroke();
            var gt = ctx.createLinearGradient(0, cy - w * 0.3, 0, cy + w * 0.3);
            gt.addColorStop(0, "#4a5470"); gt.addColorStop(1, "#151a26");
            ctx.fillStyle = gt; ctx.fill();
            // Rayos entre los tres lóbulos del trébol.
            var lob = [{ x: cx, y: cy - w * 0.2 }, { x: cx - w * 0.19, y: cy + w * 0.02 }, { x: cx + w * 0.19, y: cy + w * 0.02 }];
            rayos(ctx, [[lob[0], lob[1]], [lob[1], lob[2]], [lob[2], lob[0]]], 8);
            break;

        case "pila_chispa":
            var rc = w * 0.27;
            var topsR = pila(ctx, cx, cy + h * 0.22, rc, 5, "#1a1f2e", "#9fb2ff", "#252b3d", "C", "#cfdcff");
            // Arcos que saltan entre cantos de la pila, por los dos lados y por encima.
            rayos(ctx, [[{ x: topsR[0].x - rc, y: topsR[0].y + 4 }, { x: topsR[3].x - rc, y: topsR[3].y + 4 }],
                        [{ x: topsR[1].x + rc, y: topsR[1].y + 4 }, { x: topsR[4].x + rc, y: topsR[4].y + 4 }],
                        [{ x: topsR[4].x - rc * 0.6, y: topsR[4].y }, { x: topsR[4].x + rc * 0.6, y: topsR[4].y }]], 7);
            break;

        case "poker_reyes":
            var palos = ["S", "H", "D", "C"];
            var tops = [];
            for (var r2 = 0; r2 < 4; r2++) {
                var o = r2 - 1.5;
                var kx = cx + o * cw * 0.34, ky = cy + Math.abs(o) * 4;
                carta(ctx, kx, ky, cw * 0.62, ch * 0.62, o * 0.18, "K", palos[r2], est,
                      (r2 === 1 || r2 === 2) ? "#ff6b8a" : "#cfdcff");
                tops.push({ x: kx + o * 6, y: ky - ch * 0.32 });
            }
            rayos(ctx, [[tops[0], tops[3]]], 14);
            break;
        }
    }
}
