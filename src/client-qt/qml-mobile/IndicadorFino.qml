// IndicadorFino.qml — la rayita dorada que indica por dónde va una lista. En
// táctil se desliza con el dedo: no hace falta una barra que agarrar.
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

ScrollIndicator {
    id: indicador
    visible: size < 0.999
    contentItem: Rectangle {
        implicitWidth: 3 * Tema.escala
        radius: width / 2
        color: Tema.colorAccent
        opacity: 0.5
    }
}
