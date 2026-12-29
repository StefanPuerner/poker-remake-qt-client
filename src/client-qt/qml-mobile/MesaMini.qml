// MesaMini.qml — una sala como mesa vista desde arriba: su paño, su borde y sus
// asientos, ocupados o libres. Cuánta gente hay se ve sin leer.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: mini
    property string nombre: ""
    property int ocupados: 0
    property int asientos: 6
    signal pulsada()
    readonly property int libres: Math.max(0, asientos - ocupados)
    readonly property bool llena: libres === 0
    readonly property real _silla: Math.min(height * 0.21, width * 0.115)
    Accessible.role: Accessible.Button
    Accessible.name: nombre + ". " + estado.text
    scale: area.pressed ? 0.965 : 1
    Behavior on scale { NumberAnimation { duration: area.pressed ? 70 : 210; easing.type: area.pressed ? Easing.OutQuad : Easing.OutBack } }

    Item {
        id: tablero
        anchors.fill: parent
        anchors.margins: mini._silla * 0.55
        Rectangle {
            width: parent.width
            height: parent.height
            y: parent.height * 0.045
            radius: height / 2
            color: "black"
            opacity: 0.4
        }
        Tapete {
            anchors.fill: parent
            bordePreset: "borde_madera:roble_oscuro"
            miniatura: true
        }
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: "white"
            opacity: area.containsMouse && !area.pressed ? 0.06 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
    }
    // Asientos repartidos por el contorno de la píldora, empezando arriba.
    Repeater {
        model: mini.asientos
        delegate: Item {
            id: silla
            required property int index
            readonly property bool ocupada: index < mini.ocupados
            readonly property var p: {
                var w = tablero.width, h = tablero.height, r = h / 2, recta = w - h;
                var largo = 2 * recta + 2 * Math.PI * r;
                // Los ocupados se reparten salteados: juntos parecían una cola.
                var salto = mini.asientos > 4 && mini.asientos % 2 === 1 ? 2 : 1;
                var d = ((index * salto) % mini.asientos) / mini.asientos * largo + recta / 2;
                d = d % largo;
                if (d < recta) return { x: r + d, y: 0 };
                d -= recta;
                if (d < Math.PI * r) { var a = d / r - Math.PI / 2; return { x: w - r + Math.cos(a) * r, y: r + Math.sin(a) * r }; }
                d -= Math.PI * r;
                if (d < recta) return { x: w - r - d, y: h };
                d -= recta;
                var b = d / r + Math.PI / 2;
                return { x: r + Math.cos(b) * r, y: r + Math.sin(b) * r };
            }
            width: mini._silla
            height: width
            x: tablero.x + p.x - width / 2
            y: tablero.y + p.y - height / 2
            AroMetal {
                visible: silla.ocupada
                anchors.fill: parent
                interior: 0.78
                claro: "#FFE7AE"
                medio: "#D9A44C"
                oscuro: "#5E3B10"
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * (silla.ocupada ? 0.78 : 0.92)
                height: width
                radius: width / 2
                color: silla.ocupada ? "#1C120B" : "#120B07"
                border.width: silla.ocupada ? 0 : Math.max(1, mini._silla * 0.045)
                border.color: "#B98C45"
                IconoLinea {
                    anchors.centerIn: parent
                    width: parent.width * (silla.ocupada ? 0.66 : 0.52)
                    height: width
                    nombre: silla.ocupada ? "persona" : "mas"
                    color: "#E9C07A"
                }
            }
        }
    }
    Column {
        anchors.centerIn: tablero
        width: tablero.width * 0.66
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: mini.nombre
            color: "#FFFFFF"
            font.pixelSize: mini.height * 0.145
            font.bold: true
            font.family: Tema.fuenteElegante
        }
        Text {
            id: estado
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: mini.llena ? Idioma.t("salas_llena") : mini.libres === 1 ? Idioma.t("salas_queda_uno") : Idioma.tf("salas_quedan", [mini.libres])
            color: mini.llena ? Qt.rgba(1, 1, 1, 0.75) : "#FFDD9A"
            font.pixelSize: mini.height * 0.11
            font.family: Tema.fuenteElegante
        }
    }
    Rectangle {   // llena: se apaga la mesa entera
        visible: mini.llena
        anchors.fill: tablero
        radius: height / 2
        color: Qt.rgba(0.03, 0.03, 0.03, 0.42)
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: Tema.conRaton
        cursorShape: Qt.PointingHandCursor
        onClicked: mini.pulsada()
    }
}
