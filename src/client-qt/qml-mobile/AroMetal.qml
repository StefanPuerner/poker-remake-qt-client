// AroMetal.qml — disco de metal torneado para los marcos de avatar: los reflejos
// se reparten en abanico alrededor del aro (ver assets/shaders/aro_metal.frag).
import QtQuick
import PokerQuickMobile

ShaderEffect {
    property real interior: 0.86
    property real giro: 0
    property color claro: "#ffffff"
    property color medio: "#aaaaaa"
    property color oscuro: "#444444"
    readonly property real lado: width
    fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/shaders/aro_metal_movil.frag.qsb"
}
