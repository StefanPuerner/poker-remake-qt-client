// AuraGanador.qml (móvil) — aura que rodea el avatar del jugador que lidera la partida
// (más fichas) o que la gana. Es el premio del 1.º de cada temporada, distinto del
// marco: el marco es el anillo; el aura es lo que sale de detrás de él.
//
// Dos intensidades: "liderando" (presencia tranquila, no distrae durante la mano)
// y "ganando" (más intensa, al ganar la partida).
//   fuego : resplandor que late + corona de llamas (llama.frag) + brasas que suben
//   hielo : niebla fría + esquirlas de hielo que orbitan despacio + destellos
//   origen: rayos de luz dorada que giran despacio (Temporada 0)
//   rayo  : resplandor eléctrico + arcos que saltan del avatar hacia fuera (bola de plasma)
import QtQuick

Item {
    id: aura
    property string tema: "fuego"
    property bool ganando: false
    /// false: quieto, para listas y miniaturas (cada dibujo animado repinta su lienzo).
    property bool animado: true
    readonly property real intensidad: ganando ? 1.0 : 0.6
    width: 220
    height: 220

    readonly property real radioAvatar: 52

    onTemaChanged: { delante.requestPaint(); detras.requestPaint(); }   // quieta, nadie más la repinta

    property real t: 0
    property real ultimo: Date.now()
    property var parts: []

    Timer {
        interval: 33
        repeat: true
        running: aura.visible && aura.animado
        onTriggered: {
            var ahora = Date.now();
            var dt = Math.min((ahora - aura.ultimo) / 1000, 0.05);
            aura.ultimo = ahora;
            aura.t += dt;
            aura.avanzar(dt);
            delante.requestPaint();
            detras.requestPaint();
        }
    }

    function h1(n) { var x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); }

    function avanzar(dt) {
        var cx = width / 2, cy = height / 2, r = radioAvatar;
        if (tema === "fuego" && Math.random() < 28 * intensidad * dt) {
            var a = -Math.PI / 2 + (Math.random() - 0.5) * 2.6;
            parts.push({ x: cx + Math.cos(a) * r, y: cy + Math.sin(a) * r, vx: (Math.random() - 0.5) * 30,
                         vy: -30 - Math.random() * 50, vida: 0.7 + Math.random() * 0.8, edad: 0, tam: 1 + Math.random() * 1.6 });
        }
        var vivas = [];
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i];
            p.edad += dt;
            if (p.edad >= p.vida) continue;
            p.vx += (Math.random() - 0.5) * 150 * dt;
            p.x += p.vx * dt; p.y += p.vy * dt;
            vivas.push(p);
        }
        parts = vivas;
    }

    // Resplandor y niebla, por detrás de todo.
    Canvas {
        id: detras
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var cx = width / 2, cy = height / 2, r = aura.radioAvatar, k = aura.intensidad, t = aura.t;
            var col = aura.tema === "fuego" ? "255,110,30" : aura.tema === "hielo" ? "150,215,255" : aura.tema === "origen" ? "240,190,90" : "70,140,255";
            var latido = aura.tema === "fuego" ? 0.8 + 0.2 * Math.sin(t * 3)
                       : aura.tema === "hielo" || aura.tema === "origen" ? 0.85 + 0.15 * Math.sin(t * 1.2)
                       : 0.75 + 0.25 * Math.abs(Math.sin(t * 9) * Math.sin(t * 2.3));
            var g = ctx.createRadialGradient(cx, cy, r * 0.8, cx, cy, r * 2.0);
            g.addColorStop(0, "rgba(" + col + "," + (0.55 * k * latido) + ")");
            g.addColorStop(1, "rgba(" + col + ",0)");
            ctx.fillStyle = g;
            ctx.fillRect(0, 0, width, height);
            if (aura.tema === "origen") {
                // Rayos de luz dorada que giran muy despacio, unos en un sentido y otros en otro.
                ctx.globalCompositeOperation = "lighter";
                for (var q = 0; q < 26; q++) {
                    var ar = t * (q % 2 ? 0.10 : -0.07) + q / 26 * Math.PI * 2, me = 0.018 + 0.035 * aura.h1(q);
                    var lr = r * (1.45 + 0.45 * aura.h1(q * 3.3) + 0.08 * Math.sin(t * 1.4 + q));
                    var gl = ctx.createRadialGradient(cx, cy, r * 0.9, cx, cy, lr);
                    gl.addColorStop(0, "rgba(255,225,150," + (0.42 * k) + ")");
                    gl.addColorStop(1, "rgba(255,200,90,0)");
                    ctx.fillStyle = gl;
                    ctx.beginPath(); ctx.moveTo(cx, cy);
                    ctx.arc(cx, cy, lr, ar - me, ar + me); ctx.closePath(); ctx.fill();
                }
                ctx.globalCompositeOperation = "source-over";
            }
            if (aura.tema === "hielo") {
                // Niebla fría que gira despacio: tres lóbulos desplazados.
                for (var i = 0; i < 3; i++) {
                    var a = t * 0.25 + i * 2.1;
                    var nx = cx + Math.cos(a) * r * 0.5, ny = cy + Math.sin(a) * r * 0.5;
                    var gn = ctx.createRadialGradient(nx, ny, 0, nx, ny, r * 1.7);
                    gn.addColorStop(0, "rgba(220,240,255," + (0.12 * k) + ")");
                    gn.addColorStop(1, "rgba(220,240,255,0)");
                    ctx.fillStyle = gn;
                    ctx.fillRect(0, 0, width, height);
                }
            }
        }
    }

    // Corona de llamas (fuego): el mismo shader del marco, más alto al ganar.
    property real tiempoVisual: 0
    NumberAnimation on tiempoVisual {
        from: 0; to: 100000; duration: 100000000
        loops: Animation.Infinite
        running: aura.visible && aura.animado && aura.tema === "fuego"
    }
    ShaderEffect {
        width: aura.ganando ? 220 : 180
        height: width
        anchors.centerIn: parent
        visible: aura.tema === "fuego"
        opacity: aura.ganando ? 1.0 : 0.75
        property real time: aura.tiempoVisual
        property real radio: (aura.radioAvatar + 1) / width
        fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/shaders/llama.frag.qsb"
    }

    // Esquirlas, arcos y brasas, por delante.
    Canvas {
        id: delante
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var cx = width / 2, cy = height / 2, r = aura.radioAvatar, k = aura.intensidad, t = aura.t;

            if (aura.tema === "fuego") {
                ctx.globalCompositeOperation = "lighter";
                for (var i = 0; i < aura.parts.length; i++) {
                    var p = aura.parts[i], v = 1 - p.edad / p.vida;
                    ctx.globalAlpha = v;
                    ctx.fillStyle = v > 0.5 ? "#ffe39a" : "#ff7a1a";
                    ctx.beginPath(); ctx.arc(p.x, p.y, p.tam, 0, Math.PI * 2); ctx.fill();
                }
                ctx.globalAlpha = 1;
            }

            if (aura.tema === "hielo") {
                // Esquirlas: rombos alargados que orbitan, cada uno a su radio y ritmo.
                var n = aura.ganando ? 10 : 6;
                for (var e = 0; e < n; e++) {
                    var vel = (0.25 + 0.2 * aura.h1(e)) * (e % 2 ? 1 : -1);
                    var a = t * vel + e / n * Math.PI * 2;
                    var rad = r + 14 + 14 * aura.h1(e * 3.1) + Math.sin(t * 0.8 + e) * 3;
                    var x = cx + Math.cos(a) * rad, y = cy + Math.sin(a) * rad;
                    var largo = 7 + 6 * aura.h1(e * 5.7), ancho = largo * 0.32;
                    ctx.save();
                    ctx.translate(x, y); ctx.rotate(a + Math.PI / 2 + Math.sin(t + e) * 0.4);
                    var g = ctx.createLinearGradient(-ancho, 0, ancho, 0);
                    g.addColorStop(0, "rgba(140,200,240,0.75)"); g.addColorStop(0.4, "rgba(250,253,255,0.95)"); g.addColorStop(1, "rgba(100,160,220,0.8)");
                    ctx.fillStyle = g;
                    ctx.beginPath(); ctx.moveTo(0, -largo); ctx.lineTo(ancho, 0); ctx.lineTo(0, largo); ctx.lineTo(-ancho, 0); ctx.closePath(); ctx.fill();
                    ctx.strokeStyle = "rgba(255,255,255,0.7)"; ctx.lineWidth = 0.6; ctx.stroke();
                    ctx.restore();
                    // Destello en la esquirla de vez en cuando.
                    var b = Math.pow(Math.max(0, Math.sin(t * 1.5 + e * 2.3)), 12);
                    if (b > 0.05) {
                        ctx.globalAlpha = b; ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1;
                        ctx.beginPath(); ctx.moveTo(x - 5, y); ctx.lineTo(x + 5, y); ctx.moveTo(x, y - 5); ctx.lineTo(x, y + 5); ctx.stroke();
                        ctx.globalAlpha = 1;
                    }
                }
            }

            if (aura.tema === "rayo") {
                // Arcos tipo bola de plasma: salen del borde del avatar hacia fuera,
                // cambian de forma cada 70 ms y se encienden y apagan al azar.
                var golpe = Math.floor(t * 14);
                var nArcos = aura.ganando ? 7 : 4;
                ctx.lineJoin = "round";
                for (var j = 0; j < nArcos; j++) {
                    if (aura.h1(golpe * 3.3 + j * 7.7) < 0.3) continue;
                    var a0 = aura.h1(golpe * 1.7 + j * 2.9) * Math.PI * 2;
                    var largoA = r * (0.35 + 0.45 * aura.h1(golpe + j * 5.1)) * (aura.ganando ? 1.3 : 1.0);
                    var pts = [{ x: cx + Math.cos(a0) * r, y: cy + Math.sin(a0) * r }];
                    var pasos = 7;
                    for (var s = 1; s <= pasos; s++) {
                        var f = s / pasos;
                        var desv = (aura.h1(golpe * 11 + j * 13 + s * 17) - 0.5) * 0.5;
                        var rr = r + largoA * f;
                        pts.push({ x: cx + Math.cos(a0 + desv * f) * rr, y: cy + Math.sin(a0 + desv * f) * rr });
                    }
                    ctx.beginPath(); ctx.moveTo(pts[0].x, pts[0].y);
                    for (var q = 1; q < pts.length; q++) ctx.lineTo(pts[q].x, pts[q].y);
                    ctx.globalAlpha = 0.45 * k + 0.2; ctx.strokeStyle = "rgb(50,130,255)"; ctx.lineWidth = 5; ctx.stroke();
                    ctx.globalAlpha = 1; ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1.3; ctx.stroke();
                    var fin = pts[pts.length - 1];
                    ctx.fillStyle = "#ffffff";
                    ctx.beginPath(); ctx.arc(fin.x, fin.y, 1.8, 0, Math.PI * 2); ctx.fill();
                }
                ctx.globalAlpha = 1;
            }
        }
    }
}
