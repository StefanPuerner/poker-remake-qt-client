// PopupSala.qml (móvil) -- pantalla previa de una sala de la lista (2026-10-03, modo
// espectador): al tocar la tarjeta se ve la sala y se elige entre sentarse
// ("Unirse") o solo mirar ("Observar"). No conecta por sí mismo: emite la
// elección y Main.qml llama a NetworkClient con los datos de la cuenta.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

PopupRoyal {
    id: popup
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(440 * Tema.escala, (parent ? parent.width : 440) - 40 * Tema.escala)
    padding: 20 * Tema.escala

    property string salaId: ""
    property string nombreSala: ""
    property int conectados: 0
    property int esperados: 0
    readonly property bool espectadorDisponible: true

    signal unirse(string salaId)
    signal observar(string salaId)

    function abrir(id, nombre, conectadosActuales, esperadosTotales) {
        popup.salaId = id;
        popup.nombreSala = nombre;
        popup.conectados = conectadosActuales;
        popup.esperados = esperadosTotales;
        popup.open();
    }


    contentItem: Column {
        width: popup.availableWidth
        spacing: 14 * Tema.escala

        CabeceraPopup {
            width: parent.width
            texto: popup.nombreSala !== "" ? popup.nombreSala : popup.salaId
            onCerrar: popup.close()
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: Idioma.tf(popup.conectados < popup.esperados ? "sala_hay_sitio" : "sala_completa", [popup.conectados, popup.esperados])
            color: Tema.colorTexto
            font.pixelSize: 17 * Tema.escala
            font.family: Tema.fuenteElegante
        }
        Row {
            width: parent.width
            spacing: 12 * Tema.escala
            BotonContorno {
                visible: popup.espectadorDisponible
                width: (parent.width - parent.spacing) / 2
                implicitHeight: 50 * Tema.escala
                text: Idioma.t("boton_observar")
                onClicked: { popup.observar(popup.salaId); popup.close(); }
            }
            BotonRelleno {
                width: (parent.width - parent.spacing) / 2
                implicitHeight: 50 * Tema.escala
                text: Idioma.t("boton_unirse")
                enabled: popup.conectados < popup.esperados
                onClicked: { popup.unirse(popup.salaId); popup.close(); }
            }
        }
    }
}
