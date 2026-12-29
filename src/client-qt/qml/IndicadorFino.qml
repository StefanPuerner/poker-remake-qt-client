// IndicadorFino.qml — barra de desplazamiento fina y dorada, que con el ratón se
// ensancha y se puede arrastrar.
import QtQuick
import QtQuick.Controls

ScrollBar {
    id: indicador
    policy: size < 0.999 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
    minimumSize: 0.08
    padding: 1
    contentItem: Rectangle {
        implicitWidth: (indicador.hovered || indicador.pressed ? 7 : 4) * Tema.escala
        radius: width / 2
        color: Tema.colorAccent
        opacity: indicador.pressed ? 0.9 : indicador.hovered ? 0.7 : 0.45
        Behavior on implicitWidth { NumberAnimation { duration: 120 } }
    }
    background: Item {}
}
