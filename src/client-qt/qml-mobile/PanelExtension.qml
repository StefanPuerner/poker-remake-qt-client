// PanelExtension.qml — se acaba el límite de manos: primero se vota si alargar la
// partida; si todos quieren, el anfitrión elige cuántas manos más.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Superficie {
    id: panel
    property bool votando: false
    property bool eligiendo: false      ///< se espera a que alguien elija las manos
    property bool eligesTu: false
    property string mensajeVoto: ""
    property string mensajeManos: ""
    signal votado(bool si)
    signal manosElegidas(int cuantas)
    tipo: "panel"
    radio: 15 * Tema.escala
    fuerzaHilo: 0.7
    visible: votando || eligiendo
    width: Math.min(430 * Tema.escala, (parent ? parent.width : 430) - 40 * Tema.escala)
    height: columna.height + 40 * Tema.escala
    onVisibleChanged: if (visible) entrada.restart()
    NumberAnimation { id: entrada; target: panel; property: "scale"; from: 0.92; to: 1; duration: 220; easing.type: Easing.OutBack }
    MouseArea { anchors.fill: parent }
    Column {
        id: columna
        anchors.centerIn: parent
        width: parent.width - 40 * Tema.escala
        spacing: 15 * Tema.escala
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: panel.votando ? panel.mensajeVoto : panel.mensajeManos
            color: Tema.colorTexto
            font.pixelSize: 19 * Tema.escala
            font.bold: true
            font.family: Tema.fuenteElegante
        }
        Row {
            visible: panel.votando
            width: parent.width
            spacing: 12 * Tema.escala
            BotonContorno {
                width: (parent.width - parent.spacing) / 2
                implicitHeight: 50 * Tema.escala
                text: Idioma.t("boton_no_terminar")
                onClicked: panel.votado(false)
            }
            BotonRelleno {
                width: (parent.width - parent.spacing) / 2
                implicitHeight: 50 * Tema.escala
                text: Idioma.t("boton_si_extender")
                onClicked: panel.votado(true)
            }
        }
        Row {
            visible: !panel.votando && panel.eligesTu
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14 * Tema.escala
            SelectorNumerico {
                id: manos
                anchors.verticalCenter: parent.verticalCenter
                valor: 10
                minimo: 1
                maximo: 500
            }
            BotonRelleno {
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: 50 * Tema.escala
                text: Idioma.t("boton_confirmar")
                onClicked: panel.manosElegidas(manos.valor)
            }
        }
    }
}
