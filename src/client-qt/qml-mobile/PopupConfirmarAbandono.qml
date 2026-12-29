// PopupConfirmarAbandono.qml — pregunta antes de abandonar cuando la partida
// contaría como perdida. Se registra en EstadoOverlays para que el gesto de atrás
// lo cierre en vez de hacer otra cosa.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

PopupRoyal {
    id: confirmar
    signal confirmado()
    parent: Overlay.overlay
    x: (parent.width - width) / 2
    y: (parent.height - height) / 2
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(parent.width - 48 * Tema.escala, 420 * Tema.escala)
    padding: 18 * Tema.escala


    colorHilo: Tema.colorPeligroTexto

    contentItem: Column {
        spacing: 14 * Tema.escala
        Text {
            width: parent.width
            text: Idioma.t("titulo_confirmar_abandono")
            color: Tema.colorTexto
            font.family: Tema.fuenteElegante
            font.bold: true
            font.pixelSize: 20 * Tema.escala
            wrapMode: Text.WordWrap
        }
        Text {
            width: parent.width
            text: Idioma.t("texto_confirmar_abandono_descripcion")
            color: Tema.colorTextoTenue
            font.pixelSize: 15 * Tema.escala
            wrapMode: Text.WordWrap
        }
        Row {
            width: parent.width
            spacing: 12 * Tema.escala
            BotonContorno {
                width: (parent.width - parent.spacing) / 2
                text: Idioma.t("boton_cancelar")
                onClicked: confirmar.close()
            }
            BotonRelleno {
                width: (parent.width - parent.spacing) / 2
                text: Idioma.t("boton_abandonar")
                colorBorde: Tema.colorPeligro
                onClicked: {
                    confirmar.confirmado();
                    confirmar.close();
                }
            }
        }
    }
}
