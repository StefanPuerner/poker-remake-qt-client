// PopupDenuncia.qml — denunciar a alguien: qué (foto, nombre o mensajes) y por qué. El
// servidor guarda una copia de lo denunciado, así que borrarlo después no lo esconde.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

PopupRoyal {
    id: popup
    property int accountId: -1
    property string username: ""
    property bool yaBloqueado: false
    property int que: 0             ///< índice en "queEs"
    property string motivo: ""
    property bool bloquear: true
    property bool enviada: false
    property string mensajeError: ""
    readonly property var queEs: ["foto", "nombre", "mensajes"]
    signal enviar(int accountId, string que, string motivo, string nota, bool bloquear)

    function abrir(id, nombre, queIndice, bloqueado) {
        accountId = id; username = nombre; que = queIndice; yaBloqueado = bloqueado;
        motivo = ""; bloquear = true; enviada = false; mensajeError = ""; nota.valor = "";
        open();
    }
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(640 * Tema.escala, (parent ? parent.width : 640) - 32 * Tema.escala)
    padding: 18 * Tema.escala

    contentItem: Column {
        spacing: 12 * Tema.escala
        CabeceraPopup {
            width: popup.availableWidth
            texto: Idioma.tf("denuncia_titulo", [popup.username])
            onCerrar: popup.close()
        }
        Column {
            visible: !popup.enviada
            width: popup.availableWidth
            spacing: 11 * Tema.escala
            SelectorSegmentado {
                opciones: [Idioma.t("denuncia_foto"), Idioma.t("denuncia_nombre"), Idioma.t("denuncia_mensajes")]
                seleccionado: popup.que
                onElegido: (indice) => popup.que = indice
            }
            SelectorMotivo {
                width: parent.width
                motivo: popup.motivo
                onElegido: (cual) => { popup.motivo = cual; popup.mensajeError = ""; }
            }
            CampoDatos {
                id: nota
                width: parent.width
                maxLongitud: 200
                etiqueta: Idioma.t("denuncia_nota")
            }
            Text {
                visible: popup.mensajeError !== ""
                width: parent.width
                wrapMode: Text.WordWrap
                text: Idioma.t(popup.mensajeError)
                color: Tema.colorPeligroTexto
                font.pixelSize: 15 * Tema.escala
                font.family: Tema.fuenteElegante
            }
            Row {
                width: parent.width
                spacing: 22 * Tema.escala
                FilaAjuste {
                    id: tambien
                    visible: !popup.yaBloqueado
                    width: (parent.width - parent.spacing) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    texto: Idioma.tf("denuncia_bloquear", [popup.username])
                    activo: popup.bloquear
                    onAlternado: popup.bloquear = !popup.bloquear
                }
                BotonRelleno {
                    width: tambien.visible ? tambien.width : parent.width
                    implicitHeight: Math.max(Tema.tamanoMinTactil, 48 * Tema.escala)
                    enabled: popup.motivo !== ""
                    text: Idioma.t("denuncia_enviar")
                    onClicked: popup.enviar(popup.accountId, popup.queEs[popup.que], popup.motivo, nota.valor, !popup.yaBloqueado && popup.bloquear)
                }
            }
        }
        Column {
            visible: popup.enviada
            width: popup.availableWidth
            spacing: 14 * Tema.escala
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: Idioma.t("denuncia_gracias") + (popup.bloquear && !popup.yaBloqueado ? "\n" + Idioma.tf("persona_bloqueada_hecho", [popup.username]) : "")
                color: Tema.colorTexto
                font.pixelSize: 17 * Tema.escala
                lineHeight: 1.1
                font.family: Tema.fuenteElegante
            }
            BotonRelleno {
                width: parent.width
                text: Idioma.t("boton_entendido")
                onClicked: popup.close()
            }
        }
    }
}
