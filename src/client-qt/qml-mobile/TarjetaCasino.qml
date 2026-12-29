// TarjetaCasino.qml -- la "ficha de casino" de la app: panel con grano, canto y
// doble bisel (Superficie "panel"), con título dorado opcional. Lo que se pone
// dentro va al cuerpo, debajo del título.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: tarjeta
    property string titulo: ""
    property real margen: 18 * Tema.escala
    default property alias contenido: cuerpo.data

    implicitHeight: cuerpo.implicitHeight + 2 * tarjeta.margen + 6 * Tema.escala

    Superficie {
        anchors.fill: parent
        anchors.margins: 3 * Tema.escala
        tipo: "panel"
        radio: 12 * Tema.escala
    }

    Column {
        id: cuerpo
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: tarjeta.margen
        spacing: 8 * Tema.escala

        Text {
            visible: tarjeta.titulo !== ""
            text: tarjeta.titulo
            color: Tema.colorOroTexto
            font.bold: true
            font.pixelSize: 17 * Tema.escala
            font.family: Tema.fuenteElegante
        }
    }
}
