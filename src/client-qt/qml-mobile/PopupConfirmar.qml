// PopupConfirmar.qml — la pregunta antes de algo que no se deshace, o un aviso que hay que
// leer (botonNo vacío). Los textos llegan ya en el idioma del jugador.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

PopupRoyal {
    id: confirmar
    property string titulo: ""
    property string texto: ""
    property string botonSi: ""
    property string botonNo: Idioma.t("boton_cancelar")
    property bool peligro: true
    /// Lo que se hace al aceptar; preguntar() lo pone.
    property var _hacer: null
    signal confirmado()
    function preguntar(tituloNuevo, textoNuevo, si, hacer) {
        titulo = tituloNuevo; texto = textoNuevo; botonSi = si; _hacer = hacer;
        open();
    }
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min((parent ? parent.width : 460) - 48 * Tema.escala, 460 * Tema.escala)
    padding: 20 * Tema.escala
    colorHilo: peligro ? Tema.colorPeligroTexto : Tema.colorAccent

    contentItem: Column {
        spacing: 14 * Tema.escala
        Text {
            width: parent.width
            text: confirmar.titulo
            color: Tema.colorTexto
            font.family: Tema.fuenteElegante
            font.bold: true
            font.pixelSize: 21 * Tema.escala
            wrapMode: Text.WordWrap
        }
        Text {
            width: parent.width
            text: confirmar.texto
            color: Tema.colorTextoTenue
            font.family: Tema.fuenteElegante
            font.pixelSize: 16 * Tema.escala
            lineHeight: 1.08
            wrapMode: Text.WordWrap
        }
        Row {
            width: parent.width
            topPadding: 2 * Tema.escala
            spacing: 12 * Tema.escala
            BotonContorno {
                visible: confirmar.botonNo !== ""
                width: (parent.width - parent.spacing) / 2
                text: confirmar.botonNo
                onClicked: confirmar.close()
            }
            BotonRelleno {
                width: confirmar.botonNo !== "" ? (parent.width - parent.spacing) / 2 : parent.width
                text: confirmar.botonSi
                colorBorde: confirmar.peligro ? Tema.colorPeligro : Tema.colorAccent
                onClicked: {
                    const hacer = confirmar._hacer;
                    confirmar.close();
                    confirmar.confirmado();
                    if (hacer) hacer();
                }
            }
        }
    }
}
