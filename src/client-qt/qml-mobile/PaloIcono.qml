// PaloIcono.qml — símbolo de palo de la baraja. Dibujado por nosotros (DibujosQml.hpp) y
// no como glifo de texto: EB Garamond no trae esos caracteres y depender de otra fuente
// del sistema dejó a varios usuarios sin ningún símbolo en las cartas.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window

Image {
    id: icono
    /// Letra cruda del palo, como la manda el servidor: H/D/C/S.
    property string letraPalo: "S"
    property color colorPalo: "black"
    // De 4 en 4 píxeles: dos tamaños casi iguales comparten la misma imagen.
    readonly property int _px: Math.ceil(Math.max(1, width) * Screen.devicePixelRatio / 4) * 4
    source: "image://dibujos/palo/" + letraPalo + "/" + String(colorPalo).replace("#", "")
    sourceSize: Qt.size(_px, _px)
}
