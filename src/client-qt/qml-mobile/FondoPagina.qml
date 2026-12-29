// FondoPagina.qml — el paño del tema detrás de todas las páginas, en penumbra y con la
// luz arriba. Es siempre el del tema, no el tapete comprado: aquí hay listas y texto, y
// tienen que leerse igual tenga cada quien la mesa que tenga.
import QtQuick
import PokerQuickMobile

Item {
    Tapete {
        anchors.fill: parent
        elipse: true
        centro: Qt.point(width / 2, -height * 0.15)
        radios: Qt.size(width * 1.3, height * 2.2)
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Tema.esTemaClaro ? Qt.rgba(1, 0.98, 0.93, 0.30) : Tema.conAlfa(Tema.colorFondo, 0.50) }
            GradientStop { position: 1.0; color: Tema.esTemaClaro ? Qt.rgba(1, 0.98, 0.93, 0.55) : Tema.conAlfa(Tema.colorFondo, 0.80) }
        }
    }
}
