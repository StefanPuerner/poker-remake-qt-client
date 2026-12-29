// Interruptor.qml — encendido/apagado: canal hundido con un pomo que se desliza y se
// vuelve de oro. "activo" es de quien lo usa: al tocar solo se avisa con alternado().
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: interruptor
    property bool activo: false
    signal alternado()
    width: 52 * Tema.escala
    height: Tema.tactil
    opacity: enabled ? 1 : 0.45
    Accessible.role: Accessible.CheckBox
    Accessible.checked: activo

    MarcoHueco {
        id: canal
        anchors.centerIn: parent
        width: parent.width
        height: 28 * Tema.escala
        radius: height / 2
        activo: interruptor.activo
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: height / 2
            color: Tema.colorAccent
            opacity: interruptor.activo ? 0.4 : 0
            Behavior on opacity { NumberAnimation { duration: 170 } }
        }
    }
    Superficie {
        tipo: interruptor.activo ? "oro" : "placa"
        width: 24 * Tema.escala
        height: width
        radio: width / 2
        y: (parent.height - height) / 2
        x: interruptor.activo ? parent.width - width - 2 * Tema.escala : 2 * Tema.escala
        scale: area.pressed ? 0.9 : 1
        Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
        Behavior on scale { NumberAnimation { duration: 110 } }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -4 * Tema.escala
        cursorShape: Qt.PointingHandCursor
        onClicked: interruptor.alternado()
    }
}
