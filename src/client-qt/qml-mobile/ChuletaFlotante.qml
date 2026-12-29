// ChuletaFlotante.qml — ranking de manos de póker, en un Popup flotante
// (a diferencia del acordeón inline de escritorio) — pedido explícito: en
// una pantalla más pequeña, un acordeón dentro del propio cajón de
// ajustes competiría por el mismo espacio ya justo. Mismo patrón que
// CampoEmergente: Popup normal de Qt Quick Controls, se registra en
// EstadoOverlays para que el gesto de atrás la cierre sin código especial.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

PopupRoyal {
    id: chuletaFlotante

    modal: true
    focus: true
    x: (parent.width - width) / 2
    y: (parent.height - height) / 2
    width: Math.min(parent.width - 24 * Tema.escala, 760 * Tema.escala)
    padding: 18 * Tema.escala
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside



    contentItem: Column {
        spacing: 10 * Tema.escala
        CabeceraPopup {
            id: cabecera
            width: chuletaFlotante.availableWidth
            texto: Idioma.t("chuleta_titulo")
            onCerrar: chuletaFlotante.close()
        }
        Flickable {
            width: chuletaFlotante.availableWidth
            height: Math.min(rejilla.height, (chuletaFlotante.parent ? chuletaFlotante.parent.height : 400) - 24 * Tema.escala - 2 * chuletaFlotante.padding - cabecera.height - 10 * Tema.escala)
            contentHeight: rejilla.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: IndicadorFino {}
            Grid {
                id: rejilla
                width: parent.width
                columns: 2
                flow: Grid.TopToBottom
                rows: 5
                columnSpacing: 18 * Tema.escala
                rowSpacing: 5 * Tema.escala
                Repeater {
                    model: [
                        { clave: "combo_escalera_real", cartas: ["AS", "KS", "QS", "JS", "TS"] },
                        { clave: "combo_escalera_color", cartas: ["9H", "8H", "7H", "6H", "5H"] },
                        { clave: "combo_poker", cartas: ["KS", "KH", "KD", "KC", "5S"] },
                        { clave: "combo_full_house", cartas: ["JS", "JH", "JD", "4C", "4S"] },
                        { clave: "combo_color", cartas: ["AC", "JC", "8C", "6C", "2C"] },
                        { clave: "combo_escalera", cartas: ["TS", "9H", "8D", "7C", "6S"] },
                        { clave: "combo_trio", cartas: ["7S", "7H", "7D", "KC", "2S"] },
                        { clave: "combo_doble_pareja", cartas: ["QS", "QH", "9D", "9C", "4S"] },
                        { clave: "combo_pareja", cartas: ["TS", "TH", "KD", "6C", "2S"] },
                        { clave: "combo_carta_alta", cartas: ["AS", "JH", "8D", "6C", "3S"] }
                    ]
                    delegate: Item {
                        id: mano
                        required property var modelData
                        required property int index
                        width: (rejilla.width - rejilla.columnSpacing) / 2
                        height: 49 * Tema.escala
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: cartas.left
                            anchors.rightMargin: 8 * Tema.escala
                            wrapMode: Text.WordWrap
                            text: (mano.index + 1) + ". " + Idioma.t(mano.modelData.clave)
                            color: mano.index < 3 ? Tema.colorOroTexto : Tema.colorTexto
                            font.pixelSize: 16.5 * Tema.escala
                            font.bold: true
                            font.family: Tema.fuenteElegante
                        }
                        Row {
                            id: cartas
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3 * Tema.escala
                            Repeater {
                                model: mano.modelData.cartas
                                delegate: Carta {
                                    required property string modelData
                                    codigo: modelData
                                    width: 33 * Tema.escala
                                    height: 47 * Tema.escala
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
