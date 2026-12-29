// BannerVersionNueva.qml — aviso discreto y no bloqueante de que hay una
// versión más nueva publicada que la instalada (VersionChecker.hpp
// consulta la API de GitHub al arrancar, ver Main.qml). Mismo patrón visual
// que BannerInvitacionSala.qml, pero sin auto-descarte por tiempo -- es
// información de cortesía, no algo urgente que deba desaparecer solo.
pragma ComponentBehavior: Bound
import QtQuick

Superficie {
    tipo: "panel"
    colorHilo: Tema.colorAccent
    id: banner
    property string versionRemota: ""
    property string urlRelease: ""

    /// Muestra el banner con los datos de la versión detectada -- mismo
    /// patrón que BannerInvitacionSala.mostrar(). Sin auto-descarte: es
    /// información de cortesía, no algo urgente que deba desaparecer solo.
    function mostrar(version, url) {
        banner.versionRemota = version;
        banner.urlRelease = url;
        banner.visible = true;
    }

    visible: false

    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.topMargin: 16 * Tema.escala
    z: 200
    transform: Translate { id: bajada }
    onVisibleChanged: if (visible) entrada.restart()
    NumberAnimation { id: entrada; target: bajada; property: "y"; from: -banner.height - 20 * Tema.escala; to: 0; duration: 280; easing.type: Easing.OutCubic }
    width: Math.min(440 * Tema.escala, (parent ? parent.width : 440) - 40 * Tema.escala)
    height: filaBanner.height + 24 * Tema.escala
    radius: 13 * Tema.escala

    Row {
        id: filaBanner
        anchors.centerIn: parent
        width: parent.width - 32 * Tema.escala
        spacing: 12 * Tema.escala

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 12 * Tema.escala - botonesBanner.width
            wrapMode: Text.WordWrap
            text: Idioma.tf("etiqueta_version_nueva_banner", [banner.versionRemota])
            color: Tema.colorTexto
            font.family: Tema.fuenteElegante
            font.pixelSize: 17 * Tema.escala
        }
        Row {
            id: botonesBanner
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8 * Tema.escala
            BotonRelleno {
                text: Idioma.t("boton_ver")
                onClicked: {
                    if (banner.urlRelease !== "") Qt.openUrlExternally(banner.urlRelease);
                }
            }
            BotonContorno {
                text: Idioma.t("boton_descartar")
                onClicked: banner.visible = false
            }
        }
    }
}
