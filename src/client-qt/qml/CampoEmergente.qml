// CampoEmergente.qml — ventana que pide un texto corto (código de sala, renombrar).
// Misma API que el del móvil, sin teclado propio.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

PopupRoyal {
    id: emergente
    property string etiqueta: ""
    property bool soloNumerico: false
    property bool esPassword: false
    property int maxLongitud: 32
    signal aceptado(string texto)
    signal cancelado()
    property bool _confirmando: false
    function abrir(valorInicial) {
        campo.valor = valorInicial !== undefined ? valorInicial : "";
        _confirmando = false;
        open();
    }
    function confirmar() {
        _confirmando = true;
        aceptado(campo.valor);
        close();
    }
    anchors.centerIn: parent
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: 440 * Tema.escala
    padding: 20 * Tema.escala
    onOpened: campo.enfocar()
    onClosed: { if (!_confirmando) cancelado(); _confirmando = false; }
    contentItem: Column {
        spacing: 14 * Tema.escala
        CabeceraPopup {
            width: emergente.availableWidth
            texto: emergente.etiqueta
            onCerrar: emergente.close()
        }
        CampoDatos {
            id: campo
            width: emergente.availableWidth
            pista: ""
            etiqueta: emergente.etiqueta
            esPassword: emergente.esPassword
            maxLongitud: emergente.maxLongitud
            onAceptado: emergente.confirmar()
        }
        BotonRelleno {
            anchors.right: parent.right
            text: Idioma.t("boton_aceptar")
            onClicked: emergente.confirmar()
        }
    }
}
