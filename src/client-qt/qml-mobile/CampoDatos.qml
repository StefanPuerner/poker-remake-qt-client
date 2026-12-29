// CampoDatos.qml (móvil) — una casilla de formulario. Tocarla abre CampoEmergente (el
// teclado de Android tapa media pantalla). En PC, el mismo componente es un campo de
// texto normal: las páginas compartidas usan este nombre y no saben cuál es cuál.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import PokerQuickMobile

MarcoHueco {
    id: casilla
    property string valor: ""
    property string etiqueta: ""
    /// Texto cuando está vacía; si no se da, la etiqueta.
    property string pista: etiqueta
    property bool esPassword: false
    property int maxLongitud: 32
    /// Intro en el teclado (solo PC).
    signal aceptado()
    function enfocar() {}
    height: Math.max(Tema.tamanoMinTactil, 52 * Tema.escala)
    radius: 10 * Tema.escala
    activo: area.pressed || campo.opened
    Accessible.role: Accessible.EditableText
    Accessible.name: etiqueta
    Text {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 14 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: casilla.valor === "" ? casilla.pista : casilla.esPassword ? "•".repeat(Math.min(16, casilla.valor.length)) : casilla.valor
        color: casilla.valor !== "" ? Tema.colorTexto : Tema.colorTextoMuyTenue
        font.pixelSize: 17 * Tema.escala
        font.family: Tema.fuenteElegante
    }
    MouseArea { id: area; anchors.fill: parent; onClicked: campo.abrir(casilla.valor) }
    CampoEmergente {
        id: campo
        parent: Overlay.overlay
        etiqueta: casilla.etiqueta
        esPassword: casilla.esPassword
        maxLongitud: casilla.maxLongitud
        onAceptado: (texto) => casilla.valor = texto
    }
}
