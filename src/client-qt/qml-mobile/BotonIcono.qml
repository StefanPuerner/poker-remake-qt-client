// BotonIcono.qml — botón redondo de icono (menú, atrás, chat, cerrar...).
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

MarcoRelieve {
    id: boton
    property string icono: "menu"
    /// Punto dorado de aviso (mensajes sin leer, solicitudes...).
    property bool aviso: false
    property string descripcion: ""
    property bool encendido: false
    signal clicked()

    width: Tema.tactil
    height: width
    radioMarco: width / 2
    pulsado: area.pressed
    realzado: area.containsMouse
    colorBase: encendido ? Tema.colorAccent : Tema.colorPanel
    Accessible.role: Accessible.Button
    Accessible.name: boton.descripcion

    IconoLinea {
        anchors.centerIn: parent
        width: boton.width * 0.46
        height: width
        nombre: boton.icono
        color: boton.encendido ? Tema.colorSobreOro : Tema.colorOroTexto
    }
    Rectangle {
        visible: scale > 0.01
        scale: boton.aviso ? 1 : 0
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        width: 12 * Tema.escala
        height: width
        radius: width / 2
        x: parent.width - width * 0.95
        y: -width * 0.05
        color: Tema.colorAccent
        border.width: 1.5
        border.color: Qt.darker(Tema.colorPanel, 1.6)
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: Tema.conRaton
        cursorShape: Qt.PointingHandCursor
        onClicked: boton.clicked()
    }
}
