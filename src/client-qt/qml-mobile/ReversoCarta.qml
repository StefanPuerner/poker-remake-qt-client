// ReversoCarta.qml — el dorso de una carta: el básico (doble marco dorado y trébol) o el
// equipado. Aparte de Carta.qml para que las cartas que vuelan (RepartoVolando.qml)
// sean ligeras: no llevan índices ni nada de la cara.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: reverso
    property real radio: Math.max(3, width * 0.085)
    /// Código del reverso equipado; "" = el básico.
    property string skin: ""
    Rectangle {
        visible: reverso.skin === ""
        anchors.fill: parent
        radius: reverso.radio
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(Tema.colorTapete, 1.45) }
            GradientStop { position: 1.0; color: Qt.darker(Tema.colorTapete, 1.25) }
        }
        border.width: Math.max(1, width * 0.014)
        border.color: Qt.darker(Tema.colorTapete, 2.2)
        Rectangle {
            anchors.fill: parent
            anchors.margins: reverso.width * 0.07
            radius: reverso.radio * 0.7
            color: "transparent"
            border.width: Math.max(1, reverso.width * 0.022)
            border.color: Tema.colorAccent
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: reverso.width * 0.12
            radius: reverso.radio * 0.45
            color: Qt.rgba(0, 0, 0, 0.12)
            border.width: Math.max(0.8, reverso.width * 0.011)
            border.color: Tema.conAlfa(Tema.colorAccent, 0.55)
        }
        Rectangle {
            anchors.centerIn: parent
            width: reverso.width * 0.46
            height: width
            radius: width / 2
            color: Qt.rgba(0, 0, 0, 0.20)
            border.width: Math.max(0.8, reverso.width * 0.014)
            border.color: Tema.conAlfa(Tema.colorAccent, 0.8)
        }
        PaloIcono {
            anchors.centerIn: parent
            width: Math.round(reverso.width * 0.27)
            height: width
            letraPalo: "C"
            colorPalo: Tema.colorAccent
        }
    }
    // Reverso equipado: la carta ES la imagen (esquinas ya horneadas). mipmap
    // obligatorio: Qt comparte la textura entre todas las Image que cargan el mismo
    // PNG, y una sin mipmap se lo quita a las demás.
    Image {
        visible: reverso.skin !== ""
        anchors.fill: parent
        source: reverso.skin === "" ? "" : "qrc:/qt/qml/PokerQuickMobile/assets/iconos/" + reverso.skin + ".png"
        fillMode: Image.Stretch
        mipmap: true
    }
}
