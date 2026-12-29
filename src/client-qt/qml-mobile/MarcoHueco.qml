// MarcoHueco.qml — el rebaje donde se apoya un campo de texto, un selector o una
// lista: canto oscuro, hilo dorado y sombra corta que proyecta el labio superior.
//
// ⚠️ Cosas que costaron una ronda cada una (2026-09-09):
//  - La sombra es CORTA. Un degradado que cruza el campo entero se ve como una
//    raya atravesándolo (bandas de Mach).
//  - Ocupa todo el campo con el MISMO radio y se apaga por porcentaje: una banda
//    de 12 px anclada arriba enseña sus esquinas por fuera de las redondeadas.
//  - Sin grano: el hueco tiene que leerse liso frente al paño.
//  - Nada de rayas rectas de 1 px: en una caja redondeada se ven los extremos.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Rectangle {
    id: marco
    /// Enciende el aro dorado -- normalmente atado al activeFocus del campo.
    property bool activo: false

    radius: 10 * Tema.escala
    color: Tema.esTemaClaro ? "#F1E7D0" : Qt.darker(Tema.colorFondo, 1.25)
    border.width: 1
    border.color: Qt.rgba(0, 0, 0, Tema.esTemaClaro ? 0.35 : 0.6)

    Rectangle {
        id: sombraHueco
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, marco.radius - 1)
        readonly property real finSombra: Math.min(0.9, (10 * Tema.escala) / Math.max(1, height))
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, Tema.esTemaClaro ? 0.20 : 0.5) }
            GradientStop { position: sombraHueco.finSombra; color: Qt.rgba(0, 0, 0, 0.0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.0) }
        }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: Math.max(2, 2 * Tema.escala)
        radius: Math.max(0, marco.radius - anchors.margins)
        color: "transparent"
        border.width: Math.max(1, 1.1 * Tema.escala)
        border.color: Tema.conAlfa(Tema.colorAccent, marco.activo ? 1.0 : 0.42)
        Behavior on border.color { ColorAnimation { duration: 140 } }
    }
}
