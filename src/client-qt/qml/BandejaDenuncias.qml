// BandejaDenuncias.qml — las denuncias por revisar (dentro de PopupFuncionalidadesAdmin, solo
// PC): a la izquierda la lista, a la derecha lo denunciado y qué hacer. Se enseña la copia que
// guardó el servidor al recibirla, no lo que la cuenta tenga ahora.
// denuncias = [{ id, accountId, username, que, motivo, nota, de, fecha, sanciones }]. Lo denunciado
// se pide al elegir cada una (pedir) y llega en contenidos[id] = { fotos, lineas }.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

Item {
    id: bandeja
    property var denuncias: []
    property var contenidos: ({})
    property int elegida: 0
    property int dias: 1            ///< índice en "plazos"
    readonly property var plazos: [1, 7, 30, 0]     ///< días; 0 = para siempre
    readonly property var actual: denuncias.length > 0 ? denuncias[Math.min(elegida, denuncias.length - 1)] : null
    /// hacer: "descartar", "avisar", "quitar" (la foto o el nombre) o "suspender" (con días).
    signal resolver(int id, string hacer, int dias)
    signal pedir(int id)
    onActualChanged: if (actual && actual.que !== "nombre" && contenidos[actual.id] === undefined) pedir(actual.id)
    onDenunciasChanged: elegida = Math.max(0, Math.min(elegida, denuncias.length - 1))
    implicitHeight: 400 * Tema.escala

    PantallaVacia {
        visible: bandeja.denuncias.length === 0
        anchors.centerIn: parent
        palo: "S"
        texto: Idioma.t("admin_sin_denuncias")
    }
    ListView {
        id: lista
        visible: bandeja.denuncias.length > 0
        width: 265 * Tema.escala
        height: parent.height
        clip: true
        spacing: 6 * Tema.escala
        model: bandeja.denuncias
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: IndicadorFino {}
        delegate: FilaBandeja {
            required property var modelData
            required property int index
            width: lista.width - 2
            puesta: index === bandeja.elegida
            icono: modelData.que === "foto" ? "persona" : modelData.que === "nombre" ? "lapiz" : "chat"
            titulo: modelData.username
            detalle: Idioma.t("motivo_" + modelData.motivo)
            onElegida: bandeja.elegida = index
        }
    }
    Item {
        id: detalle
        visible: bandeja.actual !== null
        readonly property var d: bandeja.actual || ({ que: "", motivo: "otro", nota: "", de: "", username: "", fecha: 0, sanciones: 0, id: 0 })
        readonly property var copia: bandeja.contenidos[d.id] || ({ fotos: [], lineas: null })
        anchors.left: lista.right
        anchors.leftMargin: 20 * Tema.escala
        anchors.right: parent.right
        height: parent.height
        Column {
            id: rotulos
            width: parent.width
            spacing: 2 * Tema.escala
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: Idioma.t("denuncia_" + (detalle.d.que || "foto")) + " · " + Idioma.t("motivo_" + detalle.d.motivo)
                color: Tema.colorOroTexto
                font.pixelSize: 18 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: Idioma.tf("admin_denuncia_de", [detalle.d.de, Idioma.fechaHora(detalle.d.fecha)])
                      + (detalle.d.sanciones > 0 ? "  ·  " + Idioma.tf("admin_denuncia_antes", [detalle.d.sanciones]) : "")
                color: Tema.colorTextoTenue
                font.pixelSize: 14 * Tema.escala
                font.family: Tema.fuenteElegante
            }
        }
        MarcoHueco {
            id: prueba
            anchors.top: rotulos.bottom
            anchors.topMargin: 10 * Tema.escala
            anchors.bottom: acciones.top
            anchors.bottomMargin: 12 * Tema.escala
            width: parent.width
            Row {
                id: copiaFoto
                visible: detalle.d.que === "foto"
                x: 14 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height - 28 * Tema.escala
                spacing: 12 * Tema.escala
                // La del avatar y la de su mesa, las que tenga.
                Repeater {
                    model: detalle.copia.fotos
                    delegate: Image {
                        required property string modelData
                        anchors.verticalCenter: parent.verticalCenter
                        height: copiaFoto.height
                        width: Math.min((prueba.width - 200 * Tema.escala) / detalle.copia.fotos.length,
                                        implicitHeight > 0 ? height * implicitWidth / implicitHeight : height)
                        fillMode: Image.PreserveAspectFit
                        source: modelData
                    }
                }
            }
            Flickable {
                id: texto
                anchors.fill: parent
                anchors.margins: 14 * Tema.escala
                anchors.leftMargin: copiaFoto.visible ? copiaFoto.width + 28 * Tema.escala : 14 * Tema.escala
                contentHeight: escrito.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: IndicadorFino {}
                Column {
                    id: escrito
                    width: texto.width
                    spacing: 10 * Tema.escala
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        visible: detalle.d.que !== "mensajes"
                        text: detalle.d.username
                        color: Tema.colorTexto
                        font.pixelSize: 22 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        visible: detalle.d.que === "mensajes" && detalle.copia.lineas !== null && detalle.copia.lineas.length === 0
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Idioma.t("admin_dicho_nada")
                        color: Tema.colorTextoTenue
                        font.pixelSize: 16 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                    Repeater {
                        model: detalle.d.que === "mensajes" ? ["chat", "mesa"] : []
                        delegate: Column {
                            id: grupo
                            required property string modelData
                            readonly property var suyas: (detalle.copia.lineas || []).filter((l) => l.sitio === modelData)
                            visible: suyas.length > 0
                            width: escrito.width
                            spacing: 3 * Tema.escala
                            Text {
                                text: Idioma.t("admin_dicho_" + grupo.modelData)
                                color: Tema.colorTextoTenue
                                font.pixelSize: 14 * Tema.escala
                                font.family: Tema.fuenteElegante
                            }
                            Repeater {
                                model: grupo.suyas
                                delegate: Text {
                                    required property var modelData
                                    width: grupo.width
                                    wrapMode: Text.WordWrap
                                    textFormat: Text.PlainText
                                    text: new Date(modelData.hora * 1000).toLocaleString(Qt.locale(Idioma.actual), "HH:mm") + "  " + modelData.texto
                                    color: Tema.colorTexto
                                    font.pixelSize: 16 * Tema.escala
                                    font.family: Tema.fuenteElegante
                                }
                            }
                        }
                    }
                    Text {
                        visible: detalle.d.nota !== ""
                        width: parent.width
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        text: "« " + detalle.d.nota + " »"
                        color: Tema.colorTextoTenue
                        font.pixelSize: 15 * Tema.escala
                        font.italic: true
                        font.family: Tema.fuenteElegante
                    }
                }
            }
        }
        Column {
            id: acciones
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 9 * Tema.escala
            Row {
                id: suaves
                width: parent.width
                spacing: 9 * Tema.escala
                readonly property int cuantas: detalle.d.que === "mensajes" ? 2 : 3
                readonly property real ancho: (width - (cuantas - 1) * spacing) / cuantas
                BotonContorno {
                    width: suaves.ancho
                    text: Idioma.t("admin_descartar")
                    onClicked: bandeja.resolver(detalle.d.id, "descartar", 0)
                }
                BotonContorno {
                    width: suaves.ancho
                    text: Idioma.t("admin_avisar")
                    onClicked: bandeja.resolver(detalle.d.id, "avisar", 0)
                }
                BotonContorno {
                    visible: detalle.d.que !== "mensajes"
                    width: suaves.ancho
                    text: Idioma.t(detalle.d.que === "foto" ? "admin_quitar_foto" : "admin_cambiar_nombre")
                    onClicked: bandeja.resolver(detalle.d.id, "quitar", 0)
                }
            }
            Row {
                width: parent.width
                spacing: 9 * Tema.escala
                SelectorSegmentado {
                    id: plazo
                    width: parent.width - parent.spacing - suspender.width
                    opciones: [Idioma.t("admin_1_dia"), Idioma.t("admin_7_dias"), Idioma.t("admin_30_dias"), Idioma.t("admin_siempre")]
                    seleccionado: bandeja.dias
                    onElegido: (indice) => bandeja.dias = indice
                }
                BotonContorno {
                    id: suspender
                    width: 130 * Tema.escala
                    height: plazo.height
                    colorBorde: Tema.colorPeligro
                    text: Idioma.t("admin_suspender")
                    onClicked: bandeja.resolver(detalle.d.id, "suspender", bandeja.plazos[bandeja.dias])
                }
            }
        }
    }
}
