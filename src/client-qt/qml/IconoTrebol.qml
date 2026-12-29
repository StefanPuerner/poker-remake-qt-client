// IconoTrebol.qml — la moneda de la tienda (Tréboles), que no se debe confundir con las
// fichas de una partida (IconoFicha). El dibujo está en DibujosQml.hpp.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window

Image {
    id: icono
    property color colorTrebol: "black"
    // De 4 en 4 píxeles: dos tamaños casi iguales comparten la misma imagen.
    readonly property int _px: Math.ceil(Math.max(1, width) * Screen.devicePixelRatio / 4) * 4
    source: "image://dibujos/trebol/" + String(colorTrebol).replace("#", "")
    sourceSize: Qt.size(_px, _px)
}
