// MenuOpciones.qml — las acciones que no caben a la vista (bloquear, denunciar...): una
// placa que cae del botón que la abre. opciones = [{ icono, texto, accion, peligro }].
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Popup {
    id: menu
    property var opciones: []
    signal elegida(string accion)
    width: 270 * Tema.escala
    padding: 7 * Tema.escala
    modal: true
    dim: false
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    transformOrigin: Popup.TopRight
    Connections {
        target: menu
        function onOpened() { EstadoOverlays.abrir(menu); }
        function onClosed() { EstadoOverlays.cerrar(menu); }
    }
    background: Superficie { tipo: "panel"; radio: 12 * Tema.escala; fuerzaHilo: 0.6 }
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: 170; easing.type: Easing.OutBack }
        }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 90 } }
    contentItem: Column {
        Repeater {
            model: menu.opciones
            delegate: Item {
                id: fila
                required property var modelData
                required property int index
                readonly property color tinta: modelData.peligro === true ? Tema.colorPeligroTexto : Tema.colorTexto
                width: menu.availableWidth
                height: 50 * Tema.escala
                Accessible.role: Accessible.MenuItem
                Accessible.name: modelData.texto
                Rectangle {
                    anchors.fill: parent
                    radius: 8 * Tema.escala
                    color: Tema.colorAccent
                    opacity: area.pressed ? 0.22 : area.containsMouse ? 0.12 : 0
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                }
                Rectangle {
                    visible: fila.index > 0
                    x: 12 * Tema.escala
                    width: parent.width - 2 * x
                    height: 1
                    color: Tema.conAlfa(Tema.colorAccent, 0.2)
                }
                IconoLinea {
                    id: dibujo
                    x: 12 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    width: 21 * Tema.escala
                    height: width
                    nombre: fila.modelData.icono
                    color: fila.modelData.peligro === true ? Tema.colorPeligroTexto : Tema.colorOroTexto
                }
                Text {
                    anchors.left: dibujo.right
                    anchors.leftMargin: 13 * Tema.escala
                    anchors.right: parent.right
                    anchors.rightMargin: 10 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: fila.modelData.texto
                    color: fila.tinta
                    font.pixelSize: 17 * Tema.escala
                    font.family: Tema.fuenteElegante
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: Tema.conRaton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { menu.close(); menu.elegida(fila.modelData.accion); }
                }
            }
        }
    }
}
