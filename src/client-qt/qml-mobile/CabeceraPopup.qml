// CabeceraPopup.qml — título y botón de cerrar de una ventana emergente.
import QtQuick
import PokerQuickMobile

Item {
    id: cabecera
    property string texto: ""
    /// Botones extra, a la izquierda del de cerrar.
    default property alias extras: filaExtras.data
    signal cerrar()
    implicitWidth: rotulo.implicitWidth + boton.width + 14 * Tema.escala
    implicitHeight: boton.height
    Text {
        id: rotulo
        anchors.left: parent.left
        anchors.right: filaExtras.left
        anchors.rightMargin: 12 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: cabecera.texto
        color: Tema.colorTexto
        font.pixelSize: 22 * Tema.escala
        font.bold: true
        font.family: Tema.fuenteElegante
    }
    Row {
        id: filaExtras
        anchors.right: boton.left
        anchors.rightMargin: children.length > 0 ? 8 * Tema.escala : 0
        anchors.verticalCenter: parent.verticalCenter
    }
    BotonIcono {
        id: boton
        anchors.right: parent.right
        width: 42 * Tema.escala
        icono: "cerrar"
        descripcion: Idioma.t("boton_cerrar")
        onClicked: cabecera.cerrar()
    }
}
