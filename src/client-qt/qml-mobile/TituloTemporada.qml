// TituloTemporada.qml (móvil) — título con puesto del podio de una temporada, con el
// efecto del tema. Va bajo el nombre del jugador, así que el efecto es pequeño y
// pasivo. El 1.º lleva el efecto completo; el 2.º y el 3.º, cada vez más suave.
//   fuego : letras de lava que fluye, contorno incandescente y brasas que suben
//   hielo : letras escarchadas, un destello que las cruza y nieve fina
//   rayo  : letras de acero con resplandor azul y chispas que saltan entre letras
pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: titulo
    property string tema: "fuego"
    property int puesto: 1
    /// false: quieto, para listas y miniaturas (cada dibujo animado repinta su lienzo).
    property bool animado: true
    readonly property string texto: Temporadas.nombreTitulo(tema, puesto)
    readonly property real fuerza: puesto === 1 ? 1.0 : puesto === 2 ? 0.7 : 0.45
    width: 300
    height: 64

    /// Ancho de la palabra a su tamaño natural, para quien quiera ajustarse a ella.
    readonly property real anchoTexto: medida.advanceWidth
    TextMetrics { id: medida; text: titulo.texto; font.family: Tema.fuenteElegante; font.bold: true; font.pixelSize: Math.max(1, Math.round(titulo.height * 0.42)) }
    property real t: 0
    property real ultimo: Date.now()
    property var parts: []

    Timer {
        interval: 50
        repeat: true
        running: titulo.visible && titulo.animado
        onTriggered: {
            var ahora = Date.now();
            var dt = Math.min((ahora - titulo.ultimo) / 1000, 0.1);
            titulo.ultimo = ahora;
            titulo.t += dt;
            if ((titulo.tema === "fuego" || titulo.tema === "hielo") && Math.random() < 14 * titulo.fuerza * dt) {
                var fuego = titulo.tema === "fuego";
                titulo.parts.push({ x: titulo.width * (0.1 + 0.8 * Math.random()),
                                    y: fuego ? titulo.height * 0.62 : -2,
                                    vx: (Math.random() - 0.5) * 12, vy: fuego ? -18 - Math.random() * 20 : 8 + Math.random() * 8,
                                    vida: fuego ? 0.9 : 2.5, edad: 0 });
            }
            var vivas = [];
            for (var i = 0; i < titulo.parts.length; i++) {
                var p = titulo.parts[i];
                p.edad += dt;
                if (p.edad < p.vida) { p.x += p.vx * dt; p.y += p.vy * dt; vivas.push(p); }
            }
            titulo.parts = vivas;
            lienzo.requestPaint();
        }
    }

    function h1(n) { var x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); }

    /// Resplandor de las letras: la misma palabra alrededor, muy tenue. No con strokeText:
    /// en Qt 6 deja además un trazo suelto con esta fuente.
    function halo(ctx, txt, x, y) {
        ctx.fillStyle = ctx.strokeStyle;
        ctx.globalAlpha = 0.34;
        for (var i = 0; i < 8; i++) ctx.fillText(txt, x + Math.cos(i * Math.PI / 4) * ctx.lineWidth / 2, y + Math.sin(i * Math.PI / 4) * ctx.lineWidth / 2);
        ctx.globalAlpha = 1;
    }

    Canvas {
        id: lienzo
        anchors.fill: parent
        // Quieto (animado: false) nadie más lo repinta al cambiar de puesto, tema o idioma.
        readonly property string clave: titulo.tema + titulo.puesto + titulo.texto
        onClaveChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var t = titulo.t, k = titulo.fuerza, w = width, h = height;
            var tam = Math.round(h * 0.42);
            ctx.font = "bold " + tam + "px '" + Tema.fuenteElegante + "'";
            tam = Math.min(tam, Math.floor(tam * (w - 20) / ctx.measureText(titulo.texto).width));
            ctx.font = "bold " + tam + "px '" + Tema.fuenteElegante + "'";
            ctx.textAlign = "center";
            ctx.textBaseline = "middle";
            var cx = w / 2, cy = h * 0.52, txt = titulo.texto;
            var ancho = ctx.measureText(txt).width;

            if (titulo.tema === "fuego") {
                ctx.lineWidth = 5;
                ctx.strokeStyle = "rgba(255,90,20," + ((0.25 + 0.12 * Math.sin(t * 3)) * k) + ")";
                titulo.halo(ctx, txt, cx, cy);
                var d = (t * 0.2) % 1;
                var g = ctx.createLinearGradient(cx - ancho / 2, 0, cx + ancho / 2, 0);
                g.addColorStop(0, "#ff4a10");
                g.addColorStop(Math.max(0.01, d * 0.7), "#ff7a1a");
                g.addColorStop(Math.min(0.98, d * 0.7 + 0.15), "#ffe39a");
                g.addColorStop(Math.min(0.99, d * 0.7 + 0.3), "#ff7a1a");
                g.addColorStop(1, "#c22a08");
                ctx.fillStyle = g;
                ctx.fillText(txt, cx, cy);
                ctx.globalCompositeOperation = "lighter";
                for (var i = 0; i < titulo.parts.length; i++) {
                    var p = titulo.parts[i], v = 1 - p.edad / p.vida;
                    ctx.globalAlpha = v; ctx.fillStyle = "#ffb347";
                    ctx.beginPath(); ctx.arc(p.x, p.y, 1.2, 0, Math.PI * 2); ctx.fill();
                }
                ctx.globalAlpha = 1;
                ctx.globalCompositeOperation = "source-over";
            }

            // Temporada 0: una sola palabra, en el metal del puesto, con un reflejo lento.
            if (titulo.tema === "origen") {
                var metales = [["#fff3c4", "#e3b04b", "#8f6420"], ["#ffffff", "#bcc5cf", "#68717c"], ["#ffd9b8", "#c9804a", "#6e3d1c"]];
                var me = metales[Math.max(0, Math.min(2, titulo.puesto - 1))];
                ctx.fillStyle = "rgba(0,0,0,0.55)";
                ctx.fillText(txt, cx, cy + Math.max(1, tam * 0.05));
                var go = ctx.createLinearGradient(0, cy - tam / 2, 0, cy + tam / 2);
                go.addColorStop(0, me[0]); go.addColorStop(0.5, me[1]); go.addColorStop(1, me[2]);
                ctx.fillStyle = go;
                ctx.fillText(txt, cx, cy);
                var fo = (t % 5) / 5;
                if (fo < 0.35) {
                    var xo = cx - ancho / 2 + (fo / 0.35) * ancho;
                    var gg = ctx.createLinearGradient(xo - tam * 0.6, 0, xo + tam * 0.6, 0);
                    gg.addColorStop(0, "rgba(255,255,255,0)"); gg.addColorStop(0.5, "rgba(255,255,255,0.75)"); gg.addColorStop(1, "rgba(255,255,255,0)");
                    ctx.save();
                    ctx.globalCompositeOperation = "source-atop";
                    ctx.fillStyle = gg;
                    ctx.fillRect(0, 0, w, h);
                    ctx.restore();
                }
            }

            if (titulo.tema === "hielo") {
                ctx.lineWidth = 4;
                ctx.strokeStyle = "rgba(150,215,255," + (0.35 * k) + ")";
                titulo.halo(ctx, txt, cx, cy);
                var gi = ctx.createLinearGradient(0, cy - tam / 2, 0, cy + tam / 2);
                gi.addColorStop(0, "#ffffff"); gi.addColorStop(0.55, "#cfeaff"); gi.addColorStop(1, "#6fb0e0");
                ctx.fillStyle = gi;
                ctx.fillText(txt, cx, cy);
                // Destello que cruza las letras cada 4 s, recortado a las propias letras.
                var f = (t % 4) / 4;
                if (f < 0.3) {
                    var x = cx - ancho / 2 + (f / 0.3) * ancho;
                    var gb = ctx.createLinearGradient(x - 18, 0, x + 18, 0);
                    gb.addColorStop(0, "rgba(255,255,255,0)"); gb.addColorStop(0.5, "rgba(255,255,255," + k + ")"); gb.addColorStop(1, "rgba(255,255,255,0)");
                    ctx.save();
                    ctx.globalCompositeOperation = "source-atop";
                    ctx.fillStyle = gb;
                    ctx.fillRect(0, 0, w, h);
                    ctx.restore();
                }
                ctx.fillStyle = "#ffffff";
                for (var j = 0; j < titulo.parts.length; j++) {
                    var q = titulo.parts[j];
                    ctx.globalAlpha = 0.7 * (1 - q.edad / q.vida);
                    ctx.beginPath(); ctx.arc(q.x, q.y, 1, 0, Math.PI * 2); ctx.fill();
                }
                ctx.globalAlpha = 1;
            }

            if (titulo.tema === "rayo") {
                var latido = 0.6 + 0.4 * Math.abs(Math.sin(t * 7) * Math.sin(t * 2.1));
                ctx.lineWidth = 5;
                ctx.strokeStyle = "rgba(60,140,255," + (0.35 * k * latido) + ")";
                titulo.halo(ctx, txt, cx, cy);
                var gr = ctx.createLinearGradient(0, cy - tam / 2, 0, cy + tam / 2);
                gr.addColorStop(0, "#f2f5fa"); gr.addColorStop(0.5, "#9aa6ba"); gr.addColorStop(1, "#5a6578");
                ctx.fillStyle = gr;
                ctx.fillText(txt, cx, cy);
                // Chispas que saltan entre dos puntos de las letras.
                var golpe = Math.floor(t * 12);
                ctx.lineJoin = "round";
                for (var a = 0; a < 2; a++) {
                    if (titulo.h1(golpe * 3.1 + a * 7) > 0.55 * k + 0.1) continue;
                    var x0 = cx - ancho / 2 + ancho * titulo.h1(golpe * 1.3 + a);
                    var x1 = x0 + (titulo.h1(golpe * 2.7 + a) - 0.5) * ancho * 0.35;
                    var y0 = cy - tam * 0.45;
                    ctx.beginPath(); ctx.moveTo(x0, y0);
                    for (var s = 1; s <= 5; s++)
                        ctx.lineTo(x0 + (x1 - x0) * s / 5, y0 - 4 + (titulo.h1(golpe + s * 5 + a) - 0.5) * 10);
                    ctx.strokeStyle = "rgba(60,140,255,0.5)"; ctx.lineWidth = 3; ctx.stroke();
                    ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1; ctx.stroke();
                }
            }
        }
    }
}
