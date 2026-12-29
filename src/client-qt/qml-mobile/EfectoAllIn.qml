// EfectoAllIn.qml (móvil) — lo que pasa en la mesa cuando alguien con el efecto equipado va
// all-in, y otra vez, algo más fuerte, si gana esa mano. Dos segundos escasos, sale de su
// asiento y luego desaparece: fuera de ese rato no existe ni el lienzo ni el reloj.
//   fuego : onda de calor, llamas por todo el canto y una explosión de brasas
//   hielo : la escarcha se extiende por el paño, se congela con un destello y estalla
//   rayo  : un rayo cae sobre el asiento, fogonazo en la mesa y chispas que crepitan
// Es transparente: va encima de un Tapete con la misma forma.
import QtQuick
import QtQuick.Window

Item {
    id: allin
    property bool elipse: false
    property point centro: Qt.point(width / 2, height / 2)
    property size radios: Qt.size(width / 2, height / 2)
    property real grosorRiel: 0

    property string tema: ""
    property point origen: Qt.point(width / 2, height)
    property string motivo: "allin"
    readonly property real duracion: 1.8
    property real t: 0
    property real _ultimo: 0
    property int semilla: 1
    property bool activo: false
    /// Un instante fijo en vez del efecto en marcha, para las miniaturas.
    property bool congelado: false
    Component.onCompleted: if (congelado) { semilla = 7; t = duracion * 0.42; activo = true; }
    readonly property real fase: Math.min(1, t / duracion)
    readonly property real fuerza: motivo === "gana" ? 1.3 : 1.0
    /// En pantallas densas el lienzo va a la mitad de puntos: son luces en movimiento.
    readonly property int _factor: Screen.devicePixelRatio >= 1.9 ? 2 : 1

    /// @p x, @p y en coordenadas de este Item: de dónde sale. @p porque: "allin" | "gana".
    function disparar(nuevoTema, x, y, porque) {
        tema = nuevoTema;
        origen = Qt.point(x, y);
        motivo = porque || "allin";
        semilla = Math.floor(Math.random() * 10000);
        t = 0;
        _ultimo = Date.now();
        activo = true;
    }

    // Contornos en las unidades del dibujo: k0 px del lienzo por unidad.
    function _pildora(ctx, m, k) {
        var x = m / k, y = m / k, w = width / k - 2 * x, h = height / k - 2 * y, r = h / 2;
        ctx.beginPath();
        ctx.moveTo(x + r, y); ctx.lineTo(x + w - r, y);
        ctx.arc(x + w - r, y + r, r, -Math.PI / 2, Math.PI / 2);
        ctx.lineTo(x + r, y + h);
        ctx.arc(x + r, y + r, r, Math.PI / 2, Math.PI * 1.5);
        ctx.closePath();
    }
    function caminoMesa(ctx, k0) {
        var k = k0 * _factor;
        if (elipse) { ctx.beginPath(); ctx.rect(0, 0, width / k, height / k); }
        else _pildora(ctx, 0, k);
    }
    function caminoPano(ctx, k0) {
        var k = k0 * _factor;
        if (!elipse) { _pildora(ctx, grosorRiel, k); return; }
        ctx.beginPath();
        for (var i = 0; i <= 90; i++) {
            var a = i / 90 * Math.PI * 2, x = (centro.x + radios.width * Math.cos(a)) / k, y = (centro.y + radios.height * Math.sin(a)) / k;
            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
        }
        ctx.closePath();
    }
    // Fogonazo: luz que sale del asiento, recortada a la mesa.
    function destello(ctx, k0, w, h, sx, sy, rgb, alfa) {
        ctx.save();
        caminoMesa(ctx, k0);
        ctx.clip();
        var gd = ctx.createRadialGradient(sx, sy, 0, sx, sy, w * 0.75);
        gd.addColorStop(0, "rgba(" + rgb + "," + alfa + ")");
        gd.addColorStop(1, "rgba(" + rgb + "," + (alfa * 0.25) + ")");
        ctx.fillStyle = gd;
        ctx.fillRect(0, 0, w, h);
        ctx.restore();
    }

    Timer {
        interval: 33
        repeat: true
        running: allin.activo && allin.visible && !allin.congelado
        onTriggered: {
            var ahora = Date.now();
            allin.t += Math.min((ahora - allin._ultimo) / 1000, 0.08);
            allin._ultimo = ahora;
            if (allin.t >= allin.duracion) allin.activo = false;
        }
    }
    // Si se deja de ver a medias (cambio de pantalla), no se queda congelado para luego.
    onVisibleChanged: if (!visible && !congelado) activo = false

    // Llamas por todo el canto.
    ShaderEffect {
        anchors.fill: parent
        visible: allin.tema === "fuego" && allin.activo
        property real time: allin.t
        property real azar: allin.semilla % 500
        property vector2d size: Qt.vector2d(width, height)
        property vector2d centro: Qt.vector2d(allin.centro.x, allin.centro.y)
        property vector2d radios: Qt.vector2d(Math.max(1, allin.radios.width), Math.max(1, allin.radios.height))
        property real elipse: allin.elipse ? 1 : 0
        property real riel: allin.grosorRiel
        property real k: width / 600
        property real env: Math.sin(Math.PI * Math.min(1, allin.fase * 1.15)) * Math.min(1.15, allin.fuerza)
        fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/shaders/allin_fuego.frag.qsb"
    }

    function h1(n) { var x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); }

    Canvas {
        id: efecto
        visible: allin.activo
        width: allin.width / allin._factor
        height: allin.height / allin._factor
        scale: allin._factor
        transformOrigin: Item.TopLeft
        readonly property real _t: allin.t
        on_TChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            if (!allin.activo) return;
            // Se dibuja como si la mesa midiera 600 de ancho, y se amplía a la de verdad.
            var k0 = width / 600;
            ctx.scale(k0, k0);
            var p = allin.fase, w = 600, h = height / k0, g = 26, s = allin.semilla;
            var sx = allin.origen.x / allin._factor / k0, sy = allin.origen.y / allin._factor / k0;
            var dirA = Math.atan2(h * 0.45 - sy, w / 2 - sx);
            var fz = allin.fuerza;
            var env = Math.sin(Math.PI * Math.min(1, p * 1.15));     // sube y baja
            var h1 = allin.h1;

            if (allin.tema === "fuego") {
                ctx.globalCompositeOperation = "lighter";
                // Onda de calor desde el asiento.
                var ro = p * w * 0.55;
                ctx.strokeStyle = "rgba(255,120,30," + (0.6 * (1 - p)) + ")";
                ctx.lineWidth = 10 * (1 - p) + 2;
                ctx.save(); allin.caminoMesa(ctx, k0); ctx.clip();
                ctx.beginPath(); ctx.arc(sx, sy, ro, 0, Math.PI * 2); ctx.stroke();
                ctx.restore();
                // Resplandor de calor a lo largo de todo el riel.
                allin.caminoPano(ctx, k0);
                ctx.strokeStyle = "rgba(255,90,20," + (0.35 * env) + ")";
                ctx.lineWidth = g * 1.2; ctx.stroke();
                // Las llamas del riel las pinta el shader de debajo (allin_fuego.frag).
                // Explosión de brasas desde el asiento.
                for (var b = 0; b < 50 * fz; b++) {
                    var a = dirA + (h1(b * 3.1 + s) - 0.5) * Math.PI * 0.95;
                    var v = 120 + 260 * h1(b * 7.7 + s);
                    var tt = p * allin.duracion;
                    var frena = tt * (1 - 0.3 * tt);
                    var bx = sx + Math.cos(a) * v * frena, by = sy + Math.sin(a) * v * frena;
                    var vida = 1 - p;
                    ctx.fillStyle = "rgba(255," + Math.round(160 + 80 * h1(b)) + ",80," + vida + ")";
                    ctx.beginPath(); ctx.arc(bx, by, 1.5 + 1.5 * h1(b * 2.2), 0, Math.PI * 2); ctx.fill();
                }
                // Fogonazo inicial.
                if (p < 0.15) allin.destello(ctx, k0, w, h, sx, sy, "255,120,40", 0.3 * fz * (1 - p / 0.15));
            }

            if (allin.tema === "hielo") {
                if (p < 0.6) {
                    // La escarcha avanza desde el asiento con un frente orgánico (varios
                    // armónicos suaves) y, dentro, helechos de hielo cortos repartidos.
                    var rad = (p / 0.6) * w * 0.75;
                    function frente(ang) {
                        return rad * (0.84 + 0.08 * Math.sin(ang * 7 + s) + 0.05 * Math.sin(ang * 13 + s * 2)
                                      + 0.03 * Math.sin(ang * 29 + s * 3));
                    }
                    ctx.save();
                    allin.caminoPano(ctx, k0);
                    ctx.clip();
                    ctx.beginPath();
                    for (var k = 0; k <= 120; k++) {
                        var ang = k / 120 * Math.PI * 2;
                        var rr = frente(ang);
                        var x = sx + Math.cos(ang) * rr, y = sy + Math.sin(ang) * rr;
                        if (k === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                    ctx.closePath();
                    var gf = ctx.createRadialGradient(sx, sy, 0, sx, sy, Math.max(1, rad));
                    gf.addColorStop(0, "rgba(225,245,255,0.16)");
                    gf.addColorStop(0.8, "rgba(225,245,255,0.3)");
                    gf.addColorStop(1, "rgba(240,250,255,0.55)");
                    ctx.fillStyle = gf;
                    ctx.fill();
                    ctx.strokeStyle = "rgba(255,255,255,0.25)"; ctx.lineWidth = 7; ctx.stroke();
                    ctx.strokeStyle = "rgba(255,255,255,0.85)"; ctx.lineWidth = 1.6; ctx.stroke();
                    // Helechos de hielo: tallo corto hacia fuera y barbas a los lados.
                    ctx.strokeStyle = "rgba(255,255,255,0.7)"; ctx.lineWidth = 0.9;
                    for (var c = 0; c < 46; c++) {
                        var ac = dirA + (h1(c * 4.4 + s) - 0.5) * Math.PI * 1.7;
                        var dc = frente(ac) * (0.15 + 0.8 * h1(c * 9.1 + s));
                        var bx0 = sx + Math.cos(ac) * dc, by0 = sy + Math.sin(ac) * dc;
                        var dir = ac + (h1(c * 2.2 + s) - 0.5) * 0.9;
                        var lt = 10 + 18 * h1(c * 6.6 + s);
                        var ex = bx0 + Math.cos(dir) * lt, ey = by0 + Math.sin(dir) * lt;
                        ctx.beginPath(); ctx.moveTo(bx0, by0); ctx.lineTo(ex, ey); ctx.stroke();
                        for (var b2 = 1; b2 <= 4; b2++) {
                            var fx = bx0 + (ex - bx0) * b2 / 5, fy = by0 + (ey - by0) * b2 / 5;
                            var lb = lt * 0.28 * (1 - b2 / 6);
                            ctx.beginPath();
                            ctx.moveTo(fx, fy); ctx.lineTo(fx + Math.cos(dir + 0.8) * lb, fy + Math.sin(dir + 0.8) * lb);
                            ctx.moveTo(fx, fy); ctx.lineTo(fx + Math.cos(dir - 0.8) * lb, fy + Math.sin(dir - 0.8) * lb);
                            ctx.stroke();
                        }
                    }
                    ctx.restore();
                } else {
                    // Destello de congelación y estallido en esquirlas.
                    var q = (p - 0.6) / 0.4;
                    if (q < 0.2) allin.destello(ctx, k0, w, h, sx, sy, "230,248,255", 0.35 * fz * (1 - q / 0.2));
                    for (var e = 0; e < 40; e++) {
                        var ae = dirA + (h1(e * 2.7 + s) - 0.5) * Math.PI * 1.6;
                        var d0 = w * 0.6 * h1(e * 5.3 + s);
                        var ve = 80 + 200 * h1(e * 8.8 + s);
                        var px = sx + Math.cos(ae) * (d0 + ve * q), py = sy + Math.sin(ae) * (d0 + ve * q);
                        var tam = 3 + 5 * h1(e * 1.9 + s);
                        ctx.save();
                        ctx.translate(px, py); ctx.rotate(ae + q * 6 * (h1(e) - 0.5));
                        ctx.globalAlpha = 1 - q;
                        ctx.fillStyle = "rgba(235,248,255,0.9)";
                        ctx.beginPath(); ctx.moveTo(0, -tam); ctx.lineTo(tam * 0.4, 0); ctx.lineTo(0, tam); ctx.lineTo(-tam * 0.4, 0); ctx.closePath(); ctx.fill();
                        ctx.restore();
                    }
                    ctx.globalAlpha = 1;
                }
            }

            if (allin.tema === "rayo") {
                // Fogonazo en toda la mesa.
                if (p < 0.12)
                    allin.destello(ctx, k0, w, h, sx, sy, "220,235,255", 0.5 * fz * (1 - p / 0.12));
                // Marca quemada en el asiento.
                var gq = ctx.createRadialGradient(sx, sy, 0, sx, sy, 40);
                gq.addColorStop(0, "rgba(0,0,0," + (0.5 * (1 - p)) + ")");
                gq.addColorStop(1, "rgba(0,0,0,0)");
                ctx.fillStyle = gq; ctx.fillRect(sx - 40, sy - 40, 80, 80);
                // El rayo principal: del borde de arriba al asiento, con ramas. Parpadea.
                if (p < 0.4 && h1(Math.floor(allin.t * 30) + s) > 0.2) {
                    var x0 = sx + (h1(s) - 0.5) * w * 0.3, pts = [{ x: x0, y: -10 }, { x: sx, y: sy }];
                    var semG = s + Math.floor(allin.t * 20);
                    for (var nivel = 0; nivel < 6; nivel++) {
                        var nuevo = [];
                        for (var m = 0; m < pts.length - 1; m++) {
                            var A = pts[m], B = pts[m + 1];
                            var dx = B.x - A.x, dy = B.y - A.y, l = Math.sqrt(dx * dx + dy * dy) || 1;
                            var off = (h1(semG * 7 + nivel * 31 + m * 3) - 0.5) * l * 0.35;
                            nuevo.push(A, { x: (A.x + B.x) / 2 - dy / l * off, y: (A.y + B.y) / 2 + dx / l * off });
                        }
                        nuevo.push(pts[pts.length - 1]);
                        pts = nuevo;
                    }
                    function trazo(lista, ancho) {
                        ctx.beginPath(); ctx.moveTo(lista[0].x, lista[0].y);
                        for (var z = 1; z < lista.length; z++) ctx.lineTo(lista[z].x, lista[z].y);
                        ctx.globalAlpha = 0.5; ctx.strokeStyle = "rgb(60,140,255)"; ctx.lineWidth = ancho * 4; ctx.stroke();
                        ctx.globalAlpha = 1; ctx.strokeStyle = "#ffffff"; ctx.lineWidth = ancho; ctx.stroke();
                    }
                    ctx.lineJoin = "round";
                    trazo(pts, 2.6);
                    // Ramas: desde puntos del rayo, hacia un lado, más finas.
                    for (var r2 = 0; r2 < 4; r2++) {
                        var ib = Math.floor(pts.length * (0.2 + 0.6 * h1(r2 * 5 + s)));
                        var o = pts[ib], ar = Math.PI / 2 + (h1(r2 * 9 + s) - 0.5) * 2.2, lr = 40 + 60 * h1(r2 * 3 + s);
                        var rama = [o];
                        for (var u = 1; u <= 6; u++)
                            rama.push({ x: o.x + Math.cos(ar) * lr * u / 6 + (h1(semG + u * 13 + r2) - 0.5) * 14,
                                        y: o.y + Math.sin(ar) * lr * u / 6 + (h1(semG + u * 17 + r2) - 0.5) * 14 });
                        trazo(rama, 1.1);
                    }
                }
                // Chispas crepitando alrededor del impacto.
                var golpe = Math.floor(allin.t * 14);
                for (var cc = 0; cc < 5; cc++) {
                    if (h1(golpe * 3 + cc * 7) < 0.4) continue;
                    var ac2 = h1(golpe * 5 + cc * 11) * Math.PI * 2, lc2 = 15 + 30 * h1(golpe + cc);
                    ctx.globalAlpha = 1 - p;
                    ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1.2;
                    ctx.beginPath(); ctx.moveTo(sx, sy);
                    ctx.lineTo(sx + Math.cos(ac2) * lc2 * 0.5 + 5, sy + Math.sin(ac2) * lc2 * 0.5 - 4);
                    ctx.lineTo(sx + Math.cos(ac2) * lc2, sy + Math.sin(ac2) * lc2);
                    ctx.stroke();
                }
                ctx.globalAlpha = 1;
            }
        }
    }
}
