// BandejaSuspendidas.qml — las cuentas suspendidas (dentro de PopupFuncionalidadesAdmin, solo PC):
// quién, por qué y hasta cuándo, para cambiar el plazo o levantarla. La primera fila sirve para
// suspender a alguien por su nombre, sin que haya denuncia.
// suspendidas = [{ accountId, username, motivo, desde, hasta (0 = siempre), sanciones }]
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

Item {
    id: bandeja
    property var suspendidas: []
    property string mensaje: ""      ///< Lo que falló, ya en el idioma del jugador.
    property int elegida: 0          ///< 0 = suspender a alguien; las cuentas, desde 1.
    property int dias: 1             ///< índice en "plazos"
    property string motivoNuevo: ""
    readonly property var plazos: [1, 7, 30, 0]     ///< días; 0 = para siempre
    readonly property var actual: elegida > 0 ? suspendidas[elegida - 1] || null : null
    /// dias: 0 = para siempre, -1 = levantarla.
    signal suspender(string username, string motivo, int dias)
    onSuspendidasChanged: elegida = Math.min(elegida, suspendidas.length)
    /// Al abrir: quien ya está suspendido primero, que es lo que se viene a mirar.
    function empezar() { elegida = suspendidas.length > 0 ? 1 : 0; dias = 1; motivoNuevo = ""; campoNombre.text = ""; }
    /// La recién suspendida, para enseñarla puesta.
    function hecha() { motivoNuevo = ""; campoNombre.text = ""; }
    implicitHeight: 400 * Tema.escala

    FilaBandeja {
        id: nueva
        width: 263 * Tema.escala
        icono: "prohibido"
        titulo: Idioma.t("admin_suspender_alguien")
        detalle: Idioma.t("admin_suspender_por_nombre")
        puesta: bandeja.elegida === 0
        onElegida: bandeja.elegida = 0
    }
    ListView {
        id: lista
        width: 265 * Tema.escala
        anchors.top: nueva.bottom
        anchors.topMargin: 14 * Tema.escala
        anchors.bottom: parent.bottom
        clip: true
        spacing: 6 * Tema.escala
        model: bandeja.suspendidas
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: IndicadorFino {}
        delegate: FilaBandeja {
            required property var modelData
            required property int index
            width: lista.width - 2
            puesta: index + 1 === bandeja.elegida
            icono: "persona"
            titulo: modelData.username
            detalle: modelData.hasta === 0 ? Idioma.t("admin_siempre") : Idioma.fechaHora(modelData.hasta)
            onElegida: bandeja.elegida = index + 1
        }
    }
    component Linea: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        color: Tema.colorTextoTenue
        font.pixelSize: 16 * Tema.escala
        font.family: Tema.fuenteElegante
    }
    Item {
        anchors.left: nueva.right
        anchors.leftMargin: 22 * Tema.escala
        anchors.right: parent.right
        height: parent.height
        Column {
            width: parent.width
            spacing: 14 * Tema.escala
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: bandeja.actual ? bandeja.actual.username : Idioma.t("admin_suspender_alguien")
                color: Tema.colorOroTexto
                font.pixelSize: 21 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            MarcoHueco {
                visible: bandeja.actual !== null
                width: parent.width
                height: datos.height + 28 * Tema.escala
                Column {
                    id: datos
                    readonly property var d: bandeja.actual || ({ motivo: "otro", desde: 0, hasta: 0, sanciones: 0 })
                    x: 16 * Tema.escala
                    y: 14 * Tema.escala
                    width: parent.width - 32 * Tema.escala
                    spacing: 6 * Tema.escala
                    Linea {
                        color: Tema.colorTexto
                        font.pixelSize: 18 * Tema.escala
                        text: datos.d.hasta === 0 ? Idioma.t("admin_suspendida_siempre")
                                                  : Idioma.tf("admin_suspendida_hasta", [Idioma.fechaHora(datos.d.hasta)])
                    }
                    Linea { text: Idioma.tf("moderacion_motivo", [Idioma.t("motivo_" + datos.d.motivo)]) }
                    Linea { text: Idioma.tf("admin_suspendida_desde", [Idioma.fechaHora(datos.d.desde)]) }
                    Linea { visible: datos.d.sanciones > 0; text: Idioma.tf("admin_denuncia_antes", [datos.d.sanciones]) }
                }
            }
            CampoTexto {
                id: campoNombre
                visible: bandeja.actual === null
                width: parent.width
                font.pixelSize: 16 * Tema.escala
                placeholderText: activeFocus || length > 0 ? "" : Idioma.t("placeholder_username_destino")
            }
            SelectorMotivo {
                visible: bandeja.actual === null
                width: parent.width
                motivo: bandeja.motivoNuevo
                onElegido: (cual) => bandeja.motivoNuevo = cual
            }
            Linea {
                visible: bandeja.mensaje !== ""
                color: Tema.colorPeligroTexto
                text: bandeja.mensaje
            }
        }
        Column {
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 9 * Tema.escala
            BotonContorno {
                visible: bandeja.actual !== null
                width: parent.width
                text: Idioma.t("admin_levantar")
                onClicked: bandeja.suspender(bandeja.actual.username, "", -1)
            }
            Linea {
                visible: bandeja.actual !== null
                topPadding: 6 * Tema.escala
                font.pixelSize: 14 * Tema.escala
                text: Idioma.t("admin_nuevo_plazo")
            }
            Row {
                width: parent.width
                spacing: 9 * Tema.escala
                SelectorSegmentado {
                    id: plazo
                    width: parent.width - parent.spacing - aplicar.width
                    opciones: [Idioma.t("admin_1_dia"), Idioma.t("admin_7_dias"), Idioma.t("admin_30_dias"), Idioma.t("admin_siempre")]
                    seleccionado: bandeja.dias
                    onElegido: (indice) => bandeja.dias = indice
                }
                BotonContorno {
                    id: aplicar
                    width: 150 * Tema.escala
                    height: plazo.height
                    colorBorde: Tema.colorPeligro
                    enabled: bandeja.actual !== null || (campoNombre.text !== "" && bandeja.motivoNuevo !== "")
                    opacity: enabled ? 1 : 0.6
                    text: Idioma.t(bandeja.actual ? "admin_cambiar_plazo" : "admin_suspender")
                    onClicked: bandeja.suspender(bandeja.actual ? bandeja.actual.username : campoNombre.text,
                                                 bandeja.actual ? bandeja.actual.motivo : bandeja.motivoNuevo, bandeja.plazos[bandeja.dias])
                }
            }
        }
    }
}
