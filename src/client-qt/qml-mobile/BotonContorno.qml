// BotonContorno.qml — botón secundario: una placa del color del panel con doble
// borde. "colorBorde" tiñe el hilo y el texto (rojo para lo que no se deshace).
//
// Conserva el nombre de cuando era solo un contorno; hoy tiene cuerpo, porque
// sobre un paño con textura un contorno de 1 px "solo es un borde barato".
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Button {
    id: boton
    property color colorBorde: Tema.colorAccent
    property real radioBorde: 9 * Tema.escala
    property real tamanoTexto: 15 * Tema.escala
    /// Encendido (filtro activo, opción elegida).
    property bool activo: false
    /// Dentro de otra placa, sin sombra propia.
    property bool sinSombra: false
    /// Punto rojo en la esquina: dentro hay algo pendiente.
    property bool aviso: false
    readonly property bool _peligro: Qt.colorEqual(colorBorde, Tema.colorPeligro)
    readonly property color _colorTexto: _peligro ? Tema.colorPeligroTexto
        : Qt.colorEqual(colorBorde, Tema.colorAccent) ? Tema.colorOroTexto : colorBorde

    hoverEnabled: Tema.conRaton
    // Material recorta 6 px arriba y abajo: dejaba los botones más finos que lo pedido.
    topInset: 2 * Tema.escala
    bottomInset: 2 * Tema.escala
    padding: 10 * Tema.escala
    leftPadding: 14 * Tema.escala
    rightPadding: 14 * Tema.escala
    implicitHeight: Math.max(Tema.tamanoMinTactil, contentItem.implicitHeight + topPadding + bottomPadding)
    opacity: enabled ? 1 : 0.45
    scale: pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: boton.pressed ? 70 : 190; easing.type: boton.pressed ? Easing.OutQuad : Easing.OutBack } }
    Behavior on opacity { NumberAnimation { duration: 140 } }

    background: Superficie {
        radio: boton.radioBorde
        sombra: !boton.sinSombra
        colorHilo: boton._peligro ? Tema.colorPeligroTexto : boton.colorBorde
        fuerzaHilo: boton.activo ? 1.0 : boton._peligro ? 0.5 : 0.6
        pulsado: boton.pressed || boton.activo
        realzado: boton.hovered
        PuntoAviso {
            visible: boton.aviso
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: -2 * Tema.escala
        }
    }
    contentItem: Text {
        text: boton.text
        color: boton._colorTexto
        font.pixelSize: boton.tamanoTexto
        font.bold: true
        font.family: Tema.fuenteElegante
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 9 * Tema.escala
    }
}
