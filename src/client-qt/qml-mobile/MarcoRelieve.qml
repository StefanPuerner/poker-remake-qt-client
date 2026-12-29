// MarcoRelieve.qml — una pieza que SOBRESALE, para botones de icono y pastillas.
// Mismo material que los botones (Superficie.qml); lo que se mete dentro va encima
// y fuera de cualquier capa: una layer con contenido dentro lo pinta mal
// (reportado con capturas el 2026-09-09).
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Superficie {
    id: relieve
    property real radioMarco: 12 * Tema.escala
    /// Tinte del relleno: Tema.colorAccent lo convierte en el botón dorado.
    property color colorBase: Tema.colorPanel
    radio: radioMarco
    tipo: Qt.colorEqual(colorBase, Tema.colorAccent) ? "oro" : "placa"
    scale: pulsado ? 0.93 : 1
    Behavior on scale { NumberAnimation { duration: relieve.pulsado ? 70 : 200; easing.type: relieve.pulsado ? Easing.OutQuad : Easing.OutBack } }
}
