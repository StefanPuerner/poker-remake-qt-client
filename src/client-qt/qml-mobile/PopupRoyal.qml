// PopupRoyal.qml — base de todas las ventanas emergentes: panel de la casa, fondo
// oscurecido y la misma entrada (crece un poco y aparece) y salida.
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Popup {
    id: base
    /// Rojo en las que avisan de algo que no se deshace.
    property color colorHilo: Tema.colorAccent
    // El gesto de atrás cierra la ventana abierta antes que nada (ver Main.qml).
    Connections {
        target: base
        function onOpened() { EstadoOverlays.popupActivo = base; }
        function onClosed() { if (EstadoOverlays.popupActivo === base) EstadoOverlays.popupActivo = null; }
    }
    background: Superficie {
        tipo: "panel"
        radio: 14 * Tema.escala
        colorHilo: base.colorHilo
        fuerzaHilo: 0.5
    }
    Overlay.modal: Rectangle {
        color: Qt.rgba(0, 0, 0, 0.55)
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 130; easing.type: Easing.OutQuad }
            NumberAnimation { property: "scale"; from: 0.93; to: 1; duration: 210; easing.type: Easing.OutBack }
        }
    }
    exit: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; to: 0; duration: 100; easing.type: Easing.InQuad }
            NumberAnimation { property: "scale"; to: 0.97; duration: 100; easing.type: Easing.InQuad }
        }
    }
}
