// PantallaVacia.qml — cuando no hay nada que enseñar: qué pasa y qué se puede hacer.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Column {
    id: vacia
    property string palo: "C"
    property string texto: ""
    property string textoBoton: ""
    signal pulsado()
    spacing: 14 * Tema.escala
    width: 360 * Tema.escala
    PaloIcono {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.round(44 * Tema.escala)
        height: width
        letraPalo: vacia.palo
        colorPalo: Tema.conAlfa(Tema.colorOroTexto, 0.55)
    }
    Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: vacia.texto
        color: Tema.colorTexto
        font.pixelSize: 18 * Tema.escala
        font.family: Tema.fuenteElegante
    }
    BotonContorno {
        visible: vacia.textoBoton !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        text: vacia.textoBoton
        onClicked: vacia.pulsado()
    }
}
