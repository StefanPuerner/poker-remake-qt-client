// PantallaSalas.qml (móvil) — "Elige mesa": cada sala es una mesa en pequeño con sus
// asientos. Un toque la abre (PopupSala: unirse u observar). Las partidas guardadas
// comparten la pantalla; entrar con código es una ventana, no una pestaña.
//
// Sin conexión, la misma pantalla enseña las partidas locales guardadas.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: raiz
    required property var salas
    required property var guardadas
    required property bool offline
    required property bool viendoGuardadas
    required property bool refrescandoSalas
    required property bool refrescandoGuardadas
    required property string mensajeError
    /// El servidor se va a reiniciar y no abre mesas.
    property bool cerrado: false
    property bool permiteLocal: true
    signal crearSalaPedido()
    signal jugarConBots()
    signal verGuardadasPedido(bool ver)
    signal refrescarSalasPedido()
    signal refrescarGuardadasPedido()
    signal abrirSalaPedido(string salaId, string nombre, int conectados, int esperados)
    signal reanudarPedido(string archivo)
    signal renombrarGuardadaPedido(string archivo)
    signal borrarGuardadaPedido(string archivo)
    signal unirsePorCodigoPedido(string codigo)
    signal abrirAjustes()
    signal atras()

    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        textoCentro: raiz.offline ? Idioma.t("titulo_partida_local") : Idioma.t("salas_elige")
        onAtras: raiz.atras()
        onAbrirAjustes: raiz.abrirAjustes()

        BotonContorno {
            visible: !raiz.offline
            text: Idioma.t("salas_guardadas")
            activo: raiz.viendoGuardadas
            sinSombra: true
            implicitHeight: 42 * Tema.escala
            onClicked: raiz.verGuardadasPedido(!raiz.viendoGuardadas)
        }
        BotonContorno {
            visible: !raiz.offline && !raiz.cerrado
            text: Idioma.t("salas_codigo")
            sinSombra: true
            implicitHeight: 42 * Tema.escala
            onClicked: campoCodigo.abrir("")
        }
        BotonRelleno {
            visible: raiz.offline || !raiz.cerrado
            text: raiz.offline ? Idioma.t("boton_partida_local_corto") : Idioma.t("salas_crear")
            implicitHeight: 42 * Tema.escala
            onClicked: raiz.crearSalaPedido()
        }
    }
    CampoEmergente {
        id: campoCodigo
        parent: Overlay.overlay
        etiqueta: Idioma.t("placeholder_codigo_sala")
        maxLongitud: 6
        onAceptado: (texto) => { if (texto.trim() !== "") raiz.unirsePorCodigoPedido(texto.trim().toUpperCase()); }
    }

    AvisoError {
        id: aviso
        anchors.top: barra.bottom
        anchors.topMargin: 10 * Tema.escala
        anchors.horizontalCenter: parent.horizontalCenter
        texto: raiz.mensajeError
    }

    // ── Salas ────────────────────────────────────────────────────────────
    GridView {
        id: rejilla
        visible: !raiz.viendoGuardadas && !raiz.offline && !raiz.cerrado
        anchors.top: aviso.visible ? aviso.bottom : barra.bottom
        anchors.topMargin: 8 * Tema.escala
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 12 * Tema.escala
        anchors.rightMargin: 12 * Tema.escala
        anchors.bottom: parent.bottom
        clip: true
        cellWidth: Math.floor(width / Math.max(2, Math.round(width / (262 * Tema.escala))))
        cellHeight: cellWidth * 0.55
        model: raiz.salas
        ScrollIndicator.vertical: IndicadorFino {}
        header: CabeceraPullRefrescar {
            vista: rejilla
            refrescando: raiz.refrescandoSalas
            onRefrescar: raiz.refrescarSalasPedido()
        }
        delegate: Item {
            id: celda
            required property var model
            width: rejilla.cellWidth
            height: rejilla.cellHeight
            MesaMini {
                anchors.fill: parent
                anchors.margins: 6 * Tema.escala
                nombre: celda.model.nombre !== "" ? celda.model.nombre : celda.model.id
                ocupados: celda.model.conectados
                asientos: celda.model.esperados
                onPulsada: raiz.abrirSalaPedido(celda.model.id, celda.model.nombre, celda.model.conectados, celda.model.esperados)
            }
        }
        add: Transition { NumberAnimation { properties: "opacity,scale"; from: 0.6; to: 1; duration: 200; easing.type: Easing.OutCubic } }
    }
    PantallaVacia {
        visible: rejilla.visible && rejilla.count === 0
        anchors.centerIn: rejilla
        palo: "H"
        texto: Idioma.t("vacio_sin_salas")
        textoBoton: Idioma.t("salas_crear")
        onPulsado: raiz.crearSalaPedido()
    }

    PantallaVacia {
        visible: raiz.cerrado && !raiz.viendoGuardadas && !raiz.offline
        anchors.centerIn: rejilla
        palo: "D"
        texto: Idioma.t("salas_actualizando")
        textoBoton: raiz.permiteLocal ? Idioma.t("salas_mientras_bots") : ""
        onPulsado: raiz.jugarConBots()
    }

    // ── Partidas guardadas ───────────────────────────────────────────────
    ListView {
        id: lista
        visible: raiz.viendoGuardadas || raiz.offline
        anchors.top: aviso.visible ? aviso.bottom : barra.bottom
        anchors.topMargin: 12 * Tema.escala
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 24 * Tema.escala, 760 * Tema.escala)
        clip: true
        spacing: 9 * Tema.escala
        bottomMargin: 12 * Tema.escala
        model: raiz.guardadas
        ScrollIndicator.vertical: IndicadorFino {}
        header: CabeceraPullRefrescar {
            vista: lista
            refrescando: raiz.refrescandoGuardadas
            onRefrescar: raiz.refrescarGuardadasPedido()
        }
        delegate: Superficie {
            id: fila
            required property string archivo
            required property string fecha
            required property int humanos
            required property int bots
            property bool confirmando: false
            width: lista.width
            height: 64 * Tema.escala
            tipo: "panel"
            radio: 12 * Tema.escala
            Column {
                anchors.left: parent.left
                anchors.right: acciones.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16 * Tema.escala
                anchors.rightMargin: 10 * Tema.escala
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: fila.archivo.replace(/\.pok$/, "").replace(/_/g, " ")
                    color: Tema.colorTexto
                    font.pixelSize: 17 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: Idioma.tf("guardada_detalle", [fila.fecha, fila.humanos, fila.bots])
                    color: Tema.colorTextoTenue
                    font.pixelSize: 13 * Tema.escala
                }
            }
            Row {
                id: acciones
                anchors.right: parent.right
                anchors.rightMargin: 9 * Tema.escala
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8 * Tema.escala
                BotonIcono {
                    icono: "lapiz"
                    descripcion: Idioma.t("boton_renombrar")
                    onClicked: raiz.renombrarGuardadaPedido(fila.archivo)
                }
                BotonContorno {
                    // Dos toques para borrar: el segundo lo dice con palabras.
                    text: fila.confirmando ? Idioma.t("boton_confirmar_borrado") : Idioma.t("boton_borrar")
                    colorBorde: Tema.colorPeligro
                    onClicked: fila.confirmando ? raiz.borrarGuardadaPedido(fila.archivo) : fila.confirmando = true
                }
                BotonRelleno {
                    text: Idioma.t("boton_reanudar")
                    onClicked: raiz.reanudarPedido(fila.archivo)
                }
            }
        }
    }
    PantallaVacia {
        visible: lista.visible && lista.count === 0
        anchors.centerIn: lista
        palo: "C"
        texto: Idioma.t("vacio_sin_guardadas")
        textoBoton: raiz.offline ? Idioma.t("boton_partida_local_corto") : ""
        onPulsado: raiz.crearSalaPedido()
    }
}
