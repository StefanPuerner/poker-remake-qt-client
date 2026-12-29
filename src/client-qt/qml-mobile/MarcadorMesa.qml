// MarcadorMesa.qml — botón de dealer ("D", ficha dorada) y ciegas ("SB"/"BB",
// pastilla). Lo usan el asiento y el marcador viajero de Mesa.qml: así el que vuela
// y el que se queda son la misma pieza.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: marcador
    property string tipo: "D"
    property real u: Tema.escala
    readonly property bool _dealer: tipo === "D"
    width: (_dealer ? 20 : 24) * u
    height: (_dealer ? 20 : 16) * u
    Superficie {
        anchors.fill: parent
        tipo: marcador._dealer ? "oro" : "placa"
        radio: height / 2
        separacion: 1
    }
    Text {
        anchors.centerIn: parent
        text: marcador.tipo
        color: marcador._dealer ? Tema.colorSobreOro : Tema.colorOroTexto
        font.pixelSize: (marcador._dealer ? 12.5 : 9.5) * marcador.u
        font.bold: true
        font.family: Tema.fuenteElegante
    }
}
