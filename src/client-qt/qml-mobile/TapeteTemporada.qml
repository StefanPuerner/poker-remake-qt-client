// TapeteTemporada.qml (móvil) — la mesa de temporada: se pone encima de la que pinta
// Tapete.qml, con su misma forma. Tres capas:
//   1. material del paño y del canto (mesa_tema.frag), que se mueve muy despacio
//   2. dibujo fijo: líneas, palo del centro, remaches o taracea, y el puesto bordado de la
//      mesa de campeón
//   3. chispas o rayos sueltos por el canto, solo en la partida
//
// El "movimiento" repinta la capa 1 unas pocas veces por segundo y a resolución normal
// aunque la pantalla sea de alta densidad: es una superficie enorme y nadie la mira fija.
import QtQuick
import QtQuick.Window

Item {
    id: mesa
    property string temaPano: ""    ///< "" = se ve el paño de Tapete.qml
    property string temaCanto: ""
    property int puesto: 0          ///< 1-3: puesto bordado en el centro
    property bool animado: false
    property bool miniatura: false
    // Forma, igual que en Tapete.qml.
    property bool elipse: false
    property point centro: Qt.point(width / 2, height / 2)
    property size radios: Qt.size(width / 2, height / 2)
    property real grosorRiel: 0
    /// Dónde va el emblema o el bordado, y su alto.
    property point centroEmblema: Qt.point(width / 2, height / 2)
    property real altoEmblema: height * 0.36

    readonly property var _indice: ({ "fuego": 1, "hielo": 2, "rayo": 3 })
    readonly property int _pano: _indice[temaPano] || 0
    readonly property int _canto: _indice[temaCanto] || 0
    readonly property real semiX: elipse ? radios.width : width / 2 - grosorRiel
    readonly property real semiY: elipse ? radios.height : height / 2 - grosorRiel
    readonly property real cx: elipse ? centro.x : width / 2
    readonly property real cy: elipse ? centro.y : height / 2
    /// Escala de los grosores, la misma cuenta que en el shader.
    readonly property real g: Tema.escala * Math.max(0.22, Math.min(1, Math.min(semiX, semiY) / (90 * Tema.escala)))

    /// Puntos del borde del paño desplazados @p fuera px hacia fuera (negativo, hacia dentro),
    /// cada uno con su normal (nx, ny) y la distancia recorrida hasta él (l).
    function contorno(fuera) {
        var pts = [], i, a = semiX, b = semiY;
        if (elipse) {
            for (i = 0; i <= 240; i++) {
                var t = i / 240 * Math.PI * 2, x = a * Math.cos(t), y = b * Math.sin(t);
                var nx = x / (a * a), ny = y / (b * b), nl = Math.sqrt(nx * nx + ny * ny) || 1;
                pts.push({ x: cx + x + nx / nl * fuera, y: cy + y + ny / nl * fuera, nx: nx / nl, ny: ny / nl });
            }
        } else {
            var r = Math.min(a, b), s = Math.max(0, a - r);
            var arco = function (ox, desde) {
                for (var k = 0; k <= 60; k++) {
                    var v = desde + k / 60 * Math.PI, c = Math.cos(v), e = Math.sin(v);
                    pts.push({ x: cx + ox + c * (r + fuera), y: cy + e * (r + fuera), nx: c, ny: e });
                }
            };
            arco(s, -Math.PI / 2);
            arco(-s, Math.PI / 2);
            pts.push(pts[0]);
        }
        var l = 0;
        for (i = 0; i < pts.length; i++) {
            if (i > 0) l += Math.sqrt(Math.pow(pts[i].x - pts[i - 1].x, 2) + Math.pow(pts[i].y - pts[i - 1].y, 2));
            pts[i] = { x: pts[i].x, y: pts[i].y, nx: pts[i].nx, ny: pts[i].ny, l: l };
        }
        return pts;
    }
    /// Punto a distancia @p l del principio del contorno (interpolado: las rectas de la
    /// píldora solo tienen puntos en los extremos).
    function puntoEn(pts, l) {
        for (var i = 1; i < pts.length; i++) {
            if (pts[i].l < l) continue;
            var a = pts[i - 1], b = pts[i], f = (l - a.l) / Math.max(1e-6, b.l - a.l);
            return { x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f, nx: a.nx, ny: a.ny };
        }
        return pts[pts.length - 1];
    }
    /// Un punto del canto al azar que se vea (en la elipse, medio canto cae fuera).
    function puntoVisible(fuera) {
        var pts = contorno(fuera), total = pts[pts.length - 1].l, p = pts[0];
        for (var i = 0; i < 12; i++) {
            p = puntoEn(pts, Math.random() * total);
            if (p.x > 0 && p.x < width && p.y > 0 && p.y < height) return p;
        }
        return p;
    }

    // ── Material ─────────────────────────────────────────────────────────
    property real tiempo: 3
    Timer {
        interval: 90
        repeat: true
        running: mesa.animado && mesa.visible && (mesa._pano > 0 || mesa._canto > 0)
        onTriggered: mesa.tiempo += 0.09
    }
    Image {
        id: albedo
        visible: false
        width: 512
        height: 512
        sourceSize: Qt.size(512, 512)
        source: mesa._canto === 0 ? "" : "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/texturas/"
                + (mesa.temaCanto === "hielo" ? "hielo_ice001.jpg" : mesa.temaCanto === "rayo" ? "placa_diamante.jpg" : "oxido_variante_b.jpg")
    }
    Image {
        id: normales
        visible: false
        width: 512
        height: 512
        sourceSize: Qt.size(512, 512)
        source: mesa._canto < 2 ? "" : "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/texturas/"
                + (mesa.temaCanto === "hielo" ? "hielo_normal.jpg" : "placa_normal.jpg")
    }
    ShaderEffectSource {
        id: albedoRepetido
        sourceItem: albedo
        wrapMode: ShaderEffectSource.Repeat
        textureSize: Qt.size(512, 512)
        mipmap: true
        visible: false
        width: 0
        height: 0
    }
    ShaderEffectSource {
        id: normalesRepetidas
        sourceItem: normales
        wrapMode: ShaderEffectSource.Repeat
        textureSize: Qt.size(512, 512)
        mipmap: true
        visible: false
        width: 0
        height: 0
    }
    ShaderEffect {
        anchors.fill: parent
        visible: mesa._pano > 0 || mesa._canto > 0
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: {
            var k = mesa.miniatura ? Screen.devicePixelRatio : Math.min(Screen.devicePixelRatio, 1.25);
            return Qt.size(Math.max(1, Math.round(width * k)), Math.max(1, Math.round(height * k)));
        }
        property real u: Tema.escala
        property real elipse: mesa.elipse ? 1 : 0
        property real riel: mesa.grosorRiel
        property vector2d tam: Qt.vector2d(width, height)
        property vector2d centro: Qt.vector2d(mesa.centro.x, mesa.centro.y)
        property vector2d radios: Qt.vector2d(Math.max(1, mesa.radios.width), Math.max(1, mesa.radios.height))
        property real time: mesa.tiempo
        property real pano: mesa._pano
        property real canto: mesa._canto
        // En una mesa pequeña el dibujo de la chapa se achica con ella.
        property real escalaTextura: Math.max(60, Math.min(420 * Tema.escala, height * (mesa.temaCanto === "rayo" ? 0.9 : 1.6)))
        property variant albedo: albedoRepetido
        property variant normales: normalesRepetidas
        fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/shaders/mesa_tema.frag.qsb"
    }

    // ── Dibujo fijo ──────────────────────────────────────────────────────
    Canvas {
        id: dibujo
        anchors.fill: parent
        visible: mesa.temaPano !== "" || mesa.temaCanto !== ""
        readonly property string _clave: [mesa.temaPano, mesa.temaCanto, mesa.puesto, mesa.semiX, mesa.semiY, mesa.cx, mesa.cy,
                                          mesa.centroEmblema.x, mesa.centroEmblema.y, mesa.altoEmblema, Idioma.actual].join("|")
        on_ClaveChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function trazo(ctx, pts) {
            ctx.beginPath();
            for (var i = 0; i < pts.length; i++) if (i === 0) ctx.moveTo(pts[i].x, pts[i].y); else ctx.lineTo(pts[i].x, pts[i].y);
            ctx.closePath();
        }
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            if (mesa.temaPano !== "") lineasPano(ctx);
            if (mesa.temaCanto === "rayo") remaches(ctx);
            if (mesa.temaCanto === "origen") taracea(ctx);
            if (mesa.puesto > 0) bordado(ctx, mesa.centroEmblema.x, mesa.centroEmblema.y, mesa.altoEmblema / 2.75, mesa.puesto);
        }

        function lineasPano(ctx) {
            var g = mesa.g, linea = mesa.contorno(-14 * g), t = mesa.temaPano;
            if (t === "origen") {
                trazo(ctx, linea); ctx.strokeStyle = "rgba(0,0,0,0.30)"; ctx.lineWidth = 4 * g; ctx.stroke();
                trazo(ctx, linea); ctx.strokeStyle = "rgba(233,196,112,0.9)"; ctx.lineWidth = 1.5 * g; ctx.stroke();
                trazo(ctx, mesa.contorno(-20 * g)); ctx.strokeStyle = "rgba(233,196,112,0.45)"; ctx.lineWidth = 0.9 * g; ctx.stroke();
            } else if (t === "fuego") {
                trazo(ctx, linea); ctx.strokeStyle = "rgba(255,120,30,0.20)"; ctx.lineWidth = 6 * g; ctx.stroke();
                trazo(ctx, linea); ctx.strokeStyle = "rgba(230,170,80,0.75)"; ctx.lineWidth = 1.3 * g; ctx.stroke();
            } else if (t === "rayo") {
                trazo(ctx, linea); ctx.strokeStyle = "rgba(110,130,255,0.24)"; ctx.lineWidth = 5 * g; ctx.stroke();
                trazo(ctx, linea); ctx.strokeStyle = "rgba(226,190,110,0.8)"; ctx.lineWidth = 1.3 * g; ctx.stroke();
            } else {
                // Trazo discontinuo de plata con un copo cada tanto.
                var total = linea[linea.length - 1].l, n = Math.max(6, Math.round(total / (112 * g))), paso = total / n;
                ctx.strokeStyle = "rgba(225,240,255,0.55)"; ctx.lineWidth = 1.3 * g;
                for (var i = 0; i < n; i++) {
                    for (var k = 1; k < 5; k++) {
                        var a = mesa.puntoEn(linea, (i + (k + 0.12) / 5) * paso), m = mesa.puntoEn(linea, (i + (k + 0.45) / 5) * paso), b = mesa.puntoEn(linea, (i + (k + 0.78) / 5) * paso);
                        ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(m.x, m.y); ctx.lineTo(b.x, b.y); ctx.stroke();
                    }
                    var p = mesa.puntoEn(linea, (i + 0.55 / 5) * paso);
                    ctx.beginPath();
                    for (var r = 0; r < 6; r++) { ctx.moveTo(p.x, p.y); ctx.lineTo(p.x + Math.cos(r * Math.PI / 3) * 5 * g, p.y + Math.sin(r * Math.PI / 3) * 5 * g); }
                    ctx.stroke();
                }
            }
            if (mesa.puesto > 0 || t === "origen") return;
            // El palo del tema, grande y muy tenue, como marcado en el fieltro.
            Temporadas.trazarPalo(ctx, Temporadas.datos(t).palo, mesa.centroEmblema.x, mesa.centroEmblema.y, mesa.altoEmblema * 0.8);
            ctx.fillStyle = t === "fuego" ? "rgba(10,2,1,0.30)" : t === "hielo" ? "rgba(220,240,255,0.09)" : "rgba(150,165,255,0.09)";
            ctx.fill();
            ctx.lineJoin = "round"; ctx.lineWidth = 2 * g;
            ctx.strokeStyle = t === "fuego" ? "rgba(255,110,30,0.26)" : t === "hielo" ? "rgba(235,248,255,0.30)" : "rgba(170,185,255,0.32)";
            ctx.stroke();
        }

        /// Distancia del paño a la línea media del canto.
        function medio() { return mesa.elipse ? 21 * mesa.g : mesa.grosorRiel * 0.52; }

        function remaches(ctx) {
            var pts = mesa.contorno(medio()), total = pts[pts.length - 1].l, g = mesa.g;
            var n = Math.max(12, Math.round(total / (64 * g))), rr = 3.4 * g;
            for (var i = 0; i < n; i++) {
                var p = mesa.puntoEn(pts, i / n * total);
                if (p.x < -10 || p.x > width + 10 || p.y < -10 || p.y > height + 10) continue;
                var gr = ctx.createRadialGradient(p.x - rr * 0.35, p.y - rr * 0.35, 0, p.x, p.y, rr);
                gr.addColorStop(0, "#e8eef8"); gr.addColorStop(0.5, "#8a93a3"); gr.addColorStop(1, "#2a2f38");
                ctx.fillStyle = "rgba(0,0,0,0.45)";
                ctx.beginPath(); ctx.arc(p.x + g, p.y + 1.2 * g, rr, 0, Math.PI * 2); ctx.fill();
                ctx.fillStyle = gr;
                ctx.beginPath(); ctx.arc(p.x, p.y, rr, 0, Math.PI * 2); ctx.fill();
            }
        }

        // Temporada 0: listón de oro embutido en la madera y esmeraldas en rombo.
        function taracea(ctx) {
            var g = mesa.elipse ? 40 * mesa.g : mesa.grosorRiel, m = medio(), pts = mesa.contorno(m), total = pts[pts.length - 1].l;
            trazo(ctx, pts); ctx.strokeStyle = "rgba(0,0,0,0.55)"; ctx.lineWidth = g * 0.15; ctx.stroke();
            trazo(ctx, pts); ctx.strokeStyle = "#c08f3a"; ctx.lineWidth = g * 0.09; ctx.stroke();
            trazo(ctx, mesa.contorno(m + g * 0.02)); ctx.strokeStyle = "rgba(255,240,190,0.65)"; ctx.lineWidth = Math.max(0.6, g * 0.022); ctx.stroke();
            var n = Math.max(8, Math.round(total / (g * 4.2))), r = g * 0.25;
            for (var i = 0; i < n; i++) {
                var p = mesa.puntoEn(pts, i / n * total);
                ctx.save();
                ctx.translate(p.x, p.y); ctx.rotate(Math.atan2(p.ny, p.nx) + Math.PI / 2);
                ctx.beginPath(); ctx.moveTo(-r * 1.5, 0); ctx.lineTo(0, -r); ctx.lineTo(r * 1.5, 0); ctx.lineTo(0, r); ctx.closePath();
                var o = ctx.createLinearGradient(0, -r, 0, r);
                o.addColorStop(0, "#fbe3a2"); o.addColorStop(0.5, "#cf9d45"); o.addColorStop(1, "#7a5218");
                ctx.fillStyle = o; ctx.fill();
                ctx.strokeStyle = "rgba(40,22,4,0.85)"; ctx.lineWidth = Math.max(0.6, g * 0.03); ctx.stroke();
                ctx.beginPath(); ctx.moveTo(-r * 0.7, 0); ctx.lineTo(0, -r * 0.48); ctx.lineTo(r * 0.7, 0); ctx.lineTo(0, r * 0.48); ctx.closePath();
                ctx.fillStyle = "#125c3b"; ctx.fill();
                ctx.restore();
            }
        }

        // El puesto bordado: número, laurel y rótulo, en hilo de oro,
        // plata o bronce.
        function bordado(ctx, cx, cy, R, puesto) {
            var hilo = ["#d9b25a", "#cfd6e0", "#c4844f"][puesto - 1], oscuro = ["#7a5a1e", "#6c7480", "#6e4220"][puesto - 1];
            var num = String(puesto), fuente = "px '" + Tema.fuenteElegante + "'";
            ctx.save();
            ctx.globalAlpha = 0.92;
            ctx.font = "bold " + Math.round(R * 1.35) + fuente;
            ctx.textAlign = "center"; ctx.textBaseline = "middle";
            ctx.fillStyle = "rgba(0,0,0,0.35)"; ctx.fillText(num, cx + R * 0.03, cy + R * 0.04);
            ctx.fillStyle = hilo; ctx.fillText(num, cx, cy);
            for (var lado = -1; lado <= 1; lado += 2) {
                var punto = function (v) {      // v: 0 abajo en el centro, 1 arriba
                    var ang = Math.PI / 2 - lado * (0.22 + v * 2.05);
                    return { x: cx + Math.cos(ang) * R * 1.22, y: cy + Math.sin(ang) * R * 1.12, a: ang - lado * Math.PI / 2 };
                };
                ctx.strokeStyle = oscuro; ctx.lineWidth = Math.max(0.8, R * 0.035);
                ctx.beginPath();
                for (var p = 0; p <= 20; p++) { var q = punto(p / 20 * 0.96); if (p === 0) ctx.moveTo(q.x, q.y); else ctx.lineTo(q.x, q.y); }
                ctx.stroke();
                for (var i = 0; i < 9; i++) {
                    var v = 0.08 + i / 8 * 0.9, base = punto(v), largo = R * (0.40 - 0.14 * v);
                    for (var cara = -1; cara <= 1; cara += 2) {
                        if (i === 8 && cara === 1) continue;       // la punta lleva una sola hoja
                        ctx.save();
                        ctx.translate(base.x, base.y);
                        ctx.rotate(base.a + (i === 8 ? 0 : cara * 0.62));
                        ctx.beginPath(); ctx.moveTo(0, 0);
                        ctx.quadraticCurveTo(largo * 0.45, -largo * 0.30, largo, 0);
                        ctx.quadraticCurveTo(largo * 0.45, largo * 0.30, 0, 0);
                        ctx.fillStyle = hilo; ctx.fill();
                        ctx.strokeStyle = oscuro; ctx.lineWidth = Math.max(0.5, R * 0.014); ctx.stroke();
                        ctx.beginPath(); ctx.moveTo(largo * 0.1, 0); ctx.lineTo(largo * 0.85, 0); ctx.stroke();
                        ctx.restore();
                    }
                }
            }
            if (!mesa.miniatura) {
                var rotulo = Idioma.t("bordado_puesto_" + puesto);
                ctx.font = "bold " + Math.round(R * 0.32) + fuente;
                ctx.fillStyle = "rgba(0,0,0,0.35)"; ctx.fillText(rotulo, cx + 1, cy + R * 1.45 + 1.5);
                ctx.fillStyle = hilo; ctx.fillText(rotulo, cx, cy + R * 1.45);
            }
            ctx.restore();
        }
    }

    // ── Vida del canto ───────────────────────────────────────────────────
    // Fuego: chispas que saltan de la madera. Rectángulos animados, no un lienzo del
    // tamaño de la mesa repintado treinta veces por segundo.
    Repeater {
        model: mesa.animado && mesa.temaCanto === "fuego" ? 7 : 0
        delegate: Rectangle {
            id: chispa
            required property int index
            width: 2.6 * mesa.g
            height: width
            radius: width / 2
            color: "#ffd27a"
            opacity: 0
            property real dx: 0
            property real dy: 0
            property real x0: 0
            property real y0: 0
            property real paso: 0
            x: x0 + dx * paso
            y: y0 + dy * paso
            Rectangle { anchors.centerIn: parent; width: parent.width * 3.4; height: width; radius: width / 2; color: "#ff6a1a"; opacity: 0.28 }
            SequentialAnimation {
                running: mesa.visible
                loops: Animation.Infinite
                PauseAnimation { duration: 250 + chispa.index * 170 }
                ScriptAction {
                    script: {
                        var p = mesa.puntoVisible(dibujo.medio() * (0.5 + Math.random()));
                        var a = Math.random() * Math.PI * 2;
                        chispa.x0 = p.x; chispa.y0 = p.y;
                        chispa.dx = Math.cos(a) * 20 * mesa.g; chispa.dy = Math.sin(a) * 20 * mesa.g - 8 * mesa.g;
                    }
                }
                ParallelAnimation {
                    NumberAnimation { target: chispa; property: "paso"; from: 0; to: 1; duration: 800; easing.type: Easing.OutQuad }
                    SequentialAnimation {
                        NumberAnimation { target: chispa; property: "opacity"; from: 0; to: 1; duration: 120 }
                        NumberAnimation { target: chispa; property: "opacity"; to: 0; duration: 680 }
                    }
                }
            }
        }
    }
    // Rayo: un arco corto que salta por la chapa cada segundo y pico, en un lienzo pequeño
    // que se mueve al sitio donde toca.
    Repeater {
        model: mesa.animado && mesa.temaCanto === "rayo" ? 2 : 0
        delegate: Canvas {
            id: arco
            required property int index
            property int golpe: 0
            width: 150 * mesa.g
            height: width
            opacity: 0
            function saltar() {
                var p = mesa.puntoVisible(dibujo.medio());
                x = p.x - width / 2; y = p.y - height / 2;
                rotation = Math.atan2(p.ny, p.nx) * 180 / Math.PI + 90;
                requestPaint();
                apagar.restart();
            }
            onPaint: {
                var ctx = getContext("2d"), w = width, pts = [{ x: w * 0.12, y: w * 0.5 }, { x: w * 0.88, y: w * 0.5 }], amp = w * 0.16;
                ctx.reset();
                for (var nivel = 0; nivel < 4; nivel++, amp *= 0.55) {
                    var nuevos = [pts[0]];
                    for (var i = 1; i < pts.length; i++) {
                        var a = pts[i - 1], b = pts[i];
                        nuevos.push({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 + (Math.random() - 0.5) * 2 * amp }, b);
                    }
                    pts = nuevos;
                }
                ctx.lineJoin = "round";
                ctx.beginPath(); ctx.moveTo(pts[0].x, pts[0].y);
                for (var k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y);
                ctx.strokeStyle = "rgba(40,120,255,0.45)"; ctx.lineWidth = 8 * mesa.g; ctx.stroke();
                ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 1.9 * mesa.g; ctx.stroke();
                ctx.fillStyle = "#ffffff";
                ctx.beginPath(); ctx.arc(pts[0].x, pts[0].y, 2.2 * mesa.g, 0, Math.PI * 2); ctx.fill();
                ctx.beginPath(); ctx.arc(w * 0.88, w * 0.5, 2.2 * mesa.g, 0, Math.PI * 2); ctx.fill();
            }
            SequentialAnimation {
                id: apagar
                NumberAnimation { target: arco; property: "opacity"; to: 1; duration: 40 }
                NumberAnimation { target: arco; property: "opacity"; to: 0.35; duration: 90 }
                NumberAnimation { target: arco; property: "opacity"; to: 0.9; duration: 50 }
                NumberAnimation { target: arco; property: "opacity"; to: 0; duration: 260 }
            }
            Timer {
                interval: 1100 + arco.index * 700
                repeat: true
                running: mesa.visible
                onTriggered: arco.saltar()
            }
        }
    }
}
