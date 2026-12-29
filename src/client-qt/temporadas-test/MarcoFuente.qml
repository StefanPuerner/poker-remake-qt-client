// MarcoFuente.qml — de aquí salen las imágenes de los marcos (--hornear, ver Hornear.qml): los
// clientes pintan la imagen (MarcoTemporada.qml), no esto. Marco de temporada: un anillo con material real, separado
// de los marcos de nivel (bronce/plata/oro/platino de Avatar.qml). Los marcos de
// temporada NO se mezclan con los de nivel: tienen su propio componente, sus
// propias texturas (assets/temporadas/texturas/) y su propia paleta.
//
// Mismo lenguaje que el riel de la mesa (BordeMesa.qml):
//   fuego : óxido carbonizado con grietas incandescentes (riel_fuego.frag)
//   hielo : hielo con relieve de mapa de normales (riel_relieve.frag)
//   rayo  : placa de acero con relieve, brillo nítido y remaches
//   origen: Temporada 0, oro torneado con esmeraldas en rombo
// Encima, un degradado que tiñe el canto exterior del color del tema, y un bisel
// en los dos cantos (exterior e interior) para que el anillo tenga volumen.
import QtQuick
import QtQuick.Effects

Item {
    id: marco
    property string tema: "fuego"
    property string textura: ""
    property color tinteCentro: "#000000"
    property color tinteBorde: "#ffffff"
    property real tamano: 260
    property real brillo: 0.0
    property real saturacion: 0.0
    // Puesto del podio: 1, 2 o 3 ponen una placa con el número abajo del marco, con el
    // aro de oro, plata o bronce; 0, nada.
    property int puesto: 0
    property bool conAro: true
    width: tamano
    height: tamano

    // Radios del anillo (los de mascara_anillo.png: 256 y 215 sobre 512).
    readonly property real radioExterior: tamano / 2
    readonly property real radioInterior: tamano * 215 / 512

    property real tiempo: 0
    NumberAnimation on tiempo {
        from: 0; to: 100000; duration: 100000000
        loops: Animation.Infinite
        running: marco.visible && marco.tema === "fuego"
    }

    onTinteCentroChanged: detalles.requestPaint()
    onTinteBordeChanged: detalles.requestPaint()
    onWidthChanged: detalles.requestPaint()
    onTemaChanged: { oro.requestPaint(); detalles.requestPaint(); placa.requestPaint(); }
    onPuestoChanged: placa.requestPaint()

    Image {
        id: mascara
        anchors.fill: parent
        source: "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/mascara_anillo.png"
        visible: false
    }

    Item {
        visible: marco.conAro
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mascara
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Item {
            id: albedo
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                brightness: marco.tema === "rayo" ? -0.12 : marco.brillo
                saturation: marco.tema === "rayo" ? -1.0 : marco.saturacion
                colorization: marco.tema === "rayo" ? 0.35 : 0.0
                colorizationColor: "#5f6e84"
            }
            Image {
                anchors.fill: parent
                source: marco.textura
                fillMode: marco.tema === "rayo" ? Image.Tile : Image.PreserveAspectCrop
                sourceSize.width: marco.tema === "rayo" ? 256 : 0
                sourceSize.height: marco.tema === "rayo" ? 256 : 0
                mipmap: true
            }
        }
        Image {
            id: normal
            anchors.fill: parent
            visible: marco.tema === "hielo" || marco.tema === "rayo"
            source: marco.tema === "hielo"
                    ? "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/texturas/hielo_normal.jpg"
                    : "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/texturas/placa_normal.jpg"
            fillMode: marco.tema === "rayo" ? Image.Tile : Image.PreserveAspectCrop
            sourceSize.width: marco.tema === "rayo" ? 256 : 0
            sourceSize.height: marco.tema === "rayo" ? 256 : 0
            mipmap: true
        }
        ShaderEffectSource { id: fuenteAlbedo; sourceItem: albedo; hideSource: true; live: true }
        ShaderEffectSource { id: fuenteNormal; sourceItem: normal; hideSource: true; live: true }

        ShaderEffect {
            anchors.fill: parent
            visible: marco.tema === "fuego"
            property variant src: fuenteAlbedo
            property real time: marco.tiempo
            property vector2d size: Qt.vector2d(marco.width, marco.height)
            property real grosor: marco.radioExterior - marco.radioInterior
            fragmentShader: "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/shaders/riel_fuego.frag.qsb"
        }
        ShaderEffect {
            anchors.fill: parent
            visible: marco.tema === "hielo" || marco.tema === "rayo"
            property variant albedo: fuenteAlbedo
            property variant normalMap: fuenteNormal
            property real time: 0
            property vector2d size: Qt.vector2d(marco.width, marco.height)
            property real grosor: marco.radioExterior - marco.radioInterior
            property real metal: marco.tema === "rayo" ? 1.0 : 0.0
            property real radio: marco.radioExterior     // radio = mitad: el contorno es un círculo
            property vector3d tinte: marco.tema === "rayo" ? Qt.vector3d(0.85, 0.88, 0.95) : Qt.vector3d(0.87, 0.96, 1.0)
            fragmentShader: "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/shaders/riel_relieve.frag.qsb"
        }

        // Temporada 0: oro y esmeralda, el metal del propio juego (sin texturas).
        Canvas {
            id: oro
            anchors.fill: parent
            visible: marco.tema === "origen"
            onVisibleChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var c = width / 2, re = marco.radioExterior, ri = marco.radioInterior, g = re - ri;
                function anillo(a, b, relleno) {
                    ctx.beginPath(); ctx.arc(c, c, a, 0, Math.PI * 2, false); ctx.arc(c, c, b, 0, Math.PI * 2, true);
                    ctx.closePath(); ctx.fillStyle = relleno; ctx.fill();
                }
                // Oro torneado: los reflejos se abren en abanico alrededor del aro.
                var m = ctx.createConicalGradient(c, c, -0.6);
                var tonos = ["#8f6420", "#f7dd96", "#c7953c", "#7a5218", "#e8c26a", "#fff0bd", "#b8842f", "#6d4814", "#d9ae55", "#8f6420"];
                for (var i = 0; i < tonos.length; i++) m.addColorStop(i / (tonos.length - 1), tonos[i]);
                anillo(re, ri, m);
                // Surco torneado en el centro del oro.
                var rm = (re + ri) / 2;
                ctx.beginPath(); ctx.arc(c, c, rm, 0, Math.PI * 2);
                ctx.strokeStyle = "rgba(60,34,6,0.75)"; ctx.lineWidth = g * 0.13; ctx.stroke();
                ctx.beginPath(); ctx.arc(c, c, rm - g * 0.09, 0, Math.PI * 2);
                ctx.strokeStyle = "rgba(255,244,205,0.55)"; ctx.lineWidth = Math.max(0.5, g * 0.05); ctx.stroke();
                // Esmeraldas talladas en rombo, las mismas del riel de su mesa. Abajo no hay:
                // ahí va la placa del puesto.
                for (var k = 0; k < 8; k++) {
                    if (k === 4) continue;
                    var a = k / 8 * Math.PI * 2 - Math.PI / 2, rr = g * (k % 2 === 0 ? 0.47 : 0.36);
                    ctx.save();
                    ctx.translate(c + Math.cos(a) * rm, c + Math.sin(a) * rm); ctx.rotate(a + Math.PI / 2);
                    function rombo(f) { ctx.beginPath(); ctx.moveTo(-rr * 1.7 * f, 0); ctx.lineTo(0, -rr * f); ctx.lineTo(rr * 1.7 * f, 0); ctx.lineTo(0, rr * f); ctx.closePath(); }
                    rombo(1.12); ctx.fillStyle = "rgba(40,22,4,0.9)"; ctx.fill();
                    rombo(0.98); ctx.fillStyle = "#f3d68c"; ctx.fill();
                    rombo(0.76);
                    var e = ctx.createLinearGradient(-rr, -rr, rr, rr);
                    e.addColorStop(0, "#5fe3a4"); e.addColorStop(0.45, "#149058"); e.addColorStop(1, "#06402a");
                    ctx.fillStyle = e; ctx.fill();
                    ctx.restore();
                }
            }
        }

        // Tinte del tema en el canto exterior, bisel de los dos cantos y remaches.
        Canvas {
            id: detalles
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var c = width / 2, re = marco.radioExterior, ri = marco.radioInterior, esc = marco.tamano / 200;
                function rgba(col, a) {
                    return "rgba(" + Math.round(col.r * 255) + "," + Math.round(col.g * 255) + "," + Math.round(col.b * 255) + "," + a + ")";
                }
                var g = ctx.createRadialGradient(c, c, ri, c, c, re);
                g.addColorStop(0, rgba(marco.tinteCentro, 0.35));
                g.addColorStop(0.35, rgba(marco.tinteCentro, 0));
                g.addColorStop(0.75, rgba(marco.tinteBorde, 0));
                g.addColorStop(1, rgba(marco.tinteBorde, marco.tema === "fuego" ? 0.75 : 0.45));
                ctx.fillStyle = g;
                if (marco.tema !== "origen") ctx.fillRect(0, 0, width, height);
                // Bisel: canto exterior oscuro con filo de luz arriba-izquierda;
                // canto interior con sombra (el anillo está por encima del avatar).
                ctx.beginPath(); ctx.arc(c, c, re - 1.5 * esc, 0, Math.PI * 2);
                ctx.strokeStyle = "rgba(0,0,0,0.6)"; ctx.lineWidth = 3 * esc; ctx.stroke();
                ctx.beginPath(); ctx.arc(c, c, re - 4 * esc, Math.PI * 0.9, Math.PI * 1.6);
                ctx.strokeStyle = "rgba(255,255,255,0.35)"; ctx.lineWidth = 1.2 * esc; ctx.stroke();
                ctx.beginPath(); ctx.arc(c, c, ri + 2 * esc, 0, Math.PI * 2);
                ctx.strokeStyle = "rgba(0,0,0,0.55)"; ctx.lineWidth = 4 * esc; ctx.stroke();
                ctx.beginPath(); ctx.arc(c, c, ri + 4.5 * esc, Math.PI * 0.1, Math.PI * 0.6);
                ctx.strokeStyle = "rgba(255,255,255,0.2)"; ctx.lineWidth = esc; ctx.stroke();
                if (marco.tema === "rayo") {
                    var rm = (re + ri) / 2, rr = Math.max(1, (re - ri) * 0.13);
                    for (var i = 0; i < 12; i++) {
                        var a = i / 12 * Math.PI * 2 + Math.PI / 12;
                        var x = c + Math.cos(a) * rm, y = c + Math.sin(a) * rm;
                        var gr = ctx.createRadialGradient(x - rr * 0.35, y - rr * 0.35, 0, x, y, rr);
                        gr.addColorStop(0, "#e8eef8"); gr.addColorStop(0.5, "#8a93a3"); gr.addColorStop(1, "#2a2f38");
                        ctx.fillStyle = "rgba(0,0,0,0.45)";
                        ctx.beginPath(); ctx.arc(x + 1, y + 1.2, rr, 0, Math.PI * 2); ctx.fill();
                        ctx.fillStyle = gr;
                        ctx.beginPath(); ctx.arc(x, y, rr, 0, Math.PI * 2); ctx.fill();
                    }
                }
            }
        }
    }

    // Placa del puesto, abajo y centrada sobre el anillo. No demasiado grande:
    // algo menos que el grosor del anillo, para que se lea sin tapar el marco.
    //   fuego : hierro negro con el número de metal fundido que late
    //   hielo : agua honda bajo el hielo con el número blanco
    //   rayo  : acero oscuro y el número blanco con resplandor azul
    //   origen: esmalte esmeralda con el número en el metal del puesto
    // El lienzo es más alto que el marco: la placa sobresale por debajo del aro.
    Canvas {
        id: placa
        width: parent.width
        height: parent.height + marco.radioExterior * 0.25
        visible: marco.puesto > 0
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            if (marco.puesto <= 0) return;
            var c = width / 2, re = marco.radioExterior, ri = marco.radioInterior;
            var x = c, y = c + (re + ri) / 2, r = Math.max((re - ri) * 1.35, Math.min(re * 0.34, 9));   // en pequeño, que se lea
            var t = marco.tiempo;
            // Sombra bajo la placa.
            ctx.fillStyle = "rgba(0,0,0,0.5)";
            ctx.beginPath(); ctx.arc(x + 1.5, y + 2, r, 0, Math.PI * 2); ctx.fill();
            var gp = ctx.createRadialGradient(x - r * 0.3, y - r * 0.3, 0, x, y, r);
            if (marco.tema === "fuego") { gp.addColorStop(0, "#4a2a20"); gp.addColorStop(1, "#120604"); }
            else if (marco.tema === "hielo") { gp.addColorStop(0, "#2f7fb8"); gp.addColorStop(1, "#0a2440"); }
            else if (marco.tema === "origen") { gp.addColorStop(0, "#1b7a50"); gp.addColorStop(1, "#052015"); }
            else { gp.addColorStop(0, "#4a4f78"); gp.addColorStop(1, "#12131f"); }
            ctx.fillStyle = gp;
            ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill();
            // Aro del metal del puesto: se distingue aunque el número no se lea.
            var metal = ["#e9bd5c", "#d9e0e8", "#cd8350"][Math.min(marco.puesto, 3) - 1];
            ctx.lineWidth = Math.max(1.2, r * 0.2); ctx.strokeStyle = "rgba(0,0,0,0.6)"; ctx.stroke();
            ctx.lineWidth = Math.max(0.9, r * 0.13); ctx.strokeStyle = metal; ctx.stroke();

            var num = String(marco.puesto);
            ctx.font = "bold " + Math.round(r * 1.25) + "px '" + Tema.fuenteElegante + "'";
            ctx.textAlign = "center"; ctx.textBaseline = "middle";
            if (marco.tema === "fuego") {
                ctx.lineWidth = r * 0.22;
                ctx.strokeStyle = "rgba(255,90,20," + (0.35 + 0.2 * Math.sin(t * 3)) + ")";
                ctx.strokeText(num, x, y + r * 0.06);
                var gn = ctx.createLinearGradient(0, y - r, 0, y + r);
                gn.addColorStop(0, "#ffe39a"); gn.addColorStop(0.5, "#ff7a1a"); gn.addColorStop(1, "#c22a08");
                ctx.fillStyle = gn;
            } else if (marco.tema === "hielo") {
                ctx.lineWidth = r * 0.16; ctx.strokeStyle = "rgba(120,200,255,0.55)";
                ctx.strokeText(num, x, y + r * 0.06);
                ctx.fillStyle = "#ffffff";
            } else if (marco.tema === "origen") {
                ctx.fillStyle = metal;
            } else {
                ctx.lineWidth = r * 0.22; ctx.strokeStyle = "rgba(60,140,255,0.6)";
                ctx.strokeText(num, x, y + r * 0.06);
                ctx.fillStyle = "#ffffff";
            }
            ctx.fillText(num, x, y + r * 0.06);
        }
        Timer {
            interval: 80
            repeat: true
            running: placa.visible && marco.tema === "fuego"
            onTriggered: placa.requestPaint()
        }
    }
}
