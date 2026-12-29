// EntradaCantidad.qml (móvil) — la cantidad de la subida en una casilla: al tocarla
// se abre el teclado numérico propio (CampoEmergente). En PC se escribe dentro.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

MarcoHueco {
    id: entrada
    property int valor: 0
    property real letra: 16 * Tema.escala
    signal escrito(int valor)
    radius: 10 * Tema.escala
    activo: area.pressed
    Accessible.role: Accessible.EditableText
    Accessible.name: Idioma.t("etiqueta_valor_exacto")
    Text {
        anchors.centerIn: parent
        width: parent.width - 10 * Tema.escala
        horizontalAlignment: Text.AlignHCenter
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 9 * Tema.escala
        text: Idioma.num(entrada.valor)
        color: Tema.colorOroTexto
        font.pixelSize: entrada.letra
        font.bold: true
        font.family: Tema.fuenteElegante
    }
    MouseArea { id: area; anchors.fill: parent; onClicked: campo.abrir(String(entrada.valor)) }
    CampoEmergente {
        id: campo
        parent: Overlay.overlay
        etiqueta: Idioma.t("etiqueta_valor_exacto")
        soloNumerico: true
        onAceptado: (t) => { var n = parseInt(t, 10); if (!isNaN(n)) entrada.escrito(n); }
    }
}
