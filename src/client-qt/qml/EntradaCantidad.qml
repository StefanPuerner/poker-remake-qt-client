// EntradaCantidad.qml — la cantidad de la subida: se escribe dentro de la casilla.
// (En el móvil, el componente del mismo nombre abre un teclado numérico.)
pragma ComponentBehavior: Bound
import QtQuick

MarcoHueco {
    id: entrada
    property int valor: 0
    property real letra: 16 * Tema.escala
    signal escrito(int valor)
    radius: 10 * Tema.escala
    activo: campo.activeFocus
    function _aplicar() {
        var n = parseInt(campo.text, 10);
        if (!isNaN(n)) entrada.escrito(n);
        campo.focus = false;
    }
    TextInput {
        id: campo
        anchors.fill: parent
        anchors.margins: 5 * Tema.escala
        horizontalAlignment: TextInput.AlignHCenter
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        color: Tema.colorOroTexto
        selectionColor: Tema.conAlfa(Tema.colorAccent, 0.5)
        selectByMouse: true
        font.pixelSize: entrada.letra
        font.bold: true
        font.family: Tema.fuenteElegante
        validator: RegularExpressionValidator { regularExpression: /[0-9]{0,9}/ }
        Accessible.name: Idioma.t("etiqueta_valor_exacto")
        onActiveFocusChanged: if (activeFocus) { text = String(entrada.valor); selectAll(); }
        onAccepted: entrada._aplicar()
        onEditingFinished: if (activeFocus) entrada._aplicar()
        Keys.onEscapePressed: focus = false
        // Mientras no se escribe, enseña lo que marcan las fichas y el deslizador.
        Binding on text { when: !campo.activeFocus; value: Idioma.num(entrada.valor); restoreMode: Binding.RestoreNone }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: Qt.IBeamCursor }
}
