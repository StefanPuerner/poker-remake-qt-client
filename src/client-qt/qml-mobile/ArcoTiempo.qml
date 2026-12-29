// ArcoTiempo.qml — el tiempo de tu turno, encendido sobre el junquillo de la mesa
// (ver assets/shaders/arco.frag). Misma elipse que Tapete.qml.
import QtQuick
import PokerQuickMobile

ShaderEffect {
    id: arco
    property point centroPano
    property size radiosPano
    /// Cuándo empezó el turno (Date.now()) y cuánto dura. El arco se mide aquí, en cada fotograma
    /// de la pantalla: en PC recorre varios píxeles por décima y a 10 Hz iba a tirones.
    property real inicioMs: 0
    property real plazoMs: 0
    property real fraccion: 1
    function medir() { fraccion = plazoMs > 0 ? Math.max(0, Math.min(1, 1 - (Date.now() - inicioMs) / plazoMs)) : 1; }
    onInicioMsChanged: medir()
    onPlazoMsChanged: medir()
    FrameAnimation { running: arco.visible && arco.plazoMs > 0; onTriggered: arco.medir() }
    /// Queda poco: pasa a rojo y late.
    readonly property bool urgente: fraccion < 0.2
    readonly property real u: Tema.escala
    readonly property vector2d tam: Qt.vector2d(width, height)
    readonly property vector2d centro: Qt.vector2d(centroPano.x, centroPano.y)
    readonly property vector2d radios: Qt.vector2d(Math.max(1, radiosPano.width), Math.max(1, radiosPano.height))
    property color color: urgente ? "#F0654F" : Qt.lighter(Tema.colorAccent, 1.3)
    Behavior on color { ColorAnimation { duration: 260 } }
    fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/shaders/arco_movil.frag.qsb"
    SequentialAnimation on opacity {
        running: arco.visible && arco.urgente
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 320; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 320; easing.type: Easing.InOutSine }
        onStopped: arco.opacity = 1
    }
}
