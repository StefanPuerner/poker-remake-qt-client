// Portada.qml — la pantalla a la que se vuelve siempre: TU mesa (con tu tapete, tu
// borde o tu foto) y, encima, las cuatro cosas que se vienen a hacer aquí: seguir la
// partida guardada, jugar con bots, entrar en una sala o crear la tuya.
//
// Sustituye al riel lateral de iconos: seis iconos sin nombre había que aprendérselos,
// y se comían el ancho de todas las páginas. El resto de secciones está en la barra de
// abajo, con su nombre.
//
// No conoce la red: recibe datos y emite señales. Regla de la mesa: nada de texto
// suelto sobre el paño, siempre en placa.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: portada
    readonly property real u: Math.max(0.35, Math.min(width / 900, height / 416))
    /// Con alto de sobra (tableta, PC), las piezas crecen.
    readonly property real k: u * (apilada ? Math.min(1.35, (height / u - 103) / 375) : Math.max(1, Math.min(1.04, height / u / 416)))
    /// Ventana poco alargada (PC, tableta): racha, reto y amigos van debajo de las
    /// cartas en vez de a los lados, donde no caben.
    readonly property bool apilada: height / u > 478
    readonly property real filaBaja: filaCartas.y + filaCartas.height + (barra.y - filaCartas.y - filaCartas.height - 9 * k - panelIzquierdo.height) / 2 + 9 * k

    property string tapete: ""
    property string tapeteBorde: ""
    property string fotoTapete: ""

    property string nombre: ""
    property int nivel: 1
    property int treboles: -1
    /// Aún no han llegado los datos de la cuenta: ni nivel, ni racha.
    property bool cargando: false
    property bool conCuenta: false
    property bool conRed: true
    property int accountId: 0
    property string marco: ""
    property var loadout: ({})

    /// Partida guardada más reciente: {humanos, bots} o null.
    property var guardada: null
    /// Salas con sitio; -1 = todavía no se sabe.
    property int salasConSitio: -1
    property int rachaDia: 0
    property bool rachaCobrada: false
    /// redcliente.temporada, o null si no hay (servidor anterior, sin conexión).
    property var temporada: null
    property real ahora: 0
    property var amigos                         ///< modelo con username, estado...
    property int amigosEnLinea: 0
    property var retoHoy: null
    property bool retoGanado: false
    property bool retosDisponibles: true
    property bool avisoAmigos: false
    property bool avisoLogros: false
    property bool avisoCuenta: false

    signal seguir()
    signal jugarConBots()
    signal verSalas()
    signal crearMesa()
    signal cobrarRacha()
    signal jugarRetoHoy()
    signal cobrarRetoHoy()
    signal seccion(string nombre)
    signal verTemporada()
    signal abrirAjustes()
    signal crearCuenta()

    property bool animar: true
    onVisibleChanged: {
        if (!visible) repartiendo = false;
        if (!visible || !animar) return;
        for (var i = 0; i < cartas.count; i++) cartas.itemAt(i).esconder();
        repartiendo = true;
        esperaCartas.empezar();
    }
    /// Entran las cartas: mientras, Main retiene las respuestas del servidor (setEscenaOcupada).
    property bool repartiendo: false
    EsperaFotogramas {
        id: esperaCartas
        onListo: { for (var i = 0; i < cartas.count; i++) cartas.itemAt(i).repartir(); }
    }
    // Lo que dice cada carta, aparte del Repeater: con la lista como modelo, cada vez
    // que cambiaba algo (llegan las salas...) se destruían y creaban las cuatro cartas,
    // y si pillaba a medias su entrada, desaparecían y aparecían de golpe.
    readonly property var _cartas: [
        guardada !== null
            ? { a: "seguir", p: "C", t: "portada_seguir", d: Idioma.tf("portada_seguir_detalle", [guardada.humanos, guardada.bots]) }
            : { a: "retos", p: "C", t: "portada_retos", d: Idioma.t("portada_retos_detalle") },
        { a: "bots", p: "S", t: "portada_bots", d: Idioma.t("portada_bots_detalle") },
        { a: "salas", p: "H", t: "portada_salas", d: !conRed ? Idioma.t("conexion_sin_conexion")
              : salasConSitio <= 0 ? Idioma.t("portada_salas_ninguna")
              : salasConSitio === 1 ? Idioma.t("portada_salas_una")
              : Idioma.tf("portada_salas_varias", [salasConSitio]) },
        { a: "crear", p: "D", t: "portada_tu_mesa", d: conRed ? Idioma.t("portada_tu_mesa_detalle") : Idioma.t("conexion_sin_conexion") }
    ]

    Tapete {
        anchors.fill: parent
        preset: portada.tapete
        bordePreset: portada.tapeteBorde
        fotoBase64: portada.fotoTapete
        elipse: true
        centro: Qt.point(width / 2, height * 0.17)
        radios: Qt.size(width * 0.56, height * 0.665)
    }

    // ── Arriba ───────────────────────────────────────────────────────────
    Superficie {
        x: 14 * portada.u
        y: 12 * portada.u
        width: filaMarca.width + 30 * portada.u
        height: 44 * portada.u
        radio: 12 * portada.u
        Row {
            id: filaMarca
            anchors.centerIn: parent
            spacing: 8 * portada.u
            IconoTrebol {
                anchors.verticalCenter: parent.verticalCenter
                width: 24 * portada.u
                height: width
                colorTrebol: Tema.colorOroTexto
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "PokerRemake"
                color: Tema.colorTexto
                font.pixelSize: 23 * portada.u
                font.bold: true
                font.family: Tema.fuenteElegante
            }
        }
    }
    BotonIcono {
        x: portada.width - width - 14 * portada.u
        y: 12 * portada.u
        width: Math.max(Tema.tamanoMinTactil, 46 * portada.u)
        icono: "ajustes"
        descripcion: Idioma.t("menu_ajustes")
        onClicked: portada.abrirAjustes()
    }

    // ── La temporada: su nombre y lo que queda. Lleva a la vitrina ───────
    Superficie {
        id: placaTemporada
        visible: portada.temporada !== null
        readonly property string tema: portada.temporada ? portada.temporada.tema : "origen"
        readonly property int dias: portada.temporada ? Temporadas.dias(portada.temporada.termina, portada.ahora) : 99
        /// La última semana se hace notar; el resto del tiempo es una placa más.
        readonly property bool acaba: dias <= 7
        anchors.horizontalCenter: parent.horizontalCenter
        y: 12 * portada.u
        width: filaTemporada.width + 32 * portada.u
        height: 44 * portada.u
        radio: 12 * portada.u
        colorHilo: Temporadas.datos(tema).color
        fuerzaHilo: acaba ? 1 : 0.55
        pulsado: areaTemporada.pressed
        realzado: areaTemporada.containsMouse
        scale: areaTemporada.pressed ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
        Accessible.role: Accessible.Button
        Accessible.name: Temporadas.nombre(tema)
        SequentialAnimation on fuerzaHilo {
            running: placaTemporada.visible && placaTemporada.dias <= 1 && portada.visible
            loops: Animation.Infinite
            NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
        }
        Row {
            id: filaTemporada
            anchors.centerIn: parent
            spacing: 10 * portada.u
            PaloIcono {
                anchors.verticalCenter: parent.verticalCenter
                width: 21 * portada.u
                height: width
                letraPalo: Temporadas.datos(placaTemporada.tema).palo
                colorPalo: Temporadas.datos(placaTemporada.tema).color
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text: Temporadas.nombre(placaTemporada.tema)
                    color: Tema.colorTexto
                    font.pixelSize: 17 * portada.u
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    text: portada.temporada ? Temporadas.queda(portada.temporada.termina, portada.ahora) : ""
                    color: placaTemporada.acaba ? Qt.lighter(Temporadas.datos(placaTemporada.tema).color, 1.2) : Tema.colorTextoTenue
                    font.pixelSize: 12.5 * portada.u
                    font.bold: placaTemporada.acaba
                    font.family: Tema.fuenteElegante
                }
            }
        }
        MouseArea {
            id: areaTemporada
            anchors.fill: parent
            hoverEnabled: Tema.conRaton
            cursorShape: Qt.PointingHandCursor
            onClicked: portada.verTemporada()
        }
    }

    // ── Las cuatro cartas ────────────────────────────────────────────────
    Row {
        id: filaCartas
        anchors.horizontalCenter: parent.horizontalCenter
        y: portada.apilada ? 66 * portada.u : (portada.height - barra.height - height) * 0.43 - 4 * portada.u
        spacing: 9 * portada.k
        Repeater {
            id: cartas
            model: 4
            delegate: CartaMenu {
                required property int index
                readonly property var datos: portada._cartas[index]
                recorrido: portada.height - filaCartas.y + 30 * portada.k
                readonly property bool posible: portada.conRed || (datos.a !== "salas" && datos.a !== "crear")
                u: portada.k
                orden: index
                onColocada: if (index === 3) portada.repartiendo = false
                palo: datos.p
                titulo: Idioma.t(datos.t)
                detalle: datos.d
                giro: [-4.5, -1.2, 1.2, 4.5][index]
                y: (index === 0 || index === 3 ? 9 : 0) * portada.k
                enabled: posible
                apagada: !posible
                onPulsada: {
                    if (datos.a === "seguir") portada.seguir();
                    else if (datos.a === "retos") portada.seccion("Torneos");
                    else if (datos.a === "bots") portada.jugarConBots();
                    else if (datos.a === "salas") portada.verSalas();
                    else portada.crearMesa();
                }
            }
        }
    }

    component Titulo: Text {
        color: Tema.colorTexto
        font.pixelSize: 17 * portada.k
        font.bold: true
        font.family: Tema.fuenteElegante
        elide: Text.ElideRight
    }

    // ── Izquierda: la racha (o crear cuenta) ─────────────────────────────
    Superficie {
        id: panelIzquierdo
        tipo: "panel"
        radio: 13 * portada.u
        x: 14 * portada.u
        width: portada.apilada ? Math.min(268 * portada.k, (portada.width - 52 * portada.u - 200 * portada.k) / 2) : Math.min(168 * portada.k, filaCartas.x - 24 * portada.u)
        height: portada.apilada ? 136 * portada.k : columnaIzquierda.height + 24 * portada.k
        y: portada.apilada ? portada.filaBaja : filaCartas.y + (filaCartas.height - height) / 2
        Column {
            id: columnaIzquierda
            anchors.centerIn: parent
            width: parent.width - 24 * portada.k
            spacing: 9 * portada.k
            Titulo {
                width: parent.width
                text: portada.cargando ? Idioma.t("portada_cargando") : portada.conCuenta ? Idioma.tf("portada_racha", [Math.max(1, portada.rachaDia + (portada.rachaCobrada ? 0 : 1))]) : Idioma.t("portada_invitado")
            }
            RachaSemanal {
                visible: portada.conCuenta
                columns: portada.apilada ? 7 : 4
                spacing: 6 * portada.k
                lado: (columnaIzquierda.width - (columns - 1) * spacing) / columns
                dias: portada.rachaDia
                cobradaHoy: portada.rachaCobrada
            }
            Text {
                visible: !portada.conCuenta
                width: parent.width
                wrapMode: Text.WordWrap
                text: Idioma.t("portada_porque_cuenta")
                color: Tema.colorTextoTenue
                font.pixelSize: 13 * portada.k
                font.family: Tema.fuenteElegante
            }
            BotonRelleno {
                visible: portada.conCuenta && !portada.cargando && !portada.rachaCobrada
                width: parent.width
                implicitHeight: Math.max(Tema.tamanoMinTactil * 0.9, 42 * portada.k)
                padding: 4
                tamanoTexto: 16 * portada.k
                radioBorde: 11 * portada.k
                enabled: portada.conRed
                icono: "trebol"
                text: Idioma.tf("portada_recoger", [portada.rachaDia === 6 ? 20 : 3])
                onClicked: portada.cobrarRacha()
            }
            Text {
                visible: portada.conCuenta && !portada.cargando && portada.rachaCobrada
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Idioma.t("portada_recogido")
                color: Tema.colorOroTexto
                font.pixelSize: 14 * portada.k
                font.family: Tema.fuenteElegante
            }
            BotonContorno {
                visible: !portada.conCuenta
                width: parent.width
                padding: 4
                implicitHeight: Math.max(Tema.tamanoMinTactil * 0.9, 42 * portada.k)
                tamanoTexto: 16 * portada.k
                radioBorde: 11 * portada.k
                enabled: portada.conRed
                text: Idioma.t("portada_crear_cuenta")
                onClicked: portada.crearCuenta()
            }
        }
    }

    // ── Derecha: amigos en línea ─────────────────────────────────────────
    Superficie {
        tipo: "panel"
        radio: 13 * portada.u
        visible: portada.conCuenta && portada.conRed
        width: panelIzquierdo.width
        height: portada.apilada ? panelIzquierdo.height : columnaAmigos.height + 24 * portada.k
        x: portada.width - width - 14 * portada.u
        y: portada.apilada ? portada.filaBaja : filaCartas.y + (filaCartas.height - height) / 2
        Column {
            id: columnaAmigos
            x: 12 * portada.k
            y: portada.apilada ? 12 * portada.k : (parent.height - height) / 2
            width: parent.width - 24 * portada.k
            spacing: 8 * portada.k
            Titulo { width: parent.width; text: Idioma.t("portada_amigos_linea") }
            Text {
                visible: portada.amigosEnLinea === 0
                width: parent.width
                text: Idioma.t("portada_sin_amigos")
                color: Tema.colorTextoTenue
                font.pixelSize: 14 * portada.k
                font.family: Tema.fuenteElegante
            }
            Repeater {
                model: portada.amigos
                delegate: Row {
                    id: filaAmigo
                    required property int index
                    required property int accountId
                    required property string username
                    required property string estado
                    required property int partidasGanadas
                    required property bool tieneMarcoBasico
                    required property string textura
                    visible: Idioma.enLinea(estado) && orden < (portada.apilada ? 2 : 3)
                    // Cuántos en línea van antes que este (los modelos no filtran).
                    readonly property int orden: {
                        var n = 0;
                        for (var i = 0; i < index; i++) {
                            var a = portada.amigos.get(i);
                            if (Idioma.enLinea(a.estado)) n++;
                        }
                        return portada.amigosEnLinea >= 0 ? n : 0;  // se reevalúa al cambiar quién está
                    }
                    spacing: 11 * portada.k
                    Item {
                        width: 38 * portada.k
                        height: width
                        Avatar {
                            anchors.centerIn: parent
                            tamano: 32 * portada.k
                            letra: filaAmigo.username.charAt(0)
                            accountId: filaAmigo.accountId
                            marco: Tema.marcoPorPartidasGanadas(filaAmigo.partidasGanadas, filaAmigo.tieneMarcoBasico)
                            textura: filaAmigo.textura
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: columnaAmigos.width - 49 * portada.k
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: filaAmigo.username
                            color: Tema.colorTexto
                            font.pixelSize: 15 * portada.k
                            font.bold: true
                            font.family: Tema.fuenteElegante
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: Idioma.presencia(filaAmigo.estado)
                            color: Tema.colorTextoTenue
                            font.pixelSize: 12 * portada.k
                            font.family: Tema.fuenteElegante
                        }
                    }
                }
            }
        }
    }

    // ── Reto de hoy ──────────────────────────────────────────────────────
    // Medido aparte: el ancho natural de un Text con puntos suspensivos depende del
    // que tenga, y la placa y su texto se perseguían (binding loop).
    TextMetrics { id: medidaReto; font: textoReto.font; text: textoReto.text }
    Superficie {
        visible: portada.retosDisponibles && portada.retoHoy !== null
        radio: (portada.apilada ? 13 : 12) * portada.u
        tipo: portada.apilada ? "panel" : "placa"
        x: (portada.width - width) / 2
        y: portada.apilada ? portada.filaBaja : (filaCartas.y + filaCartas.height + barra.y - height) / 2 + 5 * portada.u
        width: portada.apilada ? Math.min(250 * portada.k, portada.width - 2 * panelIzquierdo.width - 52 * portada.u)
                               : Math.min(Math.ceil(medidaReto.advanceWidth) + 2 + 148 * portada.k, portada.width * 0.7)
        height: portada.apilada ? panelIzquierdo.height : 46 * portada.k
        Text {
            id: textoReto
            x: (portada.apilada ? 12 : 16) * portada.k
            y: portada.apilada ? (parent.height - botonReto.height - 14 * portada.k - height) / 2 : (parent.height - height) / 2
            width: portada.apilada ? parent.width - 24 * portada.k : parent.width - botonReto.width - 32 * portada.k
            horizontalAlignment: portada.apilada ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: portada.apilada ? Text.WordWrap : Text.NoWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: portada.retoHoy ? Idioma.tf("portada_reto_hoy", [portada.retoHoy.nombre]) : ""
            color: Tema.colorTexto
            font.pixelSize: (portada.apilada ? 18 : 16) * portada.k
            font.family: Tema.fuenteElegante
        }
        BotonContorno {
            id: botonReto
            x: portada.apilada ? 12 * portada.k : parent.width - width - 6 * portada.k
            y: portada.apilada ? parent.height - height - 12 * portada.k : (parent.height - height) / 2
            implicitHeight: (portada.apilada ? 42 : 35) * portada.k
            width: portada.apilada ? parent.width - 24 * portada.k : 108 * portada.k
            padding: 2
            sinSombra: !portada.apilada
            tamanoTexto: (portada.apilada ? 16 : 15) * portada.k
            radioBorde: 9 * portada.k
            text: Idioma.t(portada.retoGanado ? "portada_reclamar" : "portada_jugar")
            enabled: !portada.retoGanado || (portada.conRed && portada.conCuenta)
            onClicked: portada.retoGanado ? portada.cobrarRetoHoy() : portada.jugarRetoHoy()
        }
    }

    // ── Barra de abajo ───────────────────────────────────────────────────
    Superficie {
        id: barra
        tipo: "panel"
        radio: 14 * portada.u
        separacion: 1
        fuerzaHilo: 0.42
        x: 14 * portada.u
        width: portada.width - 28 * portada.u
        height: 58 * portada.k
        y: portada.height - height - 11 * portada.u

        Item {
            id: perfil
            width: filaPerfil.width + 24 * portada.k
            height: parent.height
            scale: areaPerfil.pressed ? 0.96 : 1
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
            Accessible.role: Accessible.Button
            Accessible.name: Idioma.t("portada_perfil")
            Row {
                id: filaPerfil
                x: 16 * portada.k
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14 * portada.k
                Item {
                    width: 46 * portada.k
                    height: width
                    anchors.verticalCenter: parent.verticalCenter
                    Avatar {
                        anchors.centerIn: parent
                        tamano: 40 * portada.k
                        letra: (portada.nombre || Idioma.t("portada_invitado")).charAt(0)
                        accountId: portada.accountId
                        marco: portada.marco
                        textura: portada.loadout.textura || ""
                        efecto: portada.loadout.efecto || ""
                        decoracionLateral1: portada.loadout.decoracionLateral1 || ""
                        decoracionLateral2: portada.loadout.decoracionLateral2 || ""
                        decoracionSuperior: portada.loadout.decoracionSuperior || ""
                        acabadoLateral1: portada.loadout.acabadoLateral1 || ""
                        acabadoLateral2: portada.loadout.acabadoLateral2 || ""
                        acabadoSuperior: portada.loadout.acabadoSuperior || ""
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        PuntoAviso {
                            visible: portada.avisoCuenta
                            u: portada.k
                            x: parent.width + 3 * portada.k
                            y: 2 * portada.k
                        }
                        width: Math.min(implicitWidth, 130 * portada.k)
                        elide: Text.ElideRight
                        visible: text !== ""
                        text: portada.nombre
                        color: Tema.colorTexto
                        font.pixelSize: 18 * portada.k
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        text: portada.cargando ? Idioma.t("portada_cargando") : portada.conCuenta ? Idioma.tf("portada_nivel", [portada.nivel]) : Idioma.t("portada_invitado")
                        color: Tema.colorOroTexto
                        font.pixelSize: 13 * portada.k
                        font.family: Tema.fuenteElegante
                    }
                }
            }
            MouseArea { id: areaPerfil; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: portada.seccion("Cuenta") }
        }
        Row {
            id: enlaces
            anchors.right: saldoBarra.visible ? saldoBarra.left : parent.right
            anchors.rightMargin: (saldoBarra.visible ? 14 : 10) * portada.k
            height: parent.height
            Repeater {
                model: [
                    { s: "Torneos", t: "portada_retos", red: false }, { s: "Ranking", t: "portada_ranking", red: true },
                    { s: "Tienda", t: "portada_tienda", red: true }, { s: "Social", t: "portada_amigos", red: true },
                    { s: "Logros", t: "portada_logros", red: false }
                ]
                delegate: Item {
                    id: enlace
                    required property var modelData
                    required property int index
                    readonly property bool posible: portada.conRed || !modelData.red
                    readonly property bool aviso: (modelData.s === "Social" && portada.avisoAmigos) || (modelData.s === "Logros" && portada.avisoLogros)
                    width: rotulo.implicitWidth + 32 * portada.k
                    height: enlaces.height
                    opacity: posible ? 1 : 0.4
                    Accessible.role: Accessible.Button
                    Accessible.name: Idioma.t(modelData.t)
                    // Hueco que se ilumina al tocar: que se note que es un botón.
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width - 6 * portada.k
                        height: parent.height - 18 * portada.k
                        radius: 10 * portada.k
                        color: Tema.colorAccent
                        opacity: areaEnlace.pressed ? 0.26 : areaEnlace.containsMouse ? 0.12 : 0
                        Behavior on opacity { NumberAnimation { duration: 110 } }
                    }
                    Text {
                        id: rotulo
                        anchors.centerIn: parent
                        scale: areaEnlace.pressed ? 0.95 : 1
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        text: Idioma.t(enlace.modelData.t)
                        color: areaEnlace.pressed ? Tema.colorOroTexto : Tema.colorTexto
                        font.pixelSize: 18 * portada.k
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    PuntoAviso {
                        visible: enlace.aviso
                        u: portada.k
                        anchors.left: rotulo.right
                        anchors.leftMargin: 2 * portada.k
                        anchors.bottom: rotulo.top
                        anchors.bottomMargin: -9 * portada.k
                    }
                    MouseArea {
                        id: areaEnlace
                        anchors.fill: parent
                        enabled: enlace.posible
                        hoverEnabled: Tema.conRaton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: portada.seccion(enlace.modelData.s)
                    }
                }
            }
        }
        SaldoTreboles {
            id: saldoBarra
            visible: portada.treboles >= 0
            anchors.right: parent.right
            anchors.rightMargin: 20 * portada.k
            anchors.verticalCenter: parent.verticalCenter
            tamano: 21 * portada.k
            cantidad: Math.max(0, portada.treboles)
        }
    }
}
