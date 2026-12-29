// FilaAjuste.qml — una opción con su interruptor; se puede tocar la fila entera.
import QtQuick
import PokerQuickMobile

Item {
    id: fila
    property string texto: ""
    property bool activo: false
    signal alternado()
    width: parent ? parent.width : 0
    height: Math.max(rotulo.height + 8 * Tema.escala, mando.height)
    opacity: enabled ? 1 : 0.6
    Text {
        id: rotulo
        anchors.left: parent.left
        anchors.right: mando.left
        anchors.rightMargin: 12 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        wrapMode: Text.WordWrap
        text: fila.texto
        color: Tema.colorTexto
        font.pixelSize: 16 * Tema.escala
        font.family: Tema.fuenteElegante
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fila.alternado() }
    Interruptor {
        id: mando
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        enabled: fila.enabled
        activo: fila.activo
        onAlternado: fila.alternado()
    }
}
