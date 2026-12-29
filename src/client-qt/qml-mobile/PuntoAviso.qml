// PuntoAviso.qml — el punto rojo de "aquí hay algo pendiente".
import QtQuick
import PokerQuickMobile

Rectangle {
    property real u: Tema.escala
    width: 9 * u
    height: width
    radius: width / 2
    color: "#E5484D"
    border.width: 1.5
    border.color: Tema.colorPanel
}
