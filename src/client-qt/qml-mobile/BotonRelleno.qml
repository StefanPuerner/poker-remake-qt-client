// BotonRelleno.qml — la acción principal de cada pantalla: metal dorado (o rojo,
// con colorBorde: Tema.colorPeligro). Como mucho uno por pantalla.
//
// Al pulsar se HUNDE (escala + degradado invertido) y al soltar vuelve con un
// rebote corto. Hasta la 0.15 se vaciaba al pulsar: un metal que se vuelve
// transparente no se lee como metal.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Button {
    id: boton
    property color colorBorde: Tema.colorAccent
    property real radioBorde: 9 * Tema.escala
    property real tamanoTexto: 15 * Tema.escala
    /// Icono opcional tras el texto ("" | "trebol" | "ficha").
    property string icono: ""
    readonly property color _colorTexto: Qt.colorEqual(colorBorde, Tema.colorAccent) ? Tema.colorSobreOro : "#FFFFFF"

    hoverEnabled: Tema.conRaton
    // Material recorta 6 px arriba y abajo: dejaba los botones más finos que lo pedido.
    topInset: 2 * Tema.escala
    bottomInset: 2 * Tema.escala
    padding: 10 * Tema.escala
    leftPadding: 16 * Tema.escala
    rightPadding: 16 * Tema.escala
    implicitHeight: Math.max(Tema.tamanoMinTactil, contentItem.implicitHeight + topPadding + bottomPadding)
    opacity: enabled ? 1 : 0.45
    scale: pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: boton.pressed ? 70 : 190; easing.type: boton.pressed ? Easing.OutQuad : Easing.OutBack } }
    Behavior on opacity { NumberAnimation { duration: 140 } }

    background: Superficie {
        tipo: "oro"
        colorMetal: boton.colorBorde
        radio: boton.radioBorde
        pulsado: boton.pressed
        realzado: boton.hovered
    }
    contentItem: Item {
        // Medido aparte: el rótulo se ajusta al hueco, y medir el rótulo ajustado para
        // decidir el hueco dejaba el botón encogido y sin texto dentro de una Column.
        implicitWidth: medida.advanceWidth + 2 + (boton.icono !== "" ? boton.tamanoTexto * 0.9 + fila.spacing : 0)
        implicitHeight: medida.height
        TextMetrics { id: medida; font: rotulo.font; text: boton.text }
        Row {
            id: fila
            anchors.centerIn: parent
            spacing: 6 * Tema.escala
            Text {
                id: rotulo
                anchors.verticalCenter: parent.verticalCenter
                // Si el botón es más estrecho que su texto, se encoge la letra
                // antes que cortar la palabra (los textos cambian con el idioma).
                width: Math.min(medida.advanceWidth + 2, Math.max(0, boton.availableWidth - (hueco.visible ? hueco.width + fila.spacing : 0)))
                text: boton.text
                color: boton._colorTexto
                font.pixelSize: boton.tamanoTexto
                font.bold: true
                font.family: Tema.fuenteElegante
                horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 9 * Tema.escala
            }
            Item {
                id: hueco
                visible: boton.icono !== ""
                width: boton.tamanoTexto * 0.9
                height: width
                anchors.verticalCenter: parent.verticalCenter
                IconoTrebol { visible: boton.icono === "trebol"; anchors.fill: parent; colorTrebol: boton._colorTexto }
                IconoFicha { visible: boton.icono === "ficha"; anchors.fill: parent; colorFicha: boton._colorTexto }
            }
        }
    }
}
