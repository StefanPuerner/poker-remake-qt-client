// FilaBandeja.qml — una fila de las listas de administración (denuncias y suspendidas, solo PC).
pragma ComponentBehavior: Bound
import QtQuick

Superficie {
    id: fila
    property string icono: ""
    property string titulo: ""
    property string detalle: ""
    property bool puesta: false
    signal elegida()
    height: 62 * Tema.escala
    radio: 10 * Tema.escala
    sombra: false
    pulsado: puesta
    realzado: area.containsMouse
    fuerzaHilo: puesta ? 1 : 0.28
    IconoLinea {
        id: tipo
        x: 14 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        width: 22 * Tema.escala
        height: width
        nombre: fila.icono
        color: Tema.colorOroTexto
    }
    Column {
        anchors.left: tipo.right
        anchors.leftMargin: 13 * Tema.escala
        anchors.right: parent.right
        anchors.rightMargin: 10 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: fila.titulo
            color: Tema.colorTexto
            font.pixelSize: 17 * Tema.escala
            font.bold: true
            font.family: Tema.fuenteElegante
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: fila.detalle
            color: Tema.colorTextoTenue
            font.pixelSize: 14 * Tema.escala
            font.family: Tema.fuenteElegante
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: fila.elegida()
    }
}
