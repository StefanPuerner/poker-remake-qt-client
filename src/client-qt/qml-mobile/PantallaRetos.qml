// PantallaRetos.qml — a la izquierda lo de hoy (reto diario y racha), a la derecha la
// escalera. Todo a la vista: antes eran tres pestañas para tres cosas pequeñas.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: retos
    /// Peldaños: codigo, nombre, descripcion, treboles, xp, rareza, decoracionNombre,
    /// disponible, pendiente (ganado sin reclamar), completado, guardado.
    property var escalera: []
    /// La de la temporada en curso (vacía si no hay): los mismos campos más "premio" (código).
    property var escaleraTemporada: []
    property string temaTemporada: ""
    property string quedaTemporada: ""
    property bool verTemporada: false
    readonly property bool _deTemporada: verTemporada && escaleraTemporada.length > 0
    property var diario: null       ///< el de hoy, con pendiente y guardado
    property bool diarioCobrado: false
    property string nombreManana: ""
    property int rachaDias: 0
    property bool rachaCobrada: false
    property bool puedeReclamar: false
    property bool permiteLocal: true
    property int treboles: -1
    property string mensaje: ""
    property var colorRareza: null
    signal jugar(var reto, bool continuar)
    signal reclamar(string codigo)
    signal reclamarDiario()
    signal cobrarRacha()
    signal atras()
    signal abrirAjustes()

    /// "Reto 3 · Cara a cara" -> "Cara a cara": el número ya va en la medalla.
    function corto(nombre) { return nombre.split(" · ").pop(); }

    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        textoCentro: Idioma.t("titulo_torneos")
        treboles: retos.treboles
        onAtras: retos.atras()
        onAbrirAjustes: retos.abrirAjustes()
    }

    component Premio: Row {
        id: premio
        property int treboles: 0
        property string resto: ""
        spacing: 4 * Tema.escala
        Text {
            text: premio.treboles
            color: Tema.colorOroTexto
            font.pixelSize: 15 * Tema.escala
            font.bold: true
            font.family: Tema.fuenteElegante
        }
        IconoTrebol {
            anchors.verticalCenter: parent.verticalCenter
            width: 13 * Tema.escala
            height: width
            colorTrebol: Tema.colorOroTexto
        }
        Text {
            text: premio.resto
            color: Tema.colorTextoTenue
            font.pixelSize: 14 * Tema.escala
            font.family: Tema.fuenteElegante
        }
    }

    // ── Izquierda ────────────────────────────────────────────────────────
    Flickable {
        id: hoy
        anchors.left: parent.left
        anchors.leftMargin: 12 * Tema.escala
        anchors.top: barra.bottom
        anchors.bottom: parent.bottom
        width: Math.min(retos.width * 0.40, 420 * Tema.escala)
        contentHeight: columnaHoy.height + 24 * Tema.escala
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: columnaHoy
            y: 10 * Tema.escala
            width: hoy.width - 2
            spacing: 11 * Tema.escala
            Superficie {
                visible: retos.diario !== null
                width: parent.width
                height: cuerpoDiario.height + 28 * Tema.escala
                tipo: "panel"
                radio: 14 * Tema.escala
                fuerzaHilo: 0.7
                Column {
                    id: cuerpoDiario
                    anchors.centerIn: parent
                    width: parent.width - 32 * Tema.escala
                    spacing: 7 * Tema.escala
                    Item {
                        width: parent.width
                        height: rotuloHoy.height
                        Text {
                            id: rotuloHoy
                            text: Idioma.t("retos_hoy")
                            color: Tema.colorOroTexto
                            font.pixelSize: 15 * Tema.escala
                            font.bold: true
                            font.family: Tema.fuenteElegante
                        }
                        Premio { anchors.right: parent.right; treboles: retos.diario ? retos.diario.treboles : 0 }
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: retos.diario ? retos.diario.nombre : ""
                        color: Tema.colorTexto
                        font.pixelSize: 23 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: retos.diario ? retos.diario.descripcion : ""
                        color: Tema.colorTextoTenue
                        lineHeight: 0.95
                        font.pixelSize: 15 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                    BotonRelleno {
                        visible: !retos.diarioCobrado
                        width: parent.width
                        implicitHeight: Math.max(Tema.tamanoMinTactil, 48 * Tema.escala)
                        tamanoTexto: 18 * Tema.escala
                        enabled: retos.diario !== null && (retos.diario.pendiente ? retos.puedeReclamar : retos.permiteLocal)
                        text: retos.diario === null ? "" : retos.diario.pendiente
                            ? Idioma.t(retos.puedeReclamar ? "portada_reclamar" : "boton_reclamar_necesita_conexion")
                            : Idioma.t(retos.diario.guardado ? "boton_continuar_reto" : "boton_jugar")
                        onClicked: retos.diario.pendiente ? retos.reclamarDiario() : retos.jugar(retos.diario, retos.diario.guardado)
                    }
                    Text {
                        visible: retos.nombreManana !== ""
                        width: parent.width
                        horizontalAlignment: retos.diarioCobrado ? Text.AlignLeft : Text.AlignHCenter
                        text: Idioma.tf(retos.diarioCobrado ? "retos_hecho_manana" : "retos_manana", [retos.nombreManana])
                        color: retos.diarioCobrado ? Tema.colorOroTexto : Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                }
            }
            Superficie {
                width: parent.width
                height: cuerpoRacha.height + 26 * Tema.escala
                tipo: "panel"
                radio: 14 * Tema.escala
                Column {
                    id: cuerpoRacha
                    anchors.centerIn: parent
                    width: parent.width - 32 * Tema.escala
                    spacing: 9 * Tema.escala
                    Item {
                        width: parent.width
                        height: Math.max(tituloRacha.height, botonRacha.height)
                        Text {
                            id: tituloRacha
                            anchors.verticalCenter: parent.verticalCenter
                            text: Idioma.tf("portada_racha", [Math.max(1, retos.rachaDias + (retos.rachaCobrada ? 0 : 1))])
                            color: Tema.colorTexto
                            font.pixelSize: 18 * Tema.escala
                            font.bold: true
                            font.family: Tema.fuenteElegante
                        }
                        BotonContorno {
                            id: botonRacha
                            anchors.right: parent.right
                            implicitHeight: 40 * Tema.escala
                            sinSombra: true
                            enabled: !retos.rachaCobrada && retos.puedeReclamar
                            text: retos.rachaCobrada ? Idioma.t("portada_recogido") : Idioma.tf("portada_recoger", [retos.rachaDias === 6 ? 20 : 3])
                            onClicked: retos.cobrarRacha()
                        }
                    }
                    RachaSemanal {
                        dias: retos.rachaDias
                        cobradaHoy: retos.rachaCobrada
                        conPremio: true
                        spacing: 5 * Tema.escala
                        lado: Math.min(44 * Tema.escala, (cuerpoRacha.width - 6 * spacing) / 7)
                    }
                }
            }
        }
    }

    // ── Derecha: la escalera ─────────────────────────────────────────────
    SelectorSegmentado {
        id: cual
        visible: retos.escaleraTemporada.length > 0
        anchors.left: lista.left
        anchors.right: lista.right
        anchors.top: barra.bottom
        anchors.topMargin: 10 * Tema.escala
        width: lista.width
        opciones: [Idioma.t("tab_retos_escalera"), Temporadas.nombreCorto(retos.temaTemporada) + " · " + retos.quedaTemporada]
        avisos: [retos.escalera.some(r => r.pendiente && !r.completado), retos.escaleraTemporada.some(r => r.pendiente)]
        seleccionado: retos._deTemporada ? 1 : 0
        onElegido: (indice) => { retos.verTemporada = indice === 1; lista.positionViewAtBeginning(); }
    }
    ListView {
        id: lista
        anchors.left: hoy.right
        anchors.leftMargin: 12 * Tema.escala
        anchors.right: parent.right
        anchors.rightMargin: 12 * Tema.escala
        anchors.top: cual.visible ? cual.bottom : barra.bottom
        anchors.bottom: parent.bottom
        clip: true
        topMargin: 10 * Tema.escala
        bottomMargin: 12 * Tema.escala
        spacing: 8 * Tema.escala
        model: retos._deTemporada ? retos.escaleraTemporada : retos.escalera
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: IndicadorFino {}
        header: Column {
            width: lista.width
            bottomPadding: retos.mensaje !== "" || !retos.permiteLocal ? 8 * Tema.escala : 0
            spacing: 6 * Tema.escala
            AvisoError {
                visible: retos.mensaje !== ""
                texto: retos.mensaje
                colorHilo: Tema.colorAccent
                anchoMaximo: lista.width
            }
            Text {
                visible: !retos.permiteLocal
                width: parent.width
                wrapMode: Text.WordWrap
                text: Idioma.t("retos_solo_en_la_app")
                color: Tema.colorTextoTenue
                font.pixelSize: 14 * Tema.escala
            }
        }
        delegate: Superficie {
            id: peldano
            required property var modelData
            required property int index
            readonly property string premio: modelData.premio || ""
            readonly property color metal: retos._deTemporada ? Temporadas.datos(retos.temaTemporada).color : retos.colorRareza ? retos.colorRareza(modelData.rareza) : Tema.colorAccent
            width: lista.width - 2
            height: Math.max(84 * Tema.escala, textos.height + 22 * Tema.escala)
            tipo: "panel"
            radio: 13 * Tema.escala
            colorHilo: modelData.completado ? metal : Tema.colorAccent
            fuerzaHilo: modelData.completado ? 0.8 : modelData.disponible ? 0.45 : 0.18
            AroMetal {
                id: medalla
                x: 14 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                width: 52 * Tema.escala
                height: width
                interior: 0.80
                claro: Qt.lighter(peldano.metal, 1.35)
                medio: peldano.metal
                oscuro: Qt.darker(peldano.metal, 2.4)
                opacity: peldano.modelData.disponible ? 1 : 0.4
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.80
                    height: width
                    radius: width / 2
                    color: peldano.modelData.completado ? peldano.metal : Qt.darker(Tema.colorPanel, 1.5)
                    Text {
                        visible: !peldano.modelData.completado
                        anchors.centerIn: parent
                        text: String(peldano.index + 1)
                        color: Qt.lighter(peldano.metal, 1.3)
                        font.pixelSize: 22 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    IconoLinea {
                        visible: peldano.modelData.completado
                        anchors.centerIn: parent
                        width: parent.width * 0.62
                        height: width
                        nombre: "hecho"
                        color: "#1E140A"
                    }
                }
            }
            Column {
                id: textos
                anchors.left: medalla.right
                anchors.leftMargin: 14 * Tema.escala
                anchors.right: regalo.visible ? regalo.left : botones.left
                anchors.rightMargin: 12 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                opacity: peldano.modelData.disponible ? 1 : 0.6
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: retos.corto(peldano.modelData.nombre)
                    color: Tema.colorTexto
                    font.pixelSize: 19 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: peldano.modelData.disponible ? peldano.modelData.descripcion : Idioma.t("error_reto_orden")
                    color: Tema.colorTextoTenue
                    lineHeight: 0.93
                    font.pixelSize: 14 * Tema.escala
                    font.family: Tema.fuenteElegante
                }
                Text {
                    visible: peldano.premio !== ""
                    width: parent.width
                    elide: Text.ElideRight
                    text: Temporadas.nombreObjeto(peldano.premio) + (peldano.index === 4 ? "  " + Idioma.t("sufijo_mas_titulo") : "")
                    color: Tema.colorOroTexto
                    font.pixelSize: 15 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Premio {
                    visible: peldano.premio === ""
                    treboles: peldano.modelData.treboles
                    resto: peldano.modelData.xp === 0 ? Idioma.t("nombre_treboles")
                         : Idioma.tf("etiqueta_xp_valor", [peldano.modelData.xp]) + "  " + Idioma.t("sufijo_mas_titulo")
                           + (peldano.modelData.decoracionNombre !== "" ? "  " + Idioma.tf("etiqueta_mas_decoracion", [peldano.modelData.decoracionNombre]) : "")
                }
            }
            PiezaTemporada {
                id: regalo
                visible: peldano.premio !== ""
                codigo: peldano.premio
                anchors.right: botones.left
                anchors.rightMargin: 10 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                width: 74 * Tema.escala
                height: 62 * Tema.escala
                opacity: peldano.modelData.disponible ? 1 : 0.5
            }
            Column {
                id: botones
                anchors.right: parent.right
                anchors.rightMargin: 13 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                width: 108 * Tema.escala
                visible: peldano.modelData.disponible
                readonly property bool porReclamar: peldano.modelData.pendiente && !peldano.modelData.completado
                spacing: 4 * Tema.escala
                BotonRelleno {
                    visible: botones.porReclamar
                    width: parent.width
                    implicitHeight: 42 * Tema.escala
                    padding: 4
                    enabled: retos.puedeReclamar
                    text: Idioma.t("portada_reclamar")
                    onClicked: retos.reclamar(peldano.modelData.codigo)
                }
                BotonContorno {
                    visible: !botones.porReclamar
                    width: parent.width
                    implicitHeight: 42 * Tema.escala
                    padding: 4
                    enabled: retos.permiteLocal
                    text: Idioma.t(peldano.modelData.guardado ? "boton_continuar_reto" : peldano.modelData.completado ? "retos_repetir" : "boton_jugar")
                    onClicked: retos.jugar(peldano.modelData, peldano.modelData.guardado)
                }
                BotonContorno {   // con partida a medias, empezar de cero
                    visible: peldano.modelData.guardado
                    width: parent.width
                    implicitHeight: 34 * Tema.escala
                    padding: 2
                    tamanoTexto: 13 * Tema.escala
                    sinSombra: true
                    enabled: retos.permiteLocal
                    text: Idioma.t("enlace_empezar_de_nuevo")
                    onClicked: retos.jugar(peldano.modelData, false)
                }
            }
        }
    }
}
