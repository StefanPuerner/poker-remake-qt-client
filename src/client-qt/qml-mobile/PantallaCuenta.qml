// PantallaCuenta.qml — tú: a la izquierda, cómo te ven y lo que puedes cambiar; a la
// derecha, cómo te va (números, marcos y logros). No conoce la red.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: cuenta
    property string nombre: ""
    property int accountId: 0
    property string marco: ""
    property var loadout: ({})
    property string titulo: ""
    property color colorTitulo: Tema.colorTextoTenue
    property int treboles: -1
    property var nivel: ({ nivel: 1, xpEnNivel: 0, xpParaSiguiente: 1 })
    property bool offline: false
    property bool subiendoFoto: false
    /// Solo PC y solo cuentas de administración.
    property bool esAdmin: false
    property string mensaje: ""
    property int pestana: 0

    /// [{etiqueta, valor, ficha}] y [{etiqueta, valor}].
    property var numeros: []
    property var combinaciones: []
    property int ganadas: 0
    property bool marcoBasico: false
    property int proximoUmbral: 1
    property string proximoMarco: ""

    property var logros
    property int logrosHechos: 0
    property bool avisoLogros: false
    /// Aún no tiene código de recuperación.
    property bool avisoDatos: false
    property var colorRareza: null
    property var progresoLogro: null

    signal pestanaElegida(int indice)
    signal personalizar()
    signal cambiarFoto()
    signal cambiarDatos()
    signal cerrarSesion()
    signal abrirAdmin()
    /// Hay denuncias por revisar.
    property bool avisoAdmin: false
    signal reclamarLogro(string codigo)
    signal atras()
    signal abrirAjustes()

    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        textoCentro: Idioma.t("titulo_cuenta")
        treboles: cuenta.treboles
        onAtras: cuenta.atras()
        onAbrirAjustes: cuenta.abrirAjustes()
    }

    // ── Izquierda: tú ────────────────────────────────────────────────────
    Superficie {
        id: ficha
        tipo: "panel"
        radio: 14 * Tema.escala
        anchors.left: parent.left
        anchors.top: barra.bottom
        anchors.bottom: parent.bottom
        anchors.margins: 12 * Tema.escala
        anchors.topMargin: 10 * Tema.escala
        width: Math.min(cuenta.width * 0.34, 380 * Tema.escala)
        Flickable {
            anchors.fill: parent
            anchors.margins: 14 * Tema.escala
            contentHeight: Math.max(height, columna.height)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: columna
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6 * Tema.escala
                Item {
                    width: parent.width
                    height: avatarFicha.y + avatarFicha.height + 10 * Tema.escala
                    Avatar {
                        id: avatarFicha
                        // Los adornos también asoman por los lados.
                        x: 30 * Tema.escala
                        y: Math.max(10 * Tema.escala, asoma + 2 * Tema.escala)
                        tamano: 72 * Tema.escala
                        letra: cuenta.nombre.charAt(0).toUpperCase()
                        accountId: cuenta.accountId
                        marco: cuenta.marco
                        textura: cuenta.loadout.textura || ""
                        efecto: cuenta.loadout.efecto || ""
                        decoracionLateral1: cuenta.loadout.decoracionLateral1 || ""
                        decoracionLateral2: cuenta.loadout.decoracionLateral2 || ""
                        decoracionSuperior: cuenta.loadout.decoracionSuperior || ""
                        acabadoLateral1: cuenta.loadout.acabadoLateral1 || ""
                        acabadoLateral2: cuenta.loadout.acabadoLateral2 || ""
                        acabadoSuperior: cuenta.loadout.acabadoSuperior || ""
                    }
                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 126 * Tema.escala
                        anchors.right: parent.right
                        anchors.verticalCenter: avatarFicha.verticalCenter
                        Text {
                            width: parent.width
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 14 * Tema.escala
                            elide: Text.ElideRight
                            text: cuenta.nombre
                            color: Tema.colorTexto
                            font.pixelSize: 26 * Tema.escala
                            font.bold: true
                            font.family: Tema.fuenteElegante
                        }
                        Text {
                            visible: cuenta.titulo !== ""
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: cuenta.titulo
                            color: Qt.lighter(cuenta.colorTitulo, 1.25)
                            font.pixelSize: 16 * Tema.escala
                            font.italic: true
                            font.family: Tema.fuenteElegante
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: 40 * Tema.escala
                    Text {
                        text: Idioma.tf("portada_nivel", [cuenta.nivel.nivel])
                        color: Tema.colorOroTexto
                        font.pixelSize: 16 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        anchors.right: parent.right
                        text: Idioma.num(cuenta.nivel.xpEnNivel) + " / " + Idioma.num(cuenta.nivel.xpParaSiguiente) + " XP"
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                    BarraProgreso {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4 * Tema.escala
                        width: parent.width
                        fraccion: cuenta.nivel.xpEnNivel / Math.max(1, cuenta.nivel.xpParaSiguiente)
                    }
                }
                BotonRelleno {
                    visible: !cuenta.offline
                    width: parent.width
                    implicitHeight: 46 * Tema.escala
                    text: Idioma.t("tab_personalizar")
                    onClicked: cuenta.personalizar()
                }
                Row {
                    visible: !cuenta.offline
                    width: parent.width
                    spacing: 8 * Tema.escala
                    BotonContorno {
                        width: (parent.width - parent.spacing) / 2
                        implicitHeight: 42 * Tema.escala
                        padding: 4
                        enabled: !cuenta.subiendoFoto
                        text: Idioma.t(cuenta.subiendoFoto ? "texto_subiendo_foto" : "cuenta_foto")
                        onClicked: cuenta.cambiarFoto()
                    }
                    BotonContorno {
                        width: (parent.width - parent.spacing) / 2
                        implicitHeight: 42 * Tema.escala
                        padding: 4
                        text: Idioma.t("cuenta_datos")
                        aviso: cuenta.avisoDatos
                        onClicked: cuenta.cambiarDatos()
                    }
                }
                BotonContorno {
                    visible: !cuenta.offline
                    width: parent.width
                    implicitHeight: 42 * Tema.escala
                    colorBorde: Tema.colorPeligro
                    text: Idioma.t("boton_cerrar_sesion")
                    onClicked: cuenta.cerrarSesion()
                }
                BotonContorno {
                    visible: cuenta.esAdmin
                    width: parent.width
                    implicitHeight: 42 * Tema.escala
                    text: Idioma.t("boton_funcionalidades_admin")
                    aviso: cuenta.avisoAdmin
                    onClicked: cuenta.abrirAdmin()
                }
                Text {
                    visible: cuenta.offline
                    width: parent.width
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: Idioma.t("cuenta_offline_aviso")
                    color: Tema.colorTextoTenue
                    font.pixelSize: 14 * Tema.escala
                }
            }
        }
    }

    // ── Derecha ──────────────────────────────────────────────────────────
    SelectorSegmentado {
        id: pestanas
        anchors.left: ficha.right
        anchors.right: parent.right
        anchors.top: barra.bottom
        anchors.margins: 12 * Tema.escala
        anchors.topMargin: 10 * Tema.escala
        opciones: [Idioma.t("cuenta_numeros"), Idioma.t("cuenta_marcos"), Idioma.t("tab_logros")]
        avisos: [false, false, cuenta.avisoLogros]
        seleccionado: cuenta.pestana
        onElegido: (indice) => cuenta.pestanaElegida(indice)
    }
    AvisoError {
        id: aviso
        anchors.top: pestanas.bottom
        anchors.topMargin: 8 * Tema.escala
        anchors.horizontalCenter: pestanas.horizontalCenter
        anchoMaximo: pestanas.width
        texto: cuenta.mensaje
    }
    Item {
        id: hueco
        anchors.left: pestanas.left
        anchors.right: pestanas.right
        anchors.top: aviso.visible ? aviso.bottom : pestanas.bottom
        anchors.topMargin: 9 * Tema.escala
        anchors.bottom: parent.bottom
    }

    // Números
    Flickable {
        visible: cuenta.pestana === 0
        anchors.fill: hueco
        contentHeight: numeros.height + 12 * Tema.escala
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: IndicadorFino {}
        Column {
            id: numeros
            width: parent.width - 2
            spacing: 10 * Tema.escala
            Grid {
                id: rejillaNumeros
                width: parent.width
                columns: 3
                spacing: 8 * Tema.escala
                Repeater {
                    model: cuenta.numeros
                    delegate: CasillaNumero {
                        required property var modelData
                        width: (rejillaNumeros.width - 2 * rejillaNumeros.spacing) / 3
                        etiqueta: modelData.etiqueta
                        valor: modelData.valor
                        ficha: modelData.ficha === true
                    }
                }
            }
            Superficie {
                width: parent.width
                height: combos.height + 26 * Tema.escala
                tipo: "panel"
                radio: 13 * Tema.escala
                Column {
                    id: combos
                    anchors.centerIn: parent
                    width: parent.width - 32 * Tema.escala
                    spacing: 5 * Tema.escala
                    readonly property int mayor: cuenta.combinaciones.reduce(function(m, c) { return Math.max(m, c.valor); }, 1)
                    Text {
                        text: Idioma.t("titulo_combinaciones_mostradas")
                        color: Tema.colorTexto
                        font.pixelSize: 17 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Repeater {
                        model: cuenta.combinaciones
                        delegate: Item {
                            id: combo
                            required property var modelData
                            width: combos.width
                            height: 22 * Tema.escala
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 120 * Tema.escala
                                elide: Text.ElideRight
                                text: combo.modelData.etiqueta
                                color: combo.modelData.valor > 0 ? Tema.colorTexto : Tema.colorTextoTenue
                                font.pixelSize: 14.5 * Tema.escala
                                font.family: Tema.fuenteElegante
                            }
                            BarraProgreso {
                                x: 128 * Tema.escala
                                width: parent.width - 176 * Tema.escala
                                anchors.verticalCenter: parent.verticalCenter
                                fraccion: combo.modelData.valor / combos.mayor
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: Idioma.num(combo.modelData.valor)
                                color: combo.modelData.valor > 0 ? Tema.colorOroTexto : Tema.colorTextoTenue
                                font.pixelSize: 15 * Tema.escala
                                font.bold: combo.modelData.valor > 0
                                font.family: Tema.fuenteElegante
                            }
                        }
                    }
                }
            }
        }
    }

    // Marcos
    Superficie {
        visible: cuenta.pestana === 1
        tipo: "panel"
        radio: 13 * Tema.escala
        anchors.left: hueco.left
        anchors.right: hueco.right
        anchors.top: hueco.top
        height: Math.min(hueco.height - 12 * Tema.escala, 270 * Tema.escala)
        Column {
            anchors.centerIn: parent
            width: parent.width - 32 * Tema.escala
            spacing: 14 * Tema.escala
            Row {
                id: filaMarcos
                width: parent.width
                Repeater {
                    model: [{ t: "hierro", n: 1 }, { t: "bronce", n: 5 }, { t: "plata", n: 15 }, { t: "oro", n: 25 }, { t: "platino", n: 50 }]
                    delegate: Column {
                        id: tier
                        required property var modelData
                        readonly property bool conseguido: cuenta.ganadas >= modelData.n || (modelData.t === "hierro" && cuenta.marcoBasico)
                        width: filaMarcos.width / 5
                        spacing: 3 * Tema.escala
                        Item {
                            width: parent.width
                            height: 84 * Tema.escala
                            opacity: tier.conseguido ? 1 : 0.4
                            Avatar {
                                anchors.centerIn: parent
                                tamano: (cuenta.marco === tier.modelData.t ? 66 : 54) * Tema.escala
                                letra: cuenta.nombre.charAt(0).toUpperCase()
                                accountId: cuenta.accountId
                                marco: tier.modelData.t
                            }
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: Idioma.t("marco_" + tier.modelData.t)
                            color: cuenta.marco === tier.modelData.t ? Tema.colorOroTexto : Tema.colorTexto
                            font.pixelSize: 17 * Tema.escala
                            font.bold: true
                            font.family: Tema.fuenteElegante
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: tier.conseguido ? Idioma.t("texto_conseguido")
                                : tier.modelData.n === 1 ? Idioma.t("cuenta_una_victoria") : Idioma.tf("cuenta_victorias", [tier.modelData.n])
                            color: Tema.colorTextoTenue
                            font.pixelSize: 14 * Tema.escala
                            font.family: Tema.fuenteElegante
                        }
                    }
                }
            }
            BarraProgreso {
                visible: cuenta.ganadas < 50
                width: parent.width
                height: 12 * Tema.escala
                fraccion: cuenta.ganadas / Math.max(1, cuenta.proximoUmbral)
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: cuenta.ganadas >= 50 ? Idioma.tf("texto_marco_maximo", [Idioma.t("marco_platino")])
                    : Idioma.tf("cuenta_faltan_victorias", [cuenta.proximoUmbral - cuenta.ganadas, cuenta.proximoMarco])
                color: Tema.colorTexto
                font.pixelSize: 16 * Tema.escala
                font.family: Tema.fuenteElegante
            }
        }
    }

    // Logros
    ListView {
        id: listaLogros
        visible: cuenta.pestana === 2
        anchors.fill: hueco
        clip: true
        spacing: 7 * Tema.escala
        bottomMargin: 12 * Tema.escala
        model: cuenta.logros
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: IndicadorFino {}
        header: Item {
            width: listaLogros.width
            height: 42 * Tema.escala
            Text {
                id: textoHechos
                y: 4 * Tema.escala
                text: Idioma.tf("etiqueta_logros_desbloqueados", [cuenta.logrosHechos, listaLogros.count])
                color: Tema.colorTexto
                font.pixelSize: 16 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            BarraProgreso {
                anchors.left: textoHechos.right
                anchors.leftMargin: 14 * Tema.escala
                anchors.right: parent.right
                anchors.verticalCenter: textoHechos.verticalCenter
                fraccion: cuenta.logrosHechos / Math.max(1, listaLogros.count)
            }
        }
        delegate: Superficie {
            id: logro
            required property string codigo
            required property string rareza
            required property int xpRecompensa
            required property int desbloqueado
            required property int desbloqueadoEn
            required property int reclamado
            required property string nombre
            required property string descripcion
            readonly property bool hecho: desbloqueado === 1
            readonly property bool porReclamar: hecho && reclamado === 0
            readonly property color metal: cuenta.colorRareza ? cuenta.colorRareza(rareza) : Tema.colorAccent
            width: listaLogros.width - 2
            height: textosLogro.height + 20 * Tema.escala
            tipo: "panel"
            radio: 12 * Tema.escala
            colorHilo: porReclamar ? Tema.colorAccent : metal
            fuerzaHilo: porReclamar ? 1 : hecho ? 0.6 : 0.2
            AroMetal {
                id: medallaLogro
                x: 12 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                width: 42 * Tema.escala
                height: width
                interior: 0.78
                claro: Qt.lighter(logro.metal, 1.35)
                medio: logro.metal
                oscuro: Qt.darker(logro.metal, 2.4)
                opacity: logro.hecho ? 1 : 0.45
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.78
                    height: width
                    radius: width / 2
                    color: logro.hecho ? logro.metal : Qt.darker(Tema.colorPanel, 1.5)
                    IconoLinea {
                        anchors.centerIn: parent
                        width: parent.width * 0.6
                        height: width
                        nombre: logro.hecho ? "hecho" : "candado"
                        color: logro.hecho ? "#1E140A" : logro.metal
                    }
                }
            }
            Column {
                id: textosLogro
                anchors.left: medallaLogro.right
                anchors.leftMargin: 12 * Tema.escala
                anchors.right: derecha.left
                anchors.rightMargin: 10 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: logro.nombre
                    color: logro.hecho ? Tema.colorTexto : Tema.colorTextoTenue
                    font.pixelSize: 17 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: logro.descripcion
                    color: Tema.colorTextoTenue
                    lineHeight: 0.94
                    font.pixelSize: 14 * Tema.escala
                    font.family: Tema.fuenteElegante
                }
            }
            Item {
                id: derecha
                anchors.right: parent.right
                anchors.rightMargin: 12 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                width: 104 * Tema.escala
                height: parent.height
                BotonRelleno {
                    visible: logro.porReclamar
                    anchors.centerIn: parent
                    width: parent.width
                    implicitHeight: 42 * Tema.escala
                    padding: 4
                    text: Idioma.tf("cuenta_reclamar_xp", [logro.xpRecompensa])
                    onClicked: cuenta.reclamarLogro(logro.codigo)
                }
                Column {
                    visible: !logro.porReclamar
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        anchors.right: parent.right
                        text: Idioma.tf("etiqueta_xp_valor", [logro.xpRecompensa])
                        color: logro.hecho ? Tema.colorOroTexto : Tema.colorTextoTenue
                        font.pixelSize: 15 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        anchors.right: parent.right
                        text: logro.hecho ? Qt.formatDate(new Date(logro.desbloqueadoEn * 1000), "d MMM yyyy")
                                          : cuenta.progresoLogro ? cuenta.progresoLogro(logro.codigo) : ""
                        color: Tema.colorTextoTenue
                        font.pixelSize: 13.5 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                }
            }
        }
    }
}
