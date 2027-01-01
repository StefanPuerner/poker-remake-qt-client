// NaipeIcono.qml — una carta de la baraja de iconos (assets/iconos/carta_<rango>_<palo>.png)
// con su fondo: el número y el palo son agujeros del dibujo, y sin nada detrás se ve lo que haya
// debajo. Mismos colores y proporciones que las cartas del avatar (Avatar.qml).
import QtQuick
import PokerQuickMobile

Item {
    id: naipe
    property string ruta: ""
    height: width / 0.756              // el naipe mide 218x288...
    Rectangle {
        anchors.fill: parent
        anchors.margins: -parent.width * 0.03
        radius: width * 0.14
        color: naipe.ruta.indexOf("_corazones") >= 0 || naipe.ruta.indexOf("_diamantes") >= 0 ? "#8a2c22" : "#1c1c1c"
    }
    Image {
        anchors.centerIn: parent
        width: parent.width * 320 / 218   // ...en un lienzo de 320x320
        height: width
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        source: naipe.ruta
    }
}
