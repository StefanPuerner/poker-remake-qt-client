// ControlesPartida.qml (móvil) — lo que rodea a la mesa y no son acciones de juego:
// menú arriba a la izquierda, mano y ciegas, y el panel (jugada, historial, chat)
// que entra por la derecha. Sustituye al cajón fijo de la 0.15, que se comía el 27 %
// del ancho todo el rato para enseñar cosas que se miran de vez en cuando.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: ctl
    property real u: Tema.escala
    property int manoActual: 0
    property int objetivoManos: 0
    property int ciega: 0
    property bool conectado: true
    /// Minutos para que la mesa se guarde porque el servidor se reinicia: 0 = al acabar esta mano, -1 = nada.
    property int cierraEn: -1
    property bool espectador: false
    property bool cartasOcultas: false
    property alias panel: panel
    /// PC: el panel es una columna junto a la mesa, no un cajón encima de ella.
    property bool acoplado: false
    property bool panelAbierto: false
    /// Lo que el panel le quita a la mesa por la derecha.
    readonly property real hueco: acoplado ? Math.max(0, width - panel.x) : 0
    property bool menuAbierto: false
    signal abrirAjustes()
    signal abrirChuleta()
    signal alternarCartasOcultas()
    signal dejarDeObservar()

    function abrirPanel(pestana) { panel.pestana = pestana; panelAbierto = true; }
    /// Atrás de Android: cierra lo que haya abierto aquí. true si había algo.
    function consumirAtras() {
        if (menuAbierto) { menuAbierto = false; return true; }
        if (panelAbierto && !acoplado) { panelAbierto = false; return true; }
        return false;
    }

    BotonIcono {
        id: botonMenu
        x: 12 * ctl.u
        y: 10 * ctl.u
        width: Math.max(Tema.tamanoMinTactil, 46 * ctl.u)
        icono: ctl.menuAbierto ? "cerrar" : "menu"
        descripcion: Idioma.t("menu_partida")
        z: 3
        onClicked: ctl.menuAbierto = !ctl.menuAbierto
    }
    // Mano y ciegas. El punto rojo solo sale si se cae la conexión.
    Superficie {
        id: placaMano
        visible: ctl.manoActual > 0
        x: botonMenu.x
        y: botonMenu.y + botonMenu.height + 6 * ctl.u
        radio: 8 * ctl.u
        separacion: 1.5
        fuerzaHilo: ctl.cierraEn >= 0 ? 1 : 0.35
        width: Math.max(textoMano.implicitWidth, textoCiegas.implicitWidth, textoCierre.visible ? textoCierre.implicitWidth : 0) + 16 * ctl.u
        height: (ctl.cierraEn >= 0 ? 47 : 33) * ctl.u
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Column {
            anchors.centerIn: parent
            spacing: -1.5 * ctl.u
            Text {
                id: textoMano
                anchors.horizontalCenter: parent.horizontalCenter
                text: ctl.objetivoManos > 0 ? Idioma.tf("mesa_mano_de", [ctl.manoActual, ctl.objetivoManos])
                                            : Idioma.tf("mesa_mano", [ctl.manoActual])
                color: ctl.conectado ? Tema.colorTexto : Tema.colorPeligroTexto
                font.pixelSize: 11.5 * ctl.u
                font.family: Tema.fuenteElegante
            }
            Text {
                id: textoCiegas
                anchors.horizontalCenter: parent.horizontalCenter
                text: Idioma.tf("mesa_ciegas", [Idioma.num(Math.floor(ctl.ciega / 2)), Idioma.num(ctl.ciega)])
                color: Tema.colorOroTexto
                font.pixelSize: 11.5 * ctl.u
                font.family: Tema.fuenteElegante
            }
            Text {
                id: textoCierre
                visible: ctl.cierraEn >= 0
                anchors.horizontalCenter: parent.horizontalCenter
                text: ctl.cierraEn > 0 ? Idioma.tf("mesa_se_guarda", [ctl.cierraEn]) : Idioma.t("mesa_se_guarda_ya")
                color: Tema.colorTexto
                font.pixelSize: 11.5 * ctl.u
                font.bold: true
                font.family: Tema.fuenteElegante
            }
        }
    }
    BotonIcono {
        id: botonPanel
        x: ctl.width - ctl.hueco - width - 12 * ctl.u
        y: 10 * ctl.u
        width: botonMenu.width
        visible: !(ctl.acoplado && ctl.panelAbierto)
        icono: "chat"
        aviso: panel.sinLeer > 0
        descripcion: Idioma.t("panel_abrir")
        onClicked: ctl.abrirPanel(panel.sinLeer > 0 ? "chat" : panel.pestana)
    }

    // Tocar fuera cierra.
    MouseArea {
        anchors.fill: parent
        visible: ctl.menuAbierto || (ctl.panelAbierto && !ctl.acoplado)
        z: 2
        onPressed: { ctl.menuAbierto = false; if (!ctl.acoplado) ctl.panelAbierto = false; }
    }

    // ── Menú ─────────────────────────────────────────────────────────────
    Superficie {
        id: menu
        z: 3
        tipo: "panel"
        radio: 14 * ctl.u
        x: botonMenu.x
        y: botonMenu.y + botonMenu.height + 8 * ctl.u
        width: 230 * ctl.u
        height: columnaMenu.height + 20 * ctl.u
        transformOrigin: Item.TopLeft
        scale: ctl.menuAbierto ? 1 : 0.86
        opacity: ctl.menuAbierto ? 1 : 0
        visible: opacity > 0
        enabled: ctl.menuAbierto
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Column {
            id: columnaMenu
            anchors.centerIn: parent
            width: parent.width - 20 * ctl.u
            spacing: 2 * ctl.u
            component Opcion: Rectangle {
                id: opcion
                property string icono: ""
                property string texto: ""
                signal elegida()
                width: columnaMenu.width
                height: Math.max(Tema.tamanoMinTactil, 46 * ctl.u)
                radius: 9 * ctl.u
                color: areaOpcion.pressed ? Tema.conAlfa(Tema.colorAccent, 0.22) : areaOpcion.containsMouse ? Tema.conAlfa(Tema.colorAccent, 0.1) : "transparent"
                Behavior on color { ColorAnimation { duration: 90 } }
                Accessible.role: Accessible.MenuItem
                Accessible.name: texto
                IconoLinea {
                    id: dibujo
                    x: 10 * ctl.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22 * ctl.u
                    height: width
                    nombre: opcion.icono
                    color: Tema.colorOroTexto
                }
                Text {
                    anchors.left: dibujo.right
                    anchors.leftMargin: 12 * ctl.u
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: opcion.texto
                    color: Tema.colorTexto
                    elide: Text.ElideRight
                    font.pixelSize: 17 * ctl.u
                    font.family: Tema.fuenteElegante
                }
                MouseArea { id: areaOpcion; anchors.fill: parent; hoverEnabled: Tema.conRaton; cursorShape: Qt.PointingHandCursor; onClicked: { ctl.menuAbierto = false; opcion.elegida(); } }
            }
            Opcion {
                visible: !ctl.espectador
                icono: ctl.cartasOcultas ? "ojo" : "ojoTachado"
                texto: Idioma.t(ctl.cartasOcultas ? "menu_ver_cartas" : "menu_ocultar_cartas")
                onElegida: ctl.alternarCartasOcultas()
            }
            Opcion { icono: "ayuda"; texto: Idioma.t("menu_ayuda"); onElegida: ctl.abrirChuleta() }
            Opcion { icono: "ajustes"; texto: Idioma.t("menu_ajustes"); onElegida: ctl.abrirAjustes() }
            Opcion {
                visible: ctl.espectador
                icono: "atras"
                texto: Idioma.t("boton_dejar_de_observar")
                onElegida: ctl.dejarDeObservar()
            }
        }
    }

    // ── Panel ────────────────────────────────────────────────────────────
    PanelPartida {
        id: panel
        z: 3
        abierto: ctl.panelAbierto
        pegado: ctl.acoplado
        // Acoplado no puede medir en "u": la mesa (y con ella "u") depende de este ancho.
        readonly property real margen: 8 * (ctl.acoplado ? Tema.escala : ctl.u)
        y: margen
        width: ctl.acoplado ? Math.min(340 * Tema.escala, ctl.width * 0.29) : 348 * ctl.u
        height: parent.height - 2 * margen
        x: ctl.panelAbierto ? parent.width - width - (ctl.acoplado ? 0 : margen) : parent.width + 1.5 * margen
        visible: x < parent.width
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        cabecera: Item {
            width: panel.width - 24 * Tema.escala
            height: botonCerrar.height
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Idioma.t("menu_partida")
                color: Tema.colorOroTexto
                font.pixelSize: 20 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            BotonIcono {
                id: botonCerrar
                anchors.right: parent.right
                width: Math.max(Tema.tamanoMinTactil, 40 * Tema.escala)
                icono: "cerrar"
                descripcion: Idioma.t("cerrar")
                onClicked: ctl.panelAbierto = false
            }
        }
    }
}
