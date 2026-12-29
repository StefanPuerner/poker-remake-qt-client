// PantallaRanking.qml — el podio a la izquierda, siempre a la vista, y el resto de la
// tabla a la derecha. Los puestos que aún no ha ganado nadie se ven libres: al empezar una
// temporada lo están los tres. Tu fila va marcada y la lista se abre en ella.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: ranking
    /// Los que ya tienen puesto en el podio (de cero a tres) y los demás.
    property var podio: []
    property var resto
    property int orden: 2           ///< 0 victorias, 1 ratio, 2 puntos de la temporada
    /// redcliente.temporada, o null con un servidor que no las tiene.
    property var temporada: null
    property real ahora: 0
    property bool conCuenta: false
    readonly property bool enTemporada: orden === 2 && temporada !== null
    property string yo: ""
    property var tituloDe: null     ///< function(codigo) -> nombre o ""
    signal ordenElegido(int indice)
    signal verTemporada()
    signal verPerfil(int accountId)
    signal atras()
    signal abrirAjustes()

    function valorDe(f) {
        return orden === 2 ? Idioma.num(f.elo) : orden === 1 ? Math.round(100 * f.partidasGanadas / Math.max(1, f.partidasJugadas)) + " %" : Idioma.num(f.partidasGanadas);
    }
    /// Lleva la lista a tu fila; si estás en el podio o no sales, al principio.
    function irAMi() {
        for (var i = 0; i < resto.count; i++)
            if (resto.get(i).username.toLowerCase() === yo.toLowerCase()) { lista.positionViewAtIndex(i, ListView.Center); return; }
        lista.positionViewAtBeginning();
    }

    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        textoCentro: Idioma.t("titulo_ranking_global")
        onAtras: ranking.atras()
        onAbrirAjustes: ranking.abrirAjustes()
        BotonIcono {
            width: 42 * Tema.escala
            icono: "info"
            descripcion: Idioma.t("popup_ranking_titulo")
            onClicked: explicacion.open()
        }
    }
    PopupRoyal {
        id: explicacion
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        width: Math.min(560 * Tema.escala, (parent ? parent.width : 560) - 32 * Tema.escala)
        padding: 22 * Tema.escala
        contentItem: Column {
            spacing: 9 * Tema.escala
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: Idioma.t("popup_ranking_titulo")
                color: Tema.colorTexto
                font.pixelSize: 20 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Repeater {
                model: 4
                delegate: Text {
                    required property int index
                    width: parent ? parent.width : 0
                    wrapMode: Text.WordWrap
                    text: Idioma.t("popup_ranking_texto" + (index + 1))
                    color: Tema.colorTextoTenue
                    font.pixelSize: 15 * Tema.escala
                    font.family: Tema.fuenteElegante
                }
            }
        }
    }

    // ── Podio ────────────────────────────────────────────────────────────
    Superficie {
        id: panelPodio
        tipo: "panel"
        radio: 14 * Tema.escala
        anchors.left: parent.left
        anchors.top: barra.bottom
        anchors.bottom: parent.bottom
        anchors.margins: 12 * Tema.escala
        anchors.topMargin: 10 * Tema.escala
        width: Math.min(ranking.width * 0.44, 560 * Tema.escala)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14 * Tema.escala
            spacing: 4 * Tema.escala
            Repeater {
                model: [1, 0, 2]
                delegate: Item {
                    id: puesto
                    required property int modelData
                    readonly property var fila: ranking.podio[modelData] || null
                    readonly property color metal: ["#E3B04B", "#B9C1C9", "#C27C4A"][modelData]
                    readonly property real tam: (modelData === 0 ? 72 : 56) * Tema.escala
                    width: (panelPodio.width - 28 * Tema.escala) / 3
                    height: panelPodio.height - 24 * Tema.escala
                    // Pedestal de su metal.
                    Superficie {
                        id: pedestal
                        opacity: puesto.fila ? 1 : 0.5
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 8 * Tema.escala
                        height: Math.max(46 * Tema.escala, parent.height * [0.32, 0.24, 0.18][puesto.modelData])
                        tipo: "oro"
                        colorMetal: puesto.metal
                        radio: 8 * Tema.escala
                        Column {
                            anchors.centerIn: parent
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: puesto.modelData + 1
                                color: "#1E140A"
                                font.pixelSize: (puesto.modelData === 0 ? 30 : 23) * Tema.escala
                                font.bold: true
                                font.family: Tema.fuenteElegante
                            }
                        }
                    }
                    Text {
                        id: valor
                        anchors.bottom: pedestal.top
                        anchors.bottomMargin: 5 * Tema.escala
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: puesto.fila ? Idioma.tf(["podio_stat_victorias", "podio_stat_ratio", "podio_stat_elo"][ranking.orden],
                                                     [ranking.valorDe(puesto.fila).toString().replace(" %", "")]) : ""
                        color: Tema.colorOroTexto
                        font.pixelSize: 15 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        id: titulo
                        anchors.bottom: valor.top
                        visible: text !== ""
                        height: text !== "" ? Math.ceil(font.pixelSize * 1.35) : 0
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: puesto.fila && ranking.tituloDe ? ranking.tituloDe(puesto.fila.titulo || "") : ""
                        color: Tema.colorTextoTenue
                        font.pixelSize: 13 * Tema.escala
                        font.italic: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        id: nombre
                        anchors.bottom: titulo.top
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: puesto.fila ? puesto.fila.username : Idioma.t("podio_libre")
                        color: puesto.fila ? Tema.colorTexto : Tema.colorTextoTenue
                        font.pixelSize: (puesto.modelData === 0 ? 20 : 17) * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    // Sin dueño: el hueco del avatar, en su metal.
                    Rectangle {
                        visible: puesto.fila === null
                        anchors.centerIn: avatar
                        width: puesto.tam
                        height: width
                        radius: width / 2
                        color: Qt.rgba(0, 0, 0, 0.22)
                        border.width: Math.max(1, 2 * Tema.escala)
                        border.color: Tema.conAlfa(puesto.metal, 0.55)
                        PaloIcono {
                            anchors.centerIn: parent
                            width: parent.width * 0.42
                            height: width
                            opacity: 0.45
                            letraPalo: ranking.enTemporada ? Temporadas.datos(ranking.temporada.tema).palo : "S"
                            colorPalo: puesto.metal
                        }
                    }
                    Avatar {
                        id: avatar
                        visible: puesto.fila !== null
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: nombre.top
                        anchors.bottomMargin: 14 * Tema.escala
                        tamano: puesto.tam
                        letra: puesto.fila ? puesto.fila.username.charAt(0).toUpperCase() : ""
                        accountId: puesto.fila ? parseInt(puesto.fila.accountId) : 0
                        marco: puesto.fila ? Tema.marcoPorPartidasGanadas(puesto.fila.partidasGanadas, puesto.fila.tieneMarcoBasico) : ""
                        textura: puesto.fila ? puesto.fila.textura : ""
                        efecto: puesto.fila ? puesto.fila.efecto : ""
                        decoracionLateral1: puesto.fila ? puesto.fila.decoracionLateral1 : ""
                        decoracionLateral2: puesto.fila ? puesto.fila.decoracionLateral2 : ""
                        decoracionSuperior: puesto.fila ? puesto.fila.decoracionSuperior : ""
                        acabadoLateral1: puesto.fila ? puesto.fila.acabadoLateral1 : ""
                        acabadoLateral2: puesto.fila ? puesto.fila.acabadoLateral2 : ""
                        acabadoSuperior: puesto.fila ? puesto.fila.acabadoSuperior : ""
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (puesto.fila) ranking.verPerfil(parseInt(puesto.fila.accountId))
                    }
                }
            }
        }
    }

    // ── La tabla ─────────────────────────────────────────────────────────
    SelectorSegmentado {
        id: pestanas
        anchors.left: panelPodio.right
        anchors.right: parent.right
        anchors.top: barra.bottom
        anchors.margins: 12 * Tema.escala
        anchors.topMargin: 10 * Tema.escala
        // La temporada va primera; "orden" conserva sus números de siempre.
        opciones: [Idioma.t("orden_elo"), Idioma.t("ranking_victorias"), Idioma.t("ranking_ratio")]
        seleccionado: (ranking.orden + 1) % 3
        onElegido: (indice) => ranking.ordenElegido((indice + 2) % 3)
    }
    // La temporada: lo que queda, lo que te falta y dónde se explica cómo se gana.
    Superficie {
        id: franja
        visible: ranking.enTemporada
        readonly property string tema: ranking.temporada ? ranking.temporada.tema : "origen"
        anchors.left: pestanas.left
        anchors.right: pestanas.right
        anchors.top: pestanas.bottom
        anchors.topMargin: 9 * Tema.escala
        height: 56 * Tema.escala
        tipo: "panel"
        radio: 11 * Tema.escala
        colorHilo: Temporadas.datos(tema).color
        fuerzaHilo: 0.7
        PaloIcono {
            id: paloTemporada
            x: 14 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            width: 24 * Tema.escala
            height: width
            letraPalo: Temporadas.datos(franja.tema).palo
            colorPalo: Temporadas.datos(franja.tema).color
        }
        Column {
            anchors.left: paloTemporada.right
            anchors.leftMargin: 12 * Tema.escala
            anchors.right: comoSeGana.left
            anchors.rightMargin: 8 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: ranking.temporada ? Temporadas.nombre(franja.tema) + " · " + Temporadas.queda(ranking.temporada.termina, ranking.ahora) : ""
                color: Tema.colorTexto
                font.pixelSize: 16 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 12 * Tema.escala
            }
            Text {
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                text: ranking.temporada && ranking.conCuenta ? Temporadas.comoVoy(ranking.temporada) : ""
                color: Tema.colorTextoTenue
                font.pixelSize: 13.5 * Tema.escala
                font.family: Tema.fuenteElegante
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 11 * Tema.escala
            }
        }
        BotonContorno {
            id: comoSeGana
            anchors.right: parent.right
            anchors.rightMargin: 8 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 40 * Tema.escala
            sinSombra: true
            text: Idioma.t("temporada_como_se_gana")
            onClicked: ranking.verTemporada()
        }
    }
    ListView {
        id: lista
        anchors.left: pestanas.left
        anchors.right: pestanas.right
        anchors.top: franja.visible ? franja.bottom : pestanas.bottom
        anchors.topMargin: 9 * Tema.escala
        anchors.bottom: parent.bottom
        clip: true
        spacing: 6 * Tema.escala
        bottomMargin: 12 * Tema.escala
        model: ranking.resto
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: IndicadorFino {}
        delegate: Superficie {
            id: fila
            required property var model
            readonly property bool soyYo: model.username.toLowerCase() === ranking.yo.toLowerCase()
            width: lista.width - 2
            height: 58 * Tema.escala
            tipo: "panel"
            radio: 11 * Tema.escala
            fuerzaHilo: soyYo ? 1 : 0.25
            pulsado: areaFila.pressed
            realzado: areaFila.containsMouse
            scale: areaFila.pressed ? 0.98 : 1
            Behavior on scale { NumberAnimation { duration: 110 } }
            Text {
                x: 6 * Tema.escala
                width: 38 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignHCenter
                text: fila.model.posicion > 0 ? fila.model.posicion : "–"
                color: Tema.colorTextoTenue
                font.pixelSize: 18 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Item {
                id: huecoAvatar
                x: 48 * Tema.escala
                width: 52 * Tema.escala
                height: parent.height
                Avatar {
                    anchors.centerIn: parent
                    tamano: 32 * Tema.escala
                    letra: fila.model.username.charAt(0).toUpperCase()
                    accountId: fila.model.accountId
                    marco: Tema.marcoPorPartidasGanadas(fila.model.partidasGanadas, fila.model.tieneMarcoBasico)
                    textura: fila.model.textura
                    efecto: fila.model.efecto
                    decoracionLateral1: fila.model.decoracionLateral1
                    decoracionLateral2: fila.model.decoracionLateral2
                    decoracionSuperior: fila.model.decoracionSuperior
                    acabadoLateral1: fila.model.acabadoLateral1
                    acabadoLateral2: fila.model.acabadoLateral2
                    acabadoSuperior: fila.model.acabadoSuperior
                }
            }
            Text {
                anchors.left: huecoAvatar.right
                anchors.leftMargin: 9 * Tema.escala
                anchors.right: cifras.left
                anchors.rightMargin: 8 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: fila.model.username + (fila.soyYo ? Idioma.t("sufijo_tu") : "")
                color: fila.soyYo ? Tema.colorOroTexto : Tema.colorTexto
                font.pixelSize: 17 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Column {
                id: cifras
                anchors.right: parent.right
                anchors.rightMargin: 16 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    anchors.right: parent.right
                    text: ranking.valorDe(fila.model)
                    color: Tema.colorOroTexto
                    font.pixelSize: 18 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    anchors.right: parent.right
                    // Quien aún no opta al podio enseña lo que lleva del mínimo.
                    text: !ranking.enTemporada ? Idioma.tf("ranking_de_partidas", [fila.model.partidasGanadas, fila.model.partidasJugadas])
                        : fila.model.posicion > 0 || fila.model.partidasJugadas >= ranking.temporada.min_partidas
                        ? (fila.model.posicion > 0 ? Idioma.tf("ranking_n_partidas", [fila.model.partidasJugadas])
                                                   : Idioma.tf("ranking_n_personas", [fila.model.rivales, ranking.temporada.min_rivales]))
                        : Idioma.tf("ranking_de_minimo", [fila.model.partidasJugadas, ranking.temporada.min_partidas])
                    color: Tema.colorTextoTenue
                    font.pixelSize: 13 * Tema.escala
                    font.family: Tema.fuenteElegante
                }
            }
            MouseArea {
                id: areaFila
                anchors.fill: parent
                hoverEnabled: Tema.conRaton
                cursorShape: Qt.PointingHandCursor
                onClicked: ranking.verPerfil(fila.model.accountId)
            }
        }
    }
    PantallaVacia {
        visible: lista.count === 0
        anchors.centerIn: lista
        width: lista.width * 0.8
        palo: "S"
        texto: Idioma.t(ranking.podio.length > 0 ? "ranking_solo_podio" : ranking.enTemporada ? "ranking_temporada_vacio" : "vacio_ranking")
    }
}
