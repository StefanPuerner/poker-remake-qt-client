// Escaparate.qml — la tienda y "lo tuyo", en una sola pantalla. A la izquierda, tu mesa
// (o tu avatar) con el objeto elegido puesto; a la derecha, los objetos; abajo, un único
// botón que dice lo que pasa: Comprar por N, Ponerlo, Quitarlo, o por qué no se puede.
//
// Elegir no compra ni equipa nada: solo lo enseña. No conoce la red.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: tienda
    /// Filas ya filtradas y ordenadas: codigo, categoria, nombre, rareza,
    /// precioTreboles, nivelMinimo, esDeLogro, logroNombre, poseido, equipado.
    property var filas: []
    property int seccion: 0
    property bool soloMio: false
    property string busqueda: ""
    property int nivel: 1
    property int treboles: 0
    property string mensaje: ""
    /// "Quedan 34 días": hasta cuándo se venden los objetos de temporada.
    property string quedaTemporada: ""
    property string nota: ""
    property bool verCodigos: false          ///< administración
    property var rutaIcono: null             ///< function(codigo, categoria)
    property var colorRareza: null           ///< function(rareza)
    // Cómo vas ahora.
    property string nombreJugador: ""
    property int accountId: 0
    property string marco: ""
    property var loadout: ({})
    property string nombreTitulo: ""
    property color colorTitulo: Tema.colorTextoTenue
    property string fotoMesa: ""
    /// La carta suelta elegida en el selector de la baraja: {codigo, nombre, poseido, ...} o null.
    property var cartaBaraja: null

    signal seccionElegida(int indice)
    signal soloMioElegido(bool si)
    signal buscar(string texto)
    signal comprar(string codigo)
    signal poner(string codigo, string categoria)
    signal quitar(string codigo, string categoria)
    signal elegirCarta()
    signal atras()

    property string elegido: ""
    /// Fila elegida; si la que había desaparece (otra sección), la puesta o la primera.
    readonly property var fila: {
        var puesta = null;
        for (var i = 0; i < filas.length; i++) {
            if (filas[i].codigo === elegido) return filas[i];
            if (puesta === null && filas[i].equipado === 1) puesta = filas[i];
        }
        return puesta !== null ? puesta : filas.length > 0 ? filas[0] : null;
    }
    readonly property bool esBaraja: fila !== null && fila.codigo === "_baraja"
    /// Lo que de verdad se compra o se pone (en la baraja, la carta concreta).
    readonly property var objeto: esBaraja ? cartaBaraja : fila
    readonly property bool puesto: objeto !== null && (esBaraja
        ? (loadout.decoracionLateral1 === objeto.codigo || loadout.decoracionLateral2 === objeto.codigo)
        : fila.equipado === 1)
    readonly property bool esMesa: fila !== null && (fila.categoria === "tapete" || fila.categoria === "tapete_borde" || fila.categoria === "reverso_carta" || fila.categoria === "efecto_allin")
    readonly property bool esTitulo: fila !== null && fila.categoria === "titulo"
    /// Con lo elegido encima de lo que llevas.
    function con(categoria, actual) {
        return objeto !== null && fila.categoria === categoria && !puesto ? objeto.codigo : (actual || "");
    }
    readonly property bool deTemporada: fila !== null && !!fila.temporada
    readonly property bool _cambiaAlPoner: fila !== null && !(deTemporada && fila.categoria !== "decoracion_lateral") && (fila.categoria === "tapete" || fila.categoria === "tapete_borde"
        || fila.categoria === "decoracion_lateral" || Tema.decoracionesMetalicas[fila.codigo] === true
        || fila.codigo === "destello" || fila.codigo === "mano_real" || fila.codigo === "escalera_diamantes")
    readonly property real u: Math.max(0.35, Math.min(width / 900, height / 416))
    readonly property real k: u * Math.max(1, Math.min(1.25, height / u / 416))

    // ── Tu mesa: asoma por la izquierda y su sombra es el fondo de la página ──
    Tapete {
        anchors.fill: parent
        preset: tienda.con("tapete", tienda.loadout.tapete)
        bordePreset: tienda.con("tapete_borde", tienda.loadout.tapeteBorde)
        fotoBase64: tienda.fotoMesa
        elipse: true
        centro: Qt.point(vitrina.width * 0.28, height * 0.5)
        radios: Qt.size(vitrina.width * 0.62, height * 0.60)
        animado: tienda.visible
        centroEmblema: Qt.point(vitrina.width * 0.45, height * 0.42)
        altoEmblema: 250 * tienda.k
        EfectoAllIn {
            id: muestraAllIn
            anchors.fill: parent
            elipse: true
            centro: parent.centro
            radios: parent.radios
            Timer {
                interval: 3200
                running: tienda.visible && tienda.fila !== null && tienda.fila.categoria === "efecto_allin"
                repeat: true
                triggeredOnStart: true
                onTriggered: muestraAllIn.disparar(tienda.fila.temporada, vitrina.width * 0.3, muestraAllIn.height * 0.92, "allin")
            }
        }
    }
    Item {
        id: vitrina
        width: Math.min(tienda.width * 0.46, 620 * tienda.k)
        height: parent.height
        Item {
            id: muestra
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: -parent.width * 0.05
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -20 * tienda.k
            width: 300 * tienda.k
            height: 230 * tienda.k
            // Al cambiar de objeto, un pequeño salto: se nota que algo cambió.
            NumberAnimation { id: saltoMuestra; target: muestra; property: "scale"; from: 0.94; to: 1; duration: 240; easing.type: Easing.OutBack }
            Connections { target: tienda; function onObjetoChanged() { saltoMuestra.restart(); } }
            Row {
                visible: tienda.esMesa
                anchors.centerIn: parent
                spacing: 14 * tienda.k
                Carta {
                    width: 112 * tienda.k
                    height: width * 1.4
                    rotation: -5
                    reversoSkin: tienda.con("reverso_carta", tienda.loadout.reversoCarta)
                }
                Carta {
                    width: 112 * tienda.k
                    height: width * 1.4
                    rotation: 3
                    codigo: "AS"
                }
            }
            Avatar {
                visible: !tienda.esMesa
                anchors.centerIn: parent
                tamano: 104 * tienda.k
                letra: tienda.nombreJugador.charAt(0).toUpperCase()
                accountId: tienda.accountId
                // Sin marco ganado, los adornos se enseñan sobre el de hierro, que es
                // el primero que se consigue (ver la nota de abajo).
                marco: tienda.marco === "" && !tienda.esTitulo ? "hierro" : tienda.marco
                textura: tienda.con("textura", tienda.loadout.textura)
                efecto: tienda.con("efecto", tienda.loadout.efecto)
                aura: tienda.fila !== null && tienda.fila.categoria === "efecto" ? "gana" : ""
                decoracionLateral1: tienda.con("decoracion_lateral", tienda.loadout.decoracionLateral1)
                decoracionLateral2: tienda.loadout.decoracionLateral2 || ""
                decoracionSuperior: tienda.con("decoracion_superior", tienda.loadout.decoracionSuperior)
                acabadoLateral1: decoracionLateral1 === tienda.loadout.decoracionLateral1 ? (tienda.loadout.acabadoLateral1 || "") : ""
                acabadoLateral2: tienda.loadout.acabadoLateral2 || ""
                acabadoSuperior: decoracionSuperior === tienda.loadout.decoracionSuperior ? (tienda.loadout.acabadoSuperior || "") : ""
            }
        }
        Superficie {
            anchors.horizontalCenter: muestra.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16 * tienda.k
            width: Math.min(Math.max(nombreObjeto.implicitWidth, notaObjeto.implicitWidth) + 40 * tienda.k, vitrina.width * 0.82)
            height: rotulos.height + 16 * tienda.k
            radio: 12 * tienda.k
            Column {
                id: rotulos
                anchors.centerIn: parent
                width: parent.width - 28 * tienda.k
                Text {
                    id: nombreObjeto
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: tienda.objeto ? tienda.objeto.nombre : tienda.fila ? tienda.fila.nombre : ""
                    color: tienda.esTitulo && tienda.colorRareza ? Qt.lighter(tienda.colorRareza(tienda.fila.rareza), 1.25) : Tema.colorTexto
                    font.pixelSize: 23 * tienda.k
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    id: notaObjeto
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: tienda.nota !== "" ? tienda.nota
                        : tienda.verCodigos && tienda.objeto ? tienda.objeto.codigo
                        : tienda.deTemporada && tienda.objeto.poseido !== 1 && tienda.quedaTemporada !== "" ? Idioma.tf("tienda_de_temporada", [Temporadas.nombre(tienda.fila.temporada), tienda.quedaTemporada])
                        : tienda.marco === "" && !tienda.esMesa && !tienda.esTitulo ? Idioma.t("vista_previa_sin_marco")
                        : Idioma.t(tienda.esMesa ? "tienda_asi_mesa" : "tienda_asi_tu")
                    color: Tema.colorTextoTenue
                    font.pixelSize: 14 * tienda.k
                    font.family: Tema.fuenteElegante
                }
            }
        }
    }
    BotonIcono {
        x: 12 * Tema.escala
        y: 12 * Tema.escala
        icono: "atras"
        descripcion: Idioma.t("boton_volver")
        onClicked: tienda.atras()
    }

    // ── Derecha: arriba, secciones y saldo ───────────────────────────────
    Row {
        id: cabecera
        anchors.left: vitrina.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12 * Tema.escala
        spacing: 9 * Tema.escala
        SelectorSegmentado {
            width: cabecera.width - lupa.width - mio.width - saldo.width - 3 * cabecera.spacing - 6 * Tema.escala
            opciones: [Idioma.t("tab_marco"), Idioma.t("tab_mesa"), Idioma.t("tab_titulos")]
            seleccionado: tienda.seccion
            onElegido: (indice) => { rejilla.positionViewAtBeginning(); tienda.seccionElegida(indice); }
        }
        BotonContorno {
            id: mio
            text: Idioma.t("tienda_lo_mio")
            activo: tienda.soloMio
            height: lupa.height
            onClicked: { rejilla.positionViewAtBeginning(); tienda.soloMioElegido(!tienda.soloMio); }
        }
        BotonIcono {
            id: lupa
            icono: tienda.busqueda !== "" ? "cerrar" : "lupa"
            encendido: tienda.busqueda !== ""
            descripcion: Idioma.t("etiqueta_buscar_tienda_movil")
            onClicked: tienda.busqueda !== "" ? tienda.buscar("") : campoBuscar.abrir("")
        }
        SaldoTreboles {
            id: saldo
            anchors.verticalCenter: lupa.verticalCenter
            cantidad: tienda.treboles
        }
    }
    CampoEmergente {
        id: campoBuscar
        parent: Overlay.overlay
        etiqueta: Idioma.t("etiqueta_buscar_tienda_movil")
        onAceptado: (texto) => tienda.buscar(texto)
    }

    // ── Los objetos ──────────────────────────────────────────────────────
    GridView {
        id: rejilla
        anchors.left: vitrina.right
        anchors.leftMargin: 8 * Tema.escala
        anchors.right: parent.right
        anchors.rightMargin: 8 * Tema.escala
        anchors.top: cabecera.bottom
        anchors.topMargin: 7 * Tema.escala
        anchors.bottom: pie.top
        anchors.bottomMargin: 6 * Tema.escala
        clip: true
        cellWidth: Math.floor(width / Math.max(3, Math.floor(width / (124 * Tema.escala))))
        cellHeight: 122 * Tema.escala
        cacheBuffer: 200 * Tema.escala
        model: tienda.filas
        ScrollIndicator.vertical: IndicadorFino {}
        delegate: Item {
            id: celda
            required property var modelData
            required property int index
            readonly property bool elegida: tienda.fila !== null && tienda.fila.codigo === modelData.codigo
            readonly property bool mia: modelData.poseido === 1
            readonly property bool bloqueada: !mia && (modelData.esDeLogro === 1 || modelData.nivelMinimo > tienda.nivel)
            width: rejilla.cellWidth
            height: rejilla.cellHeight
            Superficie {
                anchors.fill: parent
                anchors.margins: 5 * Tema.escala
                tipo: "panel"
                radio: 11 * Tema.escala
                fuerzaHilo: celda.elegida ? 1 : 0.3
                pulsado: areaCelda.pressed
                realzado: areaCelda.containsMouse
                scale: areaCelda.pressed ? 0.96 : 1
                Behavior on scale { NumberAnimation { duration: areaCelda.pressed ? 70 : 200; easing.type: areaCelda.pressed ? Easing.OutQuad : Easing.OutBack } }
                Behavior on fuerzaHilo { NumberAnimation { duration: 140 } }
                Item {
                    id: dibujo
                    anchors.top: parent.top
                    anchors.topMargin: 8 * Tema.escala
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 58 * Tema.escala
                    opacity: celda.bloqueada ? 0.45 : 1
                    // Los de temporada los dibuja PiezaTemporada; los demás, según su tipo.
                    readonly property string cat: celda.modelData.temporada ? "" : celda.modelData.categoria
                    Loader {
                        anchors.centerIn: parent
                        active: !!celda.modelData.temporada
                        sourceComponent: PiezaTemporada {
                            width: Math.min(dibujo.width - 14 * Tema.escala, 104 * Tema.escala)
                            height: dibujo.height
                            codigo: celda.modelData.codigo
                            letra: tienda.nombreJugador.charAt(0).toUpperCase()
                            marco: tienda.marco
                        }
                    }
                    Tapete {
                        visible: dibujo.cat === "tapete" || dibujo.cat === "tapete_borde"
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 18 * Tema.escala, 92 * Tema.escala)
                        height: 50 * Tema.escala
                        miniatura: dibujo.cat === "tapete_borde"
                        preset: dibujo.cat === "tapete" ? celda.modelData.codigo : ""
                        bordePreset: dibujo.cat === "tapete_borde" ? celda.modelData.codigo : ""
                    }
                    Carta {
                        visible: dibujo.cat === "reverso_carta"
                        anchors.centerIn: parent
                        height: parent.height
                        width: height / 1.4
                        reversoSkin: visible ? celda.modelData.codigo : ""
                    }
                    Loader {   // los que se llevan en el avatar se enseñan en uno de verdad
                        anchors.centerIn: parent
                        active: dibujo.cat === "textura" || dibujo.cat === "efecto"
                        sourceComponent: Avatar {
                            tamano: 42 * Tema.escala
                            letra: tienda.nombreJugador.charAt(0).toUpperCase()
                            marco: tienda.marco === "" ? "hierro" : tienda.marco
                            textura: dibujo.cat === "textura" ? celda.modelData.codigo : ""
                            efecto: dibujo.cat === "efecto" ? celda.modelData.codigo : ""
                        }
                    }
                    Image {
                        id: icono
                        readonly property bool conIcono: dibujo.cat === "decoracion_lateral" || dibujo.cat === "decoracion_superior"
                        readonly property string ruta: conIcono && tienda.rutaIcono ? tienda.rutaIcono(celda.modelData.codigo, dibujo.cat) : ""
                        readonly property bool esNaipe: ruta.indexOf("/carta_") >= 0
                        visible: conIcono && !esNaipe
                        anchors.centerIn: parent
                        width: 46 * Tema.escala
                        height: width
                        fillMode: Image.PreserveAspectFit
                        mipmap: true
                        source: esNaipe ? "" : ruta
                    }
                    NaipeIcono {
                        visible: icono.esNaipe
                        anchors.centerIn: parent
                        width: 31 * Tema.escala
                        ruta: icono.esNaipe ? icono.ruta : ""
                    }
                    PaloIcono {
                        visible: dibujo.cat === "titulo"
                        anchors.centerIn: parent
                        width: 26 * Tema.escala
                        height: width
                        letraPalo: ["S", "H", "D", "C"][celda.index % 4]
                        colorPalo: tienda.colorRareza && visible ? tienda.colorRareza(celda.modelData.rareza) : Tema.colorOroTexto
                    }
                }
                Rectangle {   // su tema, en la esquina: se distinguen de un vistazo
                    visible: !!celda.modelData.temporada
                    x: 9 * Tema.escala
                    y: 9 * Tema.escala
                    width: 20 * Tema.escala
                    height: width
                    radius: width / 2
                    color: Qt.darker(Tema.colorPanel, 1.7)
                    border.width: 1.2
                    border.color: Temporadas.datos(celda.modelData.temporada).color
                    PaloIcono {
                        anchors.centerIn: parent
                        width: parent.width * 0.52
                        height: width
                        letraPalo: Temporadas.datos(celda.modelData.temporada).palo
                        colorPalo: Temporadas.datos(celda.modelData.temporada).color
                    }
                }
                Text {
                    id: nombreCelda
                    anchors.top: dibujo.bottom
                    anchors.topMargin: 3 * Tema.escala
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 6 * Tema.escala
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 12 * Tema.escala
                    text: celda.modelData.nombre
                    color: Tema.colorTexto
                    font.pixelSize: 15 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: nombreCelda.bottom
                    spacing: 4 * Tema.escala
                    IconoLinea {
                        visible: celda.bloqueada
                        anchors.verticalCenter: parent.verticalCenter
                        width: 13 * Tema.escala
                        height: width
                        nombre: "candado"
                        color: Tema.colorTextoTenue
                    }
                    Text {
                        text: celda.modelData.equipado === 1 ? Idioma.t("tienda_puesto") : celda.modelData.codigo === "_baraja" ? "52"
                            : celda.mia ? Idioma.t("tienda_tuyo")
                            : celda.modelData.esDeLogro === 1 ? Idioma.t("tienda_logro")
                            : celda.modelData.nivelMinimo > tienda.nivel ? Idioma.tf("portada_nivel", [celda.modelData.nivelMinimo])
                            : Idioma.num(celda.modelData.precioTreboles)
                        color: celda.mia ? Tema.colorOroTexto : Tema.colorTextoTenue
                        font.pixelSize: 13.5 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                    IconoTrebol {
                        visible: !celda.mia && !celda.bloqueada && celda.modelData.codigo !== "_baraja"
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12 * Tema.escala
                        height: width
                        colorTrebol: Tema.colorOroTexto
                    }
                }
                MouseArea {
                    id: areaCelda
                    anchors.fill: parent
                    hoverEnabled: Tema.conRaton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        tienda.elegido = celda.modelData.codigo;
                        if (celda.modelData.codigo === "_baraja") tienda.elegirCarta();
                    }
                }
            }
        }
    }
    PantallaVacia {
        visible: tienda.filas.length === 0
        anchors.centerIn: rejilla
        width: rejilla.width * 0.8
        palo: "D"
        texto: Idioma.t(tienda.busqueda !== "" ? "tienda_sin_resultados" : "vacio_personalizar")
    }

    // ── El botón ─────────────────────────────────────────────────────────
    Item {
        id: pie
        anchors.left: vitrina.right
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 12 * Tema.escala
        height: Math.max(Tema.tamanoMinTactil, 50 * Tema.escala)
        visible: tienda.fila !== null
        readonly property int faltan: tienda.objeto ? Math.max(0, tienda.objeto.precioTreboles - tienda.treboles) : 0
        readonly property string estado: tienda.objeto === null ? "carta"
            : tienda.objeto.poseido === 1 ? (tienda.puesto ? "puesto" : "poner")
            : tienda.objeto.esDeLogro === 1 ? "logro"
            : tienda.objeto.nivelMinimo > tienda.nivel ? "nivel" : faltan > 0 ? "faltan" : "comprar"
        Text {
            anchors.left: parent.left
            anchors.right: botones.left
            anchors.rightMargin: 12 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: tienda.mensaje !== "" ? tienda.mensaje
                : pie.estado === "logro" ? (tienda.objeto.logroNombre ? Idioma.tf("etiqueta_logro", [tienda.objeto.logroNombre]) : Idioma.t("texto_se_consigue_con_logro"))
                : pie.estado === "nivel" ? Idioma.tf("tienda_desde_nivel", [tienda.objeto.nivelMinimo])
                : pie.estado === "faltan" ? Idioma.tf("tienda_te_faltan", [Idioma.num(pie.faltan)])
                : pie.estado === "poner" ? Idioma.t("tienda_ya_tuyo") : ""
            color: tienda.mensaje !== "" ? Tema.colorPeligroTexto : Tema.colorTextoTenue
            font.pixelSize: 15 * Tema.escala
            font.family: Tema.fuenteElegante
        }
        Row {
            id: botones
            anchors.right: parent.right
            height: parent.height
            spacing: 9 * Tema.escala
            BotonContorno {
                visible: tienda.esBaraja && tienda.objeto !== null
                height: parent.height
                text: Idioma.t("tienda_otra_carta")
                onClicked: tienda.elegirCarta()
            }
            BotonContorno {
                visible: pie.estado === "puesto"
                height: parent.height
                text: Idioma.t("tienda_quitarlo")
                onClicked: tienda.quitar(tienda.objeto.codigo, tienda.fila.categoria)
            }
            BotonRelleno {
                visible: pie.estado !== "logro" && (pie.estado !== "puesto" || tienda._cambiaAlPoner)
                height: parent.height
                leftPadding: 24 * Tema.escala
                rightPadding: 24 * Tema.escala
                tamanoTexto: 18 * Tema.escala
                enabled: pie.estado !== "nivel" && pie.estado !== "faltan"
                icono: pie.estado === "comprar" || pie.estado === "faltan" || pie.estado === "nivel" ? "trebol" : ""
                text: pie.estado === "carta" ? Idioma.t("tienda_elegir_carta")
                    : pie.estado === "poner" ? Idioma.t("tienda_ponerlo")
                    : pie.estado === "puesto" ? Idioma.t("boton_modificar")
                    : Idioma.tf("tienda_comprar_por", [Idioma.num(tienda.objeto.precioTreboles)])
                onClicked: {
                    if (pie.estado === "carta") tienda.elegirCarta();
                    else if (pie.estado === "comprar") tienda.comprar(tienda.objeto.codigo);
                    else tienda.poner(tienda.objeto.codigo, tienda.fila.categoria);
                }
            }
        }
    }
}
