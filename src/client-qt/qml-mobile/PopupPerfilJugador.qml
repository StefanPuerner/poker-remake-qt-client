// PopupPerfilJugador.qml (móvil) — mismo rol que el de escritorio (ver
// src/client-qt/qml/PopupPerfilJugador.qml): perfil público de OTRO
// jugador, con el mismo bloque de estadísticas que la pestaña Cuenta del
// cajón lateral. DUPLICADO a propósito, no extraído a un componente
// compartido -- ver el comentario largo en la versión de escritorio.
//
// Puesto al día 2026-09-01 (Fase M0 del port de progresión a móvil, ver
// memoria qt_mobile_progression_port_plan) con la "parte A" de
// visibilidad a otros jugadores (loadout completo + CajaTitulo + % de
// logros) y el avatar más grande, los dos ya hechos en escritorio el
// mismo día. Avatar 56→80px (no 96 como escritorio, a propósito -- este
// popup es más estrecho en móvil) y el propio popup 320→360px.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

PopupRoyal {
    id: popup
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(740 * Tema.escala, (parent ? parent.width : 740) - 28 * Tema.escala)
    padding: 18 * Tema.escala

    /// De Main.qml: si es amigo o está bloqueado, y si la ficha es la tuya (sin opciones).
    property bool esAmigo: false
    property bool bloqueado: false
    property bool soyYo: false
    signal accionPersona(string accion, int accountId, string username)
    function abrirOpciones() { opciones.abrir(); }

    property string servidorHost
    property int servidorPuerto
    property int accountId: -1
    // Catálogo de la tienda -- SOLO para resolver nombre/rareza del
    // título ajeno (ver CajaTitulo más abajo). Pasado desde Main.qml en
    // vez de leer un id de la ventana raíz directo -- no es alcanzable
    // desde aquí (fichero separado, pragma ComponentBehavior: Bound).
    property var tiendaCrudo: []
    function objetoTiendaPorCodigo(codigo) {
        if (codigo === "") return null;
        for (var i = 0; i < popup.tiendaCrudo.length; i++) {
            if (popup.tiendaCrudo[i].codigo === codigo) return popup.tiendaCrudo[i];
        }
        // De temporada: puede llevar uno que en tu catálogo no sale.
        const nombre = Temporadas.nombreObjeto(codigo);
        if (nombre !== "") return { codigo: codigo, nombre: nombre, rareza: "oro" };
        return null;
    }
    function colorRareza(r) {
        return r === "oro" ? "#e3bb82" : r === "plata" ? "#9aa4ab" : r === "bronce" ? "#c98f5f" : "#7d848f";
    }
    // Nombre de combinación de póker (mejor mano) -- mismo mapa/motivo que
    // el gemelo comboLocalizado() de Main.qml (fichero separado, sin acceso
    // a sus funciones -- ver el comentario de cabecera de este fichero).
    // Fecha corta DD/MM/AA: toLocaleDateString() da el formato largo ("viernes, 11 de
    // septiembre de 2026"), que no cabe en la columna de valor y se solapaba con la
    // etiqueta.
    function fechaCorta(unixSegundos) {
        var d = new Date(unixSegundos * 1000);
        var dosDigitos = function(n) { return (n < 10 ? "0" : "") + n; };
        return dosDigitos(d.getDate()) + "/" +
               dosDigitos(d.getMonth() + 1) + "/" +
               dosDigitos(d.getFullYear() % 100);
    }

    function comboLocalizado(comboEs) { return Idioma.combo(comboEs); }

    readonly property var perfil: redcliente.perfilJugador
    readonly property bool datosListos: perfil.accountId === popup.accountId

    function abrir(id) {
        popup.accountId = id;
        redcliente.consultarPerfilJugador(popup.servidorHost, popup.servidorPuerto, id);
        popup.open();
    }

    contentItem: Item {
        implicitHeight: Math.max(tarjeta.height, Math.min(datos.contentHeight, (popup.parent ? popup.parent.height : 400) - 24 * Tema.escala - 2 * popup.padding))

        PantallaVacia {
            visible: !popup.datosListos || popup.perfil.existe !== true
            anchors.centerIn: parent
            texto: Idioma.t(popup.datosListos ? "texto_jugador_no_existe" : "texto_cargando_perfil")
        }
        Column {
            id: tarjeta
            visible: popup.datosListos && popup.perfil.existe === true
            width: 190 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4 * Tema.escala
            Item {
                width: parent.width
                height: 146 * Tema.escala
                Avatar {
                    anchors.centerIn: parent
                    letra: (popup.perfil.username || "").charAt(0).toUpperCase()
                    accountId: popup.accountId
                    tamano: 84 * Tema.escala
                    marco: Tema.marcoPorPartidasGanadas(popup.perfil.partidasGanadas || 0, popup.perfil.tieneMarcoBasico === true)
                    textura: popup.perfil.textura || ""
                    efecto: popup.perfil.efecto || ""
                    decoracionLateral1: popup.perfil.decoracionLateral1 || ""
                    decoracionLateral2: popup.perfil.decoracionLateral2 || ""
                    decoracionSuperior: popup.perfil.decoracionSuperior || ""
                    acabadoLateral1: popup.perfil.acabadoLateral1 || ""
                    acabadoLateral2: popup.perfil.acabadoLateral2 || ""
                    acabadoSuperior: popup.perfil.acabadoSuperior || ""
                }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: popup.perfil.username || ""
                color: Tema.colorTexto
                font.pixelSize: 24 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            CajaTitulo {
                readonly property var infoTitulo: popup.objetoTiendaPorCodigo(popup.perfil.titulo || "")
                visible: infoTitulo !== null && infoTitulo !== undefined && !tituloPodio.visible
                anchors.horizontalCenter: parent.horizontalCenter
                nombre: infoTitulo ? infoTitulo.nombre : ""
                colorTier: popup.colorRareza(infoTitulo ? infoTitulo.rareza : "")
            }
            TituloTemporada {
                id: tituloPodio
                readonly property var c: Temporadas.leer(popup.perfil.titulo || "")
                visible: c !== null && c.pieza === "titulo"
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                height: 34 * Tema.escala
                tema: visible ? c.tema : "origen"
                puesto: visible ? c.puesto : 1
            }
            // Podios de temporadas pasadas: una placa por cada uno.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2 * Tema.escala
                visible: podios.count > 0
                Repeater {
                    id: podios
                    model: (popup.perfil.podios || "").split(";").filter(p => p !== "").slice(0, 5)
                    delegate: Image {
                        required property string modelData
                        readonly property var c: modelData.split(":")
                        width: 34 * Tema.escala
                        height: width
                        mipmap: true
                        source: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/piezas/placa_" + c[0] + "_" + c[1] + ".png"
                        Accessible.name: Idioma.tf("temporada_puesto_en", [c[1], Temporadas.nombre(c[0])])
                    }
                }
            }
            Text {
                visible: (popup.perfil.logrosTotal || 0) > 0
                width: parent.width
                topPadding: 4 * Tema.escala
                horizontalAlignment: Text.AlignHCenter
                text: Idioma.tf("perfil_logros", [popup.perfil.logrosDesbloqueados || 0, popup.perfil.logrosTotal || 0])
                color: Tema.colorTextoTenue
                font.pixelSize: 15 * Tema.escala
                font.family: Tema.fuenteElegante
            }
        }
        Flickable {
            id: datos
            visible: tarjeta.visible
            anchors.left: tarjeta.right
            anchors.leftMargin: 14 * Tema.escala
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            contentHeight: numeros.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: IndicadorFino {}
            Column {
                id: numeros
                width: datos.width - 4 * Tema.escala
                spacing: 9 * Tema.escala
                Item {
                    width: parent.width
                    height: cerrar.height
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Idioma.t("cuenta_numeros_suyos")
                        color: Tema.colorOroTexto
                        font.pixelSize: 17 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    BotonPersona {
                        id: opciones
                        visible: !popup.soyYo
                        anchors.right: cerrar.left
                        anchors.rightMargin: 8 * Tema.escala
                        esAmigo: popup.esAmigo
                        bloqueado: popup.bloqueado
                        onElegida: (accion) => popup.accionPersona(accion, popup.accountId, popup.perfil.username || "")
                    }
                    BotonIcono {
                        id: cerrar
                        anchors.right: parent.right
                        width: 42 * Tema.escala
                        icono: "cerrar"
                        descripcion: Idioma.t("boton_cerrar")
                        onClicked: popup.close()
                    }
                }
                Text {
                    visible: (popup.perfil.partidasJugadas || 0) === 0
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: Idioma.t("texto_sin_estadisticas_ajenas")
                    color: Tema.colorTexto
                    font.pixelSize: 17 * Tema.escala
                    font.family: Tema.fuenteElegante
                }
                Grid {
                    id: rejilla
                    visible: (popup.perfil.partidasJugadas || 0) > 0
                    width: parent.width
                    columns: 3
                    spacing: 7 * Tema.escala
                    Repeater {
                        model: [
                            { etiqueta: Idioma.t("stat_partidas_ganadas"), valor: Idioma.num(popup.perfil.partidasGanadas || 0) + " / " + Idioma.num(popup.perfil.partidasJugadas || 0) },
                            { etiqueta: Idioma.t("stat_ratio_victorias"), valor: Math.round(100 * (popup.perfil.partidasGanadas || 0) / (popup.perfil.partidasJugadas || 1)) + " %" },
                            { etiqueta: Idioma.t("stat_mayor_bote_ganado"), valor: Idioma.num(popup.perfil.mayorBote || 0), ficha: true },
                            { etiqueta: Idioma.t("stat_manos_ganadas"), valor: Idioma.num(popup.perfil.manosGanadas || 0) + " / " + Idioma.num(popup.perfil.manosJugadas || 0) },
                            { etiqueta: Idioma.tf("cuenta_racha_mejor", [popup.perfil.rachaMaxima || 0]), valor: (popup.perfil.rachaActual || 0) + "" },
                            { etiqueta: Idioma.t("stat_mejor_mano") + ((popup.perfil.mejorManoFecha || 0) > 0 ? " · " + popup.fechaCorta(popup.perfil.mejorManoFecha) : ""),
                              valor: (popup.perfil.mejorManoFecha || 0) > 0 ? popup.comboLocalizado(popup.perfil.mejorManoNombre) : "—" }
                        ]
                        delegate: CasillaNumero {
                            required property var modelData
                            width: (rejilla.width - 2 * rejilla.spacing) / 3
                            height: 66 * Tema.escala
                            etiqueta: modelData.etiqueta
                            valor: modelData.valor
                            ficha: modelData.ficha === true
                        }
                    }
                }
                Grid {
                    id: combos
                    visible: rejilla.visible
                    width: parent.width
                    columns: 2
                    columnSpacing: 22 * Tema.escala
                    rowSpacing: 2 * Tema.escala
                    Repeater {
                        model: [
                            ["combo_escalera_real", popup.perfil.vecesEscaleraReal], ["combo_escalera", popup.perfil.vecesEscalera],
                            ["combo_escalera_color", popup.perfil.vecesEscaleraColor], ["combo_trio", popup.perfil.vecesTrio],
                            ["combo_poker", popup.perfil.vecesPoker], ["combo_doble_pareja", popup.perfil.vecesDoblePareja],
                            ["combo_full_house", popup.perfil.vecesFullHouse], ["combo_pareja", popup.perfil.vecesPareja],
                            ["combo_color", popup.perfil.vecesColor], ["combo_carta_alta", popup.perfil.vecesCartaAlta]
                        ]
                        delegate: Item {
                            id: combo
                            required property var modelData
                            readonly property int veces: modelData[1] || 0
                            width: (combos.width - combos.columnSpacing) / 2
                            height: 22 * Tema.escala
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Idioma.t(combo.modelData[0])
                                color: combo.veces > 0 ? Tema.colorTexto : Tema.colorTextoTenue
                                font.pixelSize: 15 * Tema.escala
                                font.family: Tema.fuenteElegante
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: Idioma.num(combo.veces)
                                color: combo.veces > 0 ? Tema.colorOroTexto : Tema.colorTextoTenue
                                font.pixelSize: 15 * Tema.escala
                                font.bold: combo.veces > 0
                                font.family: Tema.fuenteElegante
                            }
                        }
                    }
                }
            }
        }
    }
}
