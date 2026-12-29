// IconoFicha.qml — la ficha que acompaña a cualquier cantidad de una partida (bote,
// saldo...). Un solo color, el que se le pida; el dibujo está en DibujosQml.hpp.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window

Image {
    id: icono
    property color colorFicha: "black"
    // De 4 en 4 píxeles: dos tamaños casi iguales comparten la misma imagen.
    readonly property int _px: Math.ceil(Math.max(1, width) * Screen.devicePixelRatio / 4) * 4
    source: "image://dibujos/ficha/" + String(colorFicha).replace("#", "")
    sourceSize: Qt.size(_px, _px)
}
