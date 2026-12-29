// ReversoFuente.qml — de aquí salen las imágenes de los reversos (--hornear, ver Hornear.qml).
// Reverso de carta de temporada. Una pieza de textura real
// con relieve (mapa de normales), un efecto pasivo suave por tema y un marco
// interior dorado, igual que el dorso del juego. Lo pasivo primero: un reverso se
// ve muchas veces, así que el efecto es lento y casi no se nota.
//
//   fuego : carbón con grietas que laten despacio (shader del riel de fuego)
//   hielo : hielo con relieve y un destello que cruza la carta cada pocos segundos
//   rayo  : acero con relieve y, de vez en cuando, un arco fino sobre la carta
import QtQuick
import QtQuick.Effects

Item {
    id: reverso
    property string tema: "fuego"
    width: 120
    height: 170

    property real tiempo: 0
    NumberAnimation on tiempo {
        from: 0; to: 100000; duration: 100000000
        loops: Animation.Infinite
        running: reverso.visible
    }

    Image {
        id: mascara
        anchors.fill: parent
        source: "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/mascara_carta.png"
        visible: false
    }

    ShaderEffectSource {
        id: fuenteAlbedo
        sourceItem: albedo
        hideSource: true
        live: true
    }
    ShaderEffectSource {
        id: fuenteNormal
        sourceItem: normal
        hideSource: true
        live: true
    }

    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mascara
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        // Material de cada tema (la carta es textura real, no color plano).
        Image {
            id: albedo
            anchors.fill: parent
            visible: true
            source: reverso.tema === "hielo"
                    ? "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/texturas/hielo_ice001.jpg"
                    : reverso.tema === "rayo"
                      ? "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/texturas/placa_diamante.jpg"
                      : "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/texturas/oxido_variante_b.jpg"
            fillMode: Image.PreserveAspectCrop
            mipmap: true
            layer.enabled: reverso.tema === "rayo"
            layer.effect: MultiEffect {
                saturation: -1.0
                brightness: -0.12
                contrast: 0.15
                colorization: 0.35
                colorizationColor: "#5f6e84"
            }
        }
        Image {
            id: normal
            anchors.fill: parent
            visible: reverso.tema !== "fuego"
            source: reverso.tema === "hielo"
                    ? "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/texturas/hielo_normal.jpg"
                    : "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/texturas/placa_normal.jpg"
            fillMode: Image.PreserveAspectCrop
            mipmap: true
        }

        // Fuego: carbón con grietas (shader del riel).
        ShaderEffect {
            anchors.fill: parent
            visible: reverso.tema === "fuego"
            property variant src: fuenteAlbedo
            property real time: reverso.tiempo
            property vector2d size: Qt.vector2d(reverso.width, reverso.height)
            property real grosor: 6
            fragmentShader: "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/shaders/riel_fuego.frag.qsb"
        }

        // Hielo y rayo: relieve con normal y bisel.
        ShaderEffect {
            anchors.fill: parent
            visible: reverso.tema === "hielo" || reverso.tema === "rayo"
            property variant albedo: fuenteAlbedo
            property variant normalMap: fuenteNormal
            property real time: reverso.tiempo
            property vector2d size: Qt.vector2d(reverso.width, reverso.height)
            property real grosor: 6
            property real metal: reverso.tema === "rayo" ? 1.0 : 0.0
            property real radio: 11
            property vector3d tinte: reverso.tema === "rayo" ? Qt.vector3d(0.85, 0.88, 0.95) : Qt.vector3d(0.87, 0.96, 1.0)
            fragmentShader: "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/shaders/riel_relieve.frag.qsb"
        }

        // Viñeta: hunde los bordes para que el escudo y el filete destaquen.
        Canvas {
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d"); ctx.reset();
                var g = ctx.createRadialGradient(width / 2, height / 2, width * 0.25, width / 2, height / 2, height * 0.62);
                g.addColorStop(0, "rgba(0,0,0,0)"); g.addColorStop(1, reverso.tema === "hielo" ? "rgba(4,24,50,0.62)" : "rgba(0,0,0,0.6)");
                ctx.fillStyle = g; ctx.fillRect(0, 0, width, height);
            }
            Connections { target: reverso; function onTemaChanged() { parent.requestPaint(); } }
        }

        // Destello de hielo: una banda que cruza la carta cada ~5 s.
        Canvas {
            id: destello
            anchors.fill: parent
            visible: false
            property real ciclo: 8
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var fase = (reverso.tiempo % ciclo) / ciclo;
                if (fase > 0.4) return;
                // Aparece, cruza y se desvanece con una curva suave (seno), sin corte.
                var t = fase / 0.4;
                var envolvente = Math.sin(Math.PI * t);
                envolvente = envolvente * envolvente * (3 - 2 * envolvente);
                var x = -width * 0.3 + t * width * 1.6;
                var g = ctx.createLinearGradient(x - 40, 0, x + 40, height);
                g.addColorStop(0, "rgba(255,255,255,0)");
                g.addColorStop(0.5, "rgba(255,255,255,0.22)");
                g.addColorStop(1, "rgba(255,255,255,0)");
                ctx.globalAlpha = envolvente;
                ctx.fillStyle = g;
                ctx.fillRect(0, 0, width, height);
                ctx.globalAlpha = 1;
            }
        }
        Timer {
            interval: 50
            repeat: true
            running: destello.visible
            onTriggered: destello.requestPaint()
        }

        // Rayo: rayitos sutiles que saltan por la chapa, como en el riel de la mesa.
        Canvas {
            id: arco
            anchors.fill: parent
            visible: false
            property real ciclo: 1.7
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var fase = (reverso.tiempo % ciclo) / ciclo;
                if (fase > 0.14) return;
                var seed = Math.floor(reverso.tiempo / ciclo);
                // Cada ciclo, un rayito corto en un punto distinto de la carta.
                var x0 = width * (0.1 + 0.6 * ((seed * 0.618) % 1));
                var y0 = height * (0.15 + 0.7 * ((seed * 0.377) % 1));
                var largo = width * (0.18 + 0.12 * ((seed * 0.73) % 1));
                var pts = [];
                for (var i = 0; i <= 6; i++) {
                    var j = Math.sin(seed * 12.9 + i * 3.7) * 4;
                    pts.push({ x: x0 + largo * i / 6, y: y0 + j });
                }
                ctx.lineJoin = "round";
                ctx.beginPath();
                ctx.moveTo(pts[0].x, pts[0].y);
                for (var k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y);
                ctx.globalAlpha = 0.35 * (1 - fase / 0.14);
                ctx.strokeStyle = "rgb(40, 120, 255)";
                ctx.lineWidth = 3;
                ctx.stroke();
                ctx.globalAlpha = 0.9 * (1 - fase / 0.14);
                ctx.strokeStyle = "#ffffff";
                ctx.lineWidth = 1;
                ctx.stroke();
                ctx.globalAlpha = 1;
            }
        }
        Timer {
            interval: 50
            repeat: true
            running: arco.visible
            onTriggered: arco.requestPaint()
        }
    }

    // Doble filete dorado y escudo central, como el dorso del juego: medallón oscuro
    // con aro de oro doble, rombos en los cuatro puntos y el emblema del tema en oro.
    Canvas {
        id: escudo
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections { target: reverso; function onTemaChanged() { escudo.requestPaint(); } }

        function oro(ctx, y0, y1) {
            var g = ctx.createLinearGradient(0, y0, 0, y1);
            g.addColorStop(0, "#fff0bf"); g.addColorStop(0.38, "#e0b559"); g.addColorStop(0.62, "#a97925"); g.addColorStop(1, "#f0cf83");
            return g;
        }
        function emblema(ctx, tema, r) {
            var i, a;
            if (tema === "fuego") {
                ctx.beginPath();
                ctx.moveTo(0, -r);
                ctx.bezierCurveTo(r * 0.10, -r * 0.45, r * 0.78, -r * 0.18, r * 0.66, r * 0.42);
                ctx.bezierCurveTo(r * 0.58, r * 0.86, r * 0.22, r, 0, r);
                ctx.bezierCurveTo(-r * 0.40, r, -r * 0.72, r * 0.72, -r * 0.66, r * 0.22);
                ctx.bezierCurveTo(-r * 0.62, -r * 0.08, -r * 0.44, -r * 0.22, -r * 0.40, -r * 0.48);
                ctx.bezierCurveTo(-r * 0.22, -r * 0.34, -r * 0.16, -r * 0.18, -r * 0.14, -r * 0.02);
                ctx.bezierCurveTo(r * 0.06, -r * 0.30, r * 0.06, -r * 0.66, 0, -r);
                ctx.closePath(); ctx.fill();
                ctx.globalCompositeOperation = "destination-out";      // corazón de la llama, calado
                ctx.beginPath();
                ctx.moveTo(r * 0.06, r * 0.10);
                ctx.bezierCurveTo(r * 0.34, r * 0.34, r * 0.34, r * 0.80, 0, r * 0.80);
                ctx.bezierCurveTo(-r * 0.34, r * 0.80, -r * 0.30, r * 0.42, r * 0.06, r * 0.10);
                ctx.closePath(); ctx.fill();
                ctx.globalCompositeOperation = "source-over";
            } else if (tema === "hielo") {
                ctx.lineCap = "round";
                for (i = 0; i < 6; i++) {
                    ctx.save(); ctx.rotate(i * Math.PI / 3);
                    ctx.lineWidth = r * 0.13;
                    ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, -r);
                    ctx.moveTo(-r * 0.26, -r * 0.88); ctx.lineTo(0, -r * 0.62); ctx.lineTo(r * 0.26, -r * 0.88);
                    ctx.moveTo(-r * 0.20, -r * 0.54); ctx.lineTo(0, -r * 0.34); ctx.lineTo(r * 0.20, -r * 0.54);
                    ctx.stroke(); ctx.restore();
                }
            } else {
                var p = [[0.18, -1], [-0.52, 0.12], [-0.06, 0.12], [-0.26, 1], [0.54, -0.22], [0.08, -0.22], [0.46, -1]];
                ctx.beginPath();
                for (i = 0; i < p.length; i++) { if (i === 0) ctx.moveTo(p[i][0] * r, p[i][1] * r); else ctx.lineTo(p[i][0] * r, p[i][1] * r); }
                ctx.closePath(); ctx.fill();
            }
        }
        function filete(ctx, m, rad, grueso) {
            ctx.beginPath(); ctx.roundedRect(m, m, width - 2 * m, height - 2 * m, rad, rad);
            ctx.lineWidth = grueso; ctx.stroke();
        }
        onPaint: {
            var ctx = getContext("2d"); ctx.reset();
            var u = width / 120, cx = width / 2, cy = height / 2, R = 27 * u;
            ctx.strokeStyle = "rgba(0,0,0,0.45)"; ctx.save(); ctx.translate(0, 0.8 * u); filete(ctx, 7 * u, 7 * u, 1.8 * u); ctx.restore();
            ctx.strokeStyle = oro(ctx, 0, height);
            filete(ctx, 7 * u, 7 * u, 1.6 * u);
            filete(ctx, 10.5 * u, 4.5 * u, 0.7 * u);
            // Medallón
            ctx.fillStyle = "rgba(0,0,0,0.45)";
            ctx.beginPath(); ctx.arc(cx, cy + 1.5 * u, R + 1.5 * u, 0, Math.PI * 2); ctx.fill();
            var f = ctx.createRadialGradient(cx - R * 0.3, cy - R * 0.4, 0, cx, cy, R);
            f.addColorStop(0, reverso.tema === "hielo" ? "#17466f" : reverso.tema === "rayo" ? "#2b2460" : "#5c1a0c");
            f.addColorStop(1, reverso.tema === "hielo" ? "#051a30" : reverso.tema === "rayo" ? "#0a0820" : "#160403");
            ctx.fillStyle = f;
            ctx.beginPath(); ctx.arc(cx, cy, R, 0, Math.PI * 2); ctx.fill();
            ctx.strokeStyle = oro(ctx, cy - R, cy + R); ctx.lineWidth = 2.2 * u; ctx.stroke();
            ctx.beginPath(); ctx.arc(cx, cy, R - 4 * u, 0, Math.PI * 2); ctx.lineWidth = 0.7 * u; ctx.stroke();
            for (var k = 0; k < 4; k++) {
                ctx.save(); ctx.translate(cx, cy); ctx.rotate(k * Math.PI / 2); ctx.translate(0, -R); ctx.rotate(Math.PI / 4);
                ctx.fillStyle = "#e6c06a"; ctx.fillRect(-2.6 * u, -2.6 * u, 5.2 * u, 5.2 * u);
                ctx.strokeStyle = "#6d4a12"; ctx.lineWidth = 0.6 * u; ctx.strokeRect(-2.6 * u, -2.6 * u, 5.2 * u, 5.2 * u);
                ctx.restore();
            }
        }
        // El emblema va en su propio lienzo: el calado de la llama no debe
        // agujerear el medallón.
        Canvas {
            id: lienzoEmblema
            anchors.fill: parent
            Connections { target: reverso; function onTemaChanged() { lienzoEmblema.requestPaint(); } }
            onWidthChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.reset();
                var r = 15.5 * width / 120;
                ctx.translate(width / 2, height / 2);
                ctx.fillStyle = escudo.oro(ctx, -r, r); ctx.strokeStyle = escudo.oro(ctx, -r, r);
                escudo.emblema(ctx, reverso.tema, r);
            }
        }
    }
}
