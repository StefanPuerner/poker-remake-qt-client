// PopupSonidos.qml — ventana flotante para ajustar el volumen y qué grupos de
// sonido suenan. Antes esto era una lista fija dentro de Ajustes (volumen + 6
// interruptores de grupo) que se desplegaba entera con el interruptor general
// encendido y dejaba el resto del panel muy apretado (pedido explícito del
// usuario, 2026-09-22); ahora Ajustes solo tiene el interruptor general y un
// botón que abre esto -- mismo criterio ya usado para los temas de color
// (PopupTemas.qml), registro en EstadoOverlays para el gesto de atrás incluido.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import PokerQuickMobile

PopupRoyal {
    id: popup
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    padding: 20 * Tema.escala
    width: Math.min(640 * Tema.escala, (parent ? parent.width : 640) - 32 * Tema.escala)

    // Volumen y grupos silenciados viven en "ventana" (Main.qml) -- esto solo
    // los refleja y pide cambios por señal, mismo esquema que PopupTapete.
    property real volumen: 0.8
    property string sonidosSilenciados: ""
    // Diagnóstico (bancoSonidos, solo móvil -- ver el comentario original en
    // Main.qml sobre el mezclador de Android): cuántas mezclas cargaron, con
    // error, y cuántas han sonado, más un botón para probar una de verdad.
    property int diagListos: 0
    property int diagErrores: 0
    property int diagReproducidos: 0
    signal volumenCambiado(real valor)
    signal grupoAlternado(string grupo)
    signal probarSonido()

    function abrir() { popup.open(); }
    function grupoSilenciado(grupo) {
        return popup.sonidosSilenciados.split(",").indexOf(grupo) >= 0;
    }


    contentItem: Column {
        spacing: 8 * Tema.escala
        CabeceraPopup {
            width: popup.availableWidth
            texto: Idioma.t("sonidos_titulo")
            onCerrar: popup.close()
        }
        Row {
            width: popup.availableWidth
            spacing: 12 * Tema.escala
            Text {
                id: rotuloVolumen
                anchors.verticalCenter: parent.verticalCenter
                text: Idioma.t("ajustes_sonidos_volumen")
                color: Tema.colorTexto
                font.pixelSize: 16 * Tema.escala
                font.family: Tema.fuenteElegante
            }
            Deslizador {
                width: parent.width - rotuloVolumen.width - botonProbar.width - 2 * parent.spacing
                anchors.verticalCenter: parent.verticalCenter
                paso: 0.05
                valor: popup.volumen
                onMovido: (valor) => popup.volumenCambiado(valor)
            }
            BotonContorno {
                id: botonProbar
                anchors.verticalCenter: parent.verticalCenter
                text: Idioma.t("ajustes_sonidos_probar")
                onClicked: popup.probarSonido()
            }
        }
        Text {
            // Solo cuando algo falla: si todo está cargado no aporta nada.
            visible: popup.diagErrores > 0
            width: popup.availableWidth
            wrapMode: Text.WordWrap
            text: Idioma.tf("ajustes_sonidos_diagnostico", [popup.diagListos, popup.diagErrores, popup.diagReproducidos])
            color: Tema.colorPeligroTexto
            font.pixelSize: 14 * Tema.escala
        }
        Grid {
            id: grupos
            width: popup.availableWidth
            columns: 2
            columnSpacing: 26 * Tema.escala
            rowSpacing: 2 * Tema.escala
            Repeater {
                model: ["cartas", "fichas", "allin", "resultado", "retirarse", "turno"]
                delegate: FilaAjuste {
                    required property string modelData
                    width: (grupos.width - grupos.columnSpacing) / 2
                    texto: Idioma.t("sonido_grupo_" + modelData)
                    activo: !popup.grupoSilenciado(modelData)
                    onAlternado: popup.grupoAlternado(modelData)
                }
            }
        }
    }
}
