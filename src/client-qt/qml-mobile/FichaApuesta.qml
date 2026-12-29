// FichaApuesta.qml — una ficha de casino pulsable: canto con muescas, grosor,
// centro grabado y brillo. Se usa para los saltos de la subida (½, ¾, bote, todo)
// y, sin texto, para las fichas que vuelan al bote.
//
// Los colores son los de las fichas de avatar que ya existían (Avatar.qml).
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: ficha
    property string texto: ""
    property color colorFicha: "#b3261e"
    property color colorMuesca: "#F5E9D2"
    property bool elegida: false
    property bool pulsable: true
    /// Texto para lectores de pantalla ("Media apuesta del bote").
    property string descripcion: ""
    signal pulsada()

    width: 56 * Tema.escala
    height: width
    opacity: enabled ? 1 : 0.4
    readonly property bool _abajo: area.pressed
    scale: _abajo ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: ficha._abajo ? 70 : 200; easing.type: ficha._abajo ? Easing.OutQuad : Easing.OutBack } }
    Accessible.role: Accessible.Button
    Accessible.name: ficha.descripcion !== "" ? ficha.descripcion : ficha.texto
    Accessible.onPressAction: if (ficha.pulsable) ficha.pulsada()

    // Halo de la elegida.
    Rectangle {
        anchors.centerIn: cuerpo
        width: cuerpo.width + 13 * Tema.escala
        height: width
        radius: width / 2
        color: Tema.conAlfa(Tema.colorAccent, 0.30)
        opacity: ficha.elegida ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
    }
    // Sombra: se separa cuando la ficha sube.
    Rectangle {
        x: cuerpo.x; width: cuerpo.width; height: cuerpo.height
        y: ficha.height * 0.07
        radius: width / 2
        color: "black"
        opacity: 0.45
    }
    Canvas {
        id: cuerpo
        width: ficha.width
        height: ficha.height
        y: ficha.elegida ? -4 * Tema.escala : 0
        Behavior on y { NumberAnimation { duration: 190; easing.type: Easing.OutBack } }
        renderStrategy: Canvas.Cooperative
        // Al doble de resolución: en pantallas densas el canto salía blando.
        canvasSize: Qt.size(width, height)
        property color base: ficha.colorFicha
        property color muesca: ficha.colorMuesca
        property color filo: ficha.elegida ? Qt.lighter(Tema.colorAccent, 1.25) : Qt.rgba(0, 0, 0, 0.55)
        onBaseChanged: requestPaint()
        onMuescaChanged: requestPaint()
        onFiloChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var w = width, r = w / 2, c = r;
            if (w <= 0) return;
            function css(col, a) { return Qt.rgba(col.r, col.g, col.b, a === undefined ? 1 : a); }
            // Grosor: un disco más oscuro asomando por debajo.
            var ry = r * 0.95, alto = r * 0.09;
            ctx.fillStyle = css(Qt.darker(base, 2.1));
            ctx.beginPath(); ctx.arc(c, c - alto / 2 + alto, ry, 0, Math.PI * 2); ctx.fill();
            // Cara.
            var cy = c - alto / 2;
            var g = ctx.createLinearGradient(0, cy - ry, 0, cy + ry);
            g.addColorStop(0, css(Qt.lighter(base, 1.38)));
            g.addColorStop(0.5, css(base));
            g.addColorStop(1, css(Qt.darker(base, 1.45)));
            ctx.fillStyle = g;
            ctx.beginPath(); ctx.arc(c, cy, ry, 0, Math.PI * 2); ctx.fill();
            // Muescas claras del canto.
            var n = 8, paso = Math.PI * 2 / n, medio = paso * 0.27;
            for (var i = 0; i < n; i++) {
                var a = i * paso + paso / 2;
                ctx.fillStyle = css(Qt.darker(muesca, 1 + 0.22 * (0.5 + 0.5 * Math.sin(a))));
                ctx.beginPath();
                ctx.arc(c, cy, ry, a - medio, a + medio, false);
                ctx.arc(c, cy, ry * 0.76, a + medio * 0.92, a - medio * 0.92, true);
                ctx.closePath(); ctx.fill();
            }
            // Filo exterior.
            ctx.lineWidth = Math.max(1, r * 0.045);
            ctx.strokeStyle = css(filo, filo.a);
            ctx.beginPath(); ctx.arc(c, cy, ry - ctx.lineWidth / 2, 0, Math.PI * 2); ctx.stroke();
            // Centro rebajado: anillo oscuro + disco + anillo claro.
            ctx.fillStyle = css(Qt.darker(base, 1.9));
            ctx.beginPath(); ctx.arc(c, cy, ry * 0.71, 0, Math.PI * 2); ctx.fill();
            var g2 = ctx.createLinearGradient(0, cy - ry * 0.66, 0, cy + ry * 0.66);
            g2.addColorStop(0, css(Qt.darker(base, 1.28)));
            g2.addColorStop(1, css(Qt.lighter(base, 1.10)));
            ctx.fillStyle = g2;
            ctx.beginPath(); ctx.arc(c, cy, ry * 0.66, 0, Math.PI * 2); ctx.fill();
            ctx.lineWidth = Math.max(1, r * 0.03);
            ctx.strokeStyle = css(muesca, 0.5);
            ctx.beginPath(); ctx.arc(c, cy, ry * 0.60, 0, Math.PI * 2); ctx.stroke();
            // Reflejo de la lámpara en el canto de arriba.
            ctx.lineWidth = Math.max(1, r * 0.05);
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.42);
            ctx.beginPath(); ctx.arc(c, cy, ry * 0.90, Math.PI * 1.18, Math.PI * 1.60, false); ctx.stroke();
        }
        Text {
            visible: ficha.texto !== ""
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -ficha.height * 0.025
            width: parent.width * 0.56
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 6 * Tema.escala
            text: ficha.texto
            color: "#FFFFFF"
            style: Text.Raised
            styleColor: Qt.rgba(0, 0, 0, 0.55)
            font.pixelSize: ficha.width * 0.31
            font.bold: true
            font.family: Tema.fuenteElegante
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: ficha.pulsable
        cursorShape: Qt.PointingHandCursor
        onClicked: ficha.pulsada()
    }
}
