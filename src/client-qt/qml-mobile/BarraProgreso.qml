// BarraProgreso.qml — un canal hundido que se llena de oro.
import QtQuick
import PokerQuickMobile

Item {
    id: barra
    property real fraccion: 0
    height: 10 * Tema.escala
    MarcoHueco { anchors.fill: parent; radius: height / 2 }
    Superficie {
        visible: barra.fraccion > 0
        tipo: "oro"
        sombra: false
        x: 1.5
        y: 1.5
        height: parent.height - 3
        radio: height / 2
        width: Math.max(height, (parent.width - 3) * Math.max(0, Math.min(1, barra.fraccion)))
        Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    }
}
