// SelectorSegmentado.qml — pestañas: un hueco con una pieza de oro que se desliza
// hasta la opción elegida.
//
// La pieza se mueve con un poco de inercia (OutBack suave): es lo que hace que
// cambiar de pestaña se sienta como mover una ficha y no como repintar.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

MarcoHueco {
    id: selector
    property var opciones: []
    /// avisos[i] = true: punto rojo en esa pestaña.
    property var avisos: []
    property int seleccionado: 0
    signal elegido(int indice)

    width: parent ? parent.width : implicitWidth
    height: 44 * Tema.escala
    radius: 11 * Tema.escala

    readonly property real margenPista: 4 * Tema.escala
    readonly property real anchoSegmento: (width - 2 * margenPista) / Math.max(1, opciones.length)

    Superficie {
        id: realce
        tipo: "oro"
        radio: selector.radius - selector.margenPista * 0.8
        y: selector.margenPista
        width: selector.anchoSegmento
        height: selector.height - selector.margenPista * 2
        x: selector.margenPista + selector.anchoSegmento * selector.seleccionado
        visible: selector.opciones.length > 0 && selector.seleccionado >= 0
        Behavior on x { NumberAnimation { duration: 230; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
    }

    Repeater {
        model: selector.opciones
        delegate: Item {
            id: segmento
            required property string modelData
            required property int index
            readonly property bool elegido: segmento.index === selector.seleccionado
            x: selector.margenPista + selector.anchoSegmento * index
            width: selector.anchoSegmento
            height: selector.height
            scale: areaSegmento.pressed && !elegido ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutQuad } }

            Text {
                id: textoSegmento
                anchors.centerIn: parent
                width: Math.min(implicitWidth, segmento.width - 8 * Tema.escala)
                horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 8 * Tema.escala
                text: segmento.modelData
                font.pixelSize: 15 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
                color: segmento.elegido ? Tema.colorSobreOro
                       : areaSegmento.containsMouse ? Tema.colorOroTexto : Tema.colorTexto
                opacity: segmento.elegido || areaSegmento.containsMouse ? 1 : 0.82
                Behavior on color { ColorAnimation { duration: 160 } }
            }
            PuntoAviso {
                visible: !!(selector.avisos && selector.avisos[segmento.index])
                x: segmento.width / 2 + textoSegmento.width / 2 + 3 * Tema.escala
                y: segmento.height / 2 - textoSegmento.implicitHeight / 2 - 2 * Tema.escala
            }
            MouseArea {
                id: areaSegmento
                anchors.fill: parent
                hoverEnabled: Tema.conRaton
                cursorShape: Qt.PointingHandCursor
                onClicked: selector.elegido(segmento.index)
            }
        }
    }
}
