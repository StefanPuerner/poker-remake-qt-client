// BannerInvitacionSala.qml (móvil) — mismo rol que el de escritorio (ver
// src/client-qt/qml/BannerInvitacionSala.qml): aviso de que un amigo te
// invitó a su sala, anclado a nivel de ventana raíz.
pragma ComponentBehavior: Bound
import QtQuick

Superficie {
    tipo: "panel"
    colorHilo: Tema.colorAccent
    id: banner
    property int fromAccountId: -1
    property string fromUsername: ""
    property string salaId: ""
    property string codigo: ""
    property string nombreSala: ""
    signal unirse(string salaId, string codigo)

    function mostrar(from, username, sala, cod, nombre) {
        banner.fromAccountId = from;
        banner.fromUsername = username;
        banner.salaId = sala;
        banner.codigo = cod;
        banner.nombreSala = nombre;
        banner.visible = true;
        temporizadorAutoDescarte.restart();
    }

    visible: false
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.topMargin: 12 * Tema.escala
    z: 200
    transform: Translate { id: bajada }
    onVisibleChanged: if (visible) entrada.restart()
    NumberAnimation { id: entrada; target: bajada; property: "y"; from: -banner.height - 20 * Tema.escala; to: 0; duration: 280; easing.type: Easing.OutCubic }
    width: Math.min(460 * Tema.escala, (parent ? parent.width : 460) - 32 * Tema.escala)
    height: columnaBanner.height + 28 * Tema.escala
    radius: 13 * Tema.escala

    Timer {
        id: temporizadorAutoDescarte
        interval: 20000
        onTriggered: banner.visible = false
    }

    Column {
        id: columnaBanner
        anchors.centerIn: parent
        width: parent.width - 32 * Tema.escala
        spacing: 8 * Tema.escala

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: Idioma.tf("etiqueta_invitacion_sala", [banner.fromUsername]) +
                  (banner.nombreSala !== "" ? " (" + banner.nombreSala + ")" : "")
            color: Tema.colorTexto
            font.family: Tema.fuenteElegante
            font.pixelSize: 17 * Tema.escala
        }
        Row {
            anchors.right: parent.right
            spacing: 8 * Tema.escala
            BotonRelleno {
                text: Idioma.t("boton_unirse")
                onClicked: {
                    banner.unirse(banner.salaId, banner.codigo);
                    banner.visible = false;
                }
            }
            BotonContorno {
                text: Idioma.t("boton_descartar")
                onClicked: banner.visible = false
            }
        }
    }
}
