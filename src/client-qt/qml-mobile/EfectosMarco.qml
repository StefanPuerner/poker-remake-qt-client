// EfectosMarco.qml (móvil) — las partículas que rodean un marco de temporada.
// Todo se dibuja en un único Canvas con una simulación propia. No usa
// QtQuick.Particles (ver docs/temas-temporada-recursos.md, sección 7). Cada tema tiene su mecánica:
//   fuego : brasas que salen del aro y suben, con un halo que parpadea
//   hielo : copos que caen con deriva, y destellos de escarcha fijos en el aro
//   rayo  : arcos eléctricos que saltan por el aro, con chispas en los extremos
//
// Rendimiento: como mucho ~120 partículas, un solo Canvas, 30 fps.
// Medir con `--medir` (fps del banco) y QT_LOGGING_RULES=qt.scenegraph.time.*.
import QtQuick

Item {
    id: raiz
    property string tema: "fuego"
    // Rayo: "pocos" = arcos sueltos que saltan de vez en cuando;
    // "electrico" = el marco electrificado: arcos largos y frecuentes sobre el metal.
    property string modo: "pocos"
    property real radio: width / 2 - 26
    width: 260
    height: 260

    // Reloj continuo para el shader: 1 unidad por segundo, sin saltos de 33 ms.
    property real tiempoVisual: 0
    NumberAnimation on tiempoVisual {
        from: 0; to: 100000; duration: 100000000
        loops: Animation.Infinite
        running: raiz.visible
    }

    // Llamas reales: shader sobre un área mayor que el marco, para que la
    // llama tenga espacio por fuera del aro (ver assets/temporadas/shaders/llama.frag).
    ShaderEffect {
        id: llamas
        width: 340
        height: 340
        anchors.centerIn: parent
        visible: raiz.tema === "fuego"
        property real time: raiz.tiempoVisual
        property real radio: (raiz.radio + 4) / 340
        fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/shaders/llama.frag.qsb"
    }

    Canvas {
        id: lienzo
        anchors.fill: parent
        renderTarget: Canvas.Image

        // Partículas vivas: { x, y, vx, vy, vida, edad, tam, tipo, fase }
        property var particulas: []
        // Arcos vivos: { pts, nace }. Cada uno aparece y se apaga en ~0,2 s.
        property var trazos: []
        property real proximoArco: 0
        property real tiempo: 0
        property real ultimo: Date.now()

        function emitir() {
            var cx = width / 2, cy = height / 2, r = raiz.radio;
            var a = Math.random() * Math.PI * 2;
            if (raiz.tema === "fuego") {
                // Brasa: sale del aro hacia fuera y sube.
                particulas.push({ x: cx + Math.cos(a) * r, y: cy + Math.sin(a) * r,
                    vx: Math.cos(a) * 30 + (Math.random() - 0.5) * 60,
                    vy: -70 - Math.random() * 90,
                    vida: 0.5 + Math.random() * 0.7, edad: 0,
                    tam: 1.6 + Math.random() * 2.2, tipo: "brasa", fase: 0 });
            } else if (raiz.tema === "hielo") {
                // Copo: cae desde arriba con deriva lenta.
                particulas.push({ x: cx - r + Math.random() * r * 2, y: cy - r - 6,
                    vx: 0, vy: 26 + Math.random() * 18,
                    vida: 4 + Math.random() * 2, edad: 0,
                    tam: 1.6 + Math.random() * 2.4, tipo: "copo",
                    fase: Math.random() * Math.PI * 2 });
            }
        }

        // Copo de nieve de seis brazos con dos ramas por brazo (trazos nítidos).
        function copo(ctx, x, y, tamano, giro) {
            ctx.save();
            ctx.translate(x, y);
            ctx.rotate(giro);
            ctx.beginPath();
            for (var i = 0; i < 6; i++) {
                var a = i * Math.PI / 3;
                var ca = Math.cos(a), sa = Math.sin(a);
                ctx.moveTo(0, 0);
                ctx.lineTo(ca * tamano, sa * tamano);
                var bx = ca * tamano * 0.6, by = sa * tamano * 0.6;
                ctx.moveTo(bx, by);
                ctx.lineTo(bx + Math.cos(a + 0.6) * tamano * 0.35, by + Math.sin(a + 0.6) * tamano * 0.35);
                ctx.moveTo(bx, by);
                ctx.lineTo(bx + Math.cos(a - 0.6) * tamano * 0.35, by + Math.sin(a - 0.6) * tamano * 0.35);
            }
            ctx.stroke();
            ctx.restore();
        }

        // extension: semiángulo máximo del arco (rad). enBanda: los extremos caen
        // sobre la franja del metal, no solo en el borde interior.
        function generarArco(extension, enBanda) {
            var cx = width / 2, cy = height / 2, r = raiz.radio;
            var ext = extension || 0.8;
            var a0 = Math.random() * Math.PI * 2;
            var a1 = a0 + (Math.random() - 0.5) * 2 * ext;
            var rExtremo = enBanda ? r + 17 + (Math.random() - 0.5) * 18 : r;
            var x0 = cx + Math.cos(a0) * rExtremo, y0 = cy + Math.sin(a0) * rExtremo;
            var x1 = cx + Math.cos(a1) * rExtremo, y1 = cy + Math.sin(a1) * rExtremo;
            var pts = [], pasos = 12;
            for (var i = 0; i <= pasos; i++) {
                var t = i / pasos;
                var x = x0 + (x1 - x0) * t, y = y0 + (y1 - y0) * t;
                if (i > 0 && i < pasos) {
                    var desvio = (Math.random() - 0.5) * 26;
                    var dx = -(y1 - y0), dy = (x1 - x0);
                    var largo = Math.sqrt(dx * dx + dy * dy) || 1;
                    x += dx / largo * desvio;
                    y += dy / largo * desvio;
                }
                pts.push({ x: x, y: y });
            }
            return pts;
        }

        Timer {
            id: reloj
            interval: 33
            repeat: true
            running: raiz.visible
            onTriggered: {
                // Tiempo real transcurrido, no 16 ms fijos: si el Canvas tarda más en
                // pintar, el Timer dispara más tarde y la animación iba a cámara lenta.
                var ahora = Date.now();
                var dt = Math.min((ahora - lienzo.ultimo) / 1000, 0.05);
                lienzo.ultimo = ahora;
                lienzo.tiempo += dt;

                // Emisión: fuego unas 45 brasas/s, hielo unos 25 copos/s.
                if (raiz.tema === "fuego" && Math.random() < 45 * dt) lienzo.emitir();
                if (raiz.tema === "hielo" && Math.random() < 25 * dt) lienzo.emitir();
                // Rayo: cadencia regular (cada 60-100 ms), no al azar, para que el
                // parpadeo no tenga huecos irregulares. Cada arco se apaga solo.
                if (raiz.tema === "rayo") {
                    var electrico = raiz.modo === "electrico";
                    // Pocos: disparos irregulares de 0,09-0,20 s, uno o dos arcos.
                    // Electrificado: disparos de 0,04-0,10 s, uno a tres arcos largos
                    // que atraviesan la franja del metal.
                    while (lienzo.proximoArco <= lienzo.tiempo) {
                        var n = electrico ? 1 + Math.floor(Math.random() * 3)
                                          : (Math.random() < 0.75 ? 1 : 0) + (Math.random() < 0.3 ? 1 : 0);
                        for (var k = 0; k < n; k++)
                            lienzo.trazos.push({ pts: lienzo.generarArco(electrico ? 1.7 : 0.8, electrico),
                                                 nace: lienzo.proximoArco + k * 0.01 });
                        lienzo.proximoArco += electrico ? 0.04 + Math.random() * 0.06 : 0.09 + Math.random() * 0.11;
                    }
                    // Cada arco dura unos 0,2 s: al solaparse se ven varios a la vez.
                    lienzo.trazos = lienzo.trazos.filter(function (a) { return lienzo.tiempo - a.nace < 0.2; });
                }

                // Avanzar partículas y quitar las que han muerto.
                var vivas = [];
                for (var i = 0; i < lienzo.particulas.length; i++) {
                    var p = lienzo.particulas[i];
                    p.edad += dt;
                    if (p.edad >= p.vida) continue;
                    if (p.tipo === "copo")
                        p.x += Math.sin(lienzo.tiempo * 2 + p.fase) * 12 * dt;
                    if (p.tipo === "brasa") {
                        // Turbulencia: la brasa se desvía al azar y frena un poco.
                        p.vx += (Math.random() - 0.5) * 520 * dt;
                        p.vy += (Math.random() - 0.5) * 120 * dt;
                        p.vx *= 1 - 0.8 * dt;
                    }
                    p.x += p.vx * dt;
                    p.y += p.vy * dt;
                    vivas.push(p);
                }
                lienzo.particulas = vivas;
                lienzo.requestPaint();
            }
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var cx = width / 2, cy = height / 2, r = raiz.radio;

            if (raiz.tema === "fuego") {
                // Aro al rojo vivo, pegado al borde del marco.
                var calor = 0.55 + 0.25 * Math.sin(tiempo * 7) + 0.1 * Math.sin(tiempo * 23);
                ctx.beginPath();
                ctx.arc(cx, cy, raiz.radio + 2, 0, Math.PI * 2);
                ctx.strokeStyle = "rgba(255, 70, 20, " + calor + ")";
                ctx.lineWidth = 3;
                ctx.stroke();
                ctx.globalCompositeOperation = "lighter";
                for (var i = 0; i < particulas.length; i++) {
                    var p = particulas[i];
                    var vida = 1 - p.edad / p.vida;
                    ctx.globalAlpha = Math.max(0, vida);
                    ctx.beginPath();
                    ctx.arc(p.x, p.y, p.tam * (0.5 + vida * 0.5), 0, Math.PI * 2);
                    ctx.fillStyle = vida > 0.6 ? "#fff2a8" : "#ff7a1a";
                    ctx.fill();
                }
                ctx.globalCompositeOperation = "source-over";
                ctx.globalAlpha = 1;
            }

            if (raiz.tema === "hielo") {
                // Anillo frío y destellos fijos en el aro que titilan a su ritmo.
                ctx.beginPath();
                ctx.arc(cx, cy, r + 4, 0, Math.PI * 2);
                ctx.strokeStyle = "rgba(127, 196, 255, 0.35)";
                ctx.lineWidth = 3;
                ctx.stroke();
                // Copos fijos en el aro, girando despacio y encendiéndose a su ritmo.
                ctx.strokeStyle = "#eaf8ff";
                ctx.lineWidth = 1.1;
                ctx.lineCap = "round";
                for (var s = 0; s < 8; s++) {
                    var ang = s / 8 * Math.PI * 2 + 0.3;
                    var brillo = 0.5 + 0.5 * Math.sin(tiempo * 2.5 + s * 1.7);
                    ctx.globalAlpha = 0.35 + 0.65 * brillo;
                    copo(ctx, cx + Math.cos(ang) * (r + 4), cy + Math.sin(ang) * (r + 4), 5, tiempo * 0.4 + s);
                }
                // Copos que caen, girando sobre sí mismos.
                for (var j = 0; j < particulas.length; j++) {
                    var c = particulas[j];
                    var t = 1 - c.edad / c.vida;
                    ctx.globalAlpha = 0.85 * Math.min(1, t * 2);
                    copo(ctx, c.x, c.y, c.tam * 1.4, c.fase + tiempo * 1.5);
                }
                ctx.globalAlpha = 1;
            }

            if (raiz.tema === "rayo") {
                // El metal del aro se ilumina donde pasa el arco. La luz se recorta
                // a la franja del metal (anillo entre el borde interior y el exterior
                // del marco), así no sale ningún resplandor hacia el aire.
                ctx.save();
                ctx.beginPath();
                ctx.arc(cx, cy, r + 26, 0, Math.PI * 2);
                ctx.arc(cx, cy, r + 5, 0, Math.PI * 2, true);
                ctx.clip();
                ctx.globalCompositeOperation = "lighter";
                for (var m = 0; m < trazos.length; m++) {
                    var fund = 1 - (tiempo - trazos[m].nace) / 0.2;
                    if (fund <= 0) continue;
                    var puntos = trazos[m].pts;
                    for (var n = 0; n < puntos.length; n += 2) {
                        var dx = puntos[n].x - cx, dy = puntos[n].y - cy;
                        var dist = Math.sqrt(dx * dx + dy * dy);
                        if (dist < r || dist > r + 40) continue;
                        var px = puntos[n].x, py = puntos[n].y;
                        var luz = ctx.createRadialGradient(px, py, 0, px, py, 26);
                        luz.addColorStop(0, "rgba(140, 185, 255, " + (0.55 * fund) + ")");
                        luz.addColorStop(1, "rgba(140, 185, 255, 0)");
                        ctx.fillStyle = luz;
                        ctx.fillRect(px - 26, py - 26, 52, 52);
                    }
                }
                ctx.restore();
                ctx.globalCompositeOperation = "source-over";

                ctx.lineJoin = "round";
                for (var k = 0; k < trazos.length; k++) {
                    var pts = trazos[k].pts;
                    // Se apaga en 0,2 s: el destello cae suave en vez de cortarse.
                    var fundido = 1 - (tiempo - trazos[k].nace) / 0.2;
                    if (fundido <= 0) continue;
                    ctx.globalAlpha = fundido;
                    ctx.beginPath();
                    ctx.moveTo(pts[0].x, pts[0].y);
                    for (var q = 1; q < pts.length; q++) ctx.lineTo(pts[q].x, pts[q].y);
                    // Resplandor azul (halo ancho y tenue), luego el núcleo blanco
                    // con un toque azul alrededor: el rayo queda blanco, el brillo azul.
                    ctx.strokeStyle = "rgba(40, 120, 255, 0.5)";
                    ctx.lineWidth = 9;
                    ctx.stroke();
                    ctx.strokeStyle = "#ffffff";
                    ctx.lineWidth = 1.6;
                    ctx.stroke();
                    // Chispas en los dos extremos del arco.
                    ctx.fillStyle = "#cfe6ff";
                    ctx.beginPath(); ctx.arc(pts[0].x, pts[0].y, 2.5, 0, Math.PI * 2); ctx.fill();
                    ctx.beginPath(); ctx.arc(pts[pts.length - 1].x, pts[pts.length - 1].y, 2.5, 0, Math.PI * 2); ctx.fill();
                }
                ctx.globalAlpha = 1;
            }
        }
    }
}
