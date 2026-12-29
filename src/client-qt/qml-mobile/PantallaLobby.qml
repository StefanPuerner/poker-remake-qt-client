// PantallaLobby.qml — sala de espera: las sillas de la mesa que se van llenando, el
// código para invitar y el chat.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: lobby
    property string anfitrion: ""
    property bool soyAnfitrion: false
    property bool observando: false
    property string yo: ""
    property string marcoPropio: ""
    property int miAccountId: 0
    property var loadoutPropio: ({})
    property var conectados             ///< modelo con "nombre"
    property int listos: 0
    property int esperados: 0
    property var faltan: []             ///< nombres que se esperan (partida guardada)
    property string codigo: ""
    property bool puedeInvitar: false
    property var enCola: []
    property string aviso: ""
    property var mensajes
    property bool chatActivo: true
    /// La sala existe pero el servidor aún no ha dicho nada de ella.
    readonly property bool preparando: esperados <= 0 && !observando && aviso === "" && enCola.length === 0 && (!conectados || conectados.count === 0)
    signal empezar()
    signal invitar()
    signal salir()
    signal enviarChat(string texto)
    signal abrirAjustes()

    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        textoCentro: lobby.anfitrion !== "" ? Idioma.tf("titulo_sala_de", [lobby.anfitrion]) : Idioma.t("titulo_sala_espera")
        onAtras: lobby.salir()
        onAbrirAjustes: lobby.abrirAjustes()
        BotonContorno {
            id: botonCodigo
            property bool copiado: false
            visible: lobby.codigo !== "" && !lobby.preparando
            implicitHeight: 42 * Tema.escala
            text: copiado ? Idioma.t("texto_copiado") : Idioma.tf("lobby_codigo", [lobby.codigo])
            onClicked: {
                portapapeles.text = lobby.codigo;
                portapapeles.selectAll();
                portapapeles.copy();
                copiado = true;
                vuelta.restart();
            }
            Timer { id: vuelta; interval: 1500; onTriggered: botonCodigo.copiado = false }
            // QML no tiene API de portapapeles: un TextEdit oculto hace de puente.
            TextEdit { id: portapapeles; visible: false }
        }
    }

    Superficie {
        id: mesa
        tipo: "panel"
        radio: 14 * Tema.escala
        anchors.left: parent.left
        anchors.right: chat.visible ? chat.left : parent.right
        anchors.top: barra.bottom
        anchors.bottom: parent.bottom
        anchors.margins: 12 * Tema.escala
        anchors.topMargin: 10 * Tema.escala

        Column {
            id: rotulos
            visible: !lobby.preparando
            anchors.top: parent.top
            anchors.topMargin: 14 * Tema.escala
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 18 * Tema.escala
            anchors.rightMargin: 18 * Tema.escala
            spacing: 2 * Tema.escala
            Text {
                visible: lobby.esperados > 0
                text: Idioma.tf("lobby_sentados", [lobby.listos, lobby.esperados])
                color: Tema.colorTexto
                font.pixelSize: 21 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: lobby.aviso !== "" ? lobby.aviso : lobby.observando ? Idioma.t("etiqueta_observando")
                    : Idioma.t(lobby.soyAnfitrion ? "lobby_pista_anfitrion" : "lobby_pista")
                color: lobby.aviso !== "" ? Tema.colorOroTexto : Tema.colorTextoTenue
                font.pixelSize: 15 * Tema.escala
                font.family: Tema.fuenteElegante
            }
            Text {
                visible: lobby.enCola.length > 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: Idioma.tf("etiqueta_esperando_sentarse", [lobby.enCola.join(", ")])
                color: Tema.colorTextoTenue
                font.pixelSize: 15 * Tema.escala
                font.family: Tema.fuenteElegante
            }
        }

        // Una silla por plaza: ocupada, o hueco esperando.
        Flow {
            id: sillas
            readonly property int plazas: Math.max(lobby.esperados, lobby.conectados ? lobby.conectados.count : 0)
            readonly property int porFila: plazas * 78 * Tema.escala <= mesa.width - 24 * Tema.escala ? Math.max(1, plazas) : Math.ceil(plazas / 2)
            readonly property real anchoSilla: Math.min(150 * Tema.escala, (mesa.width - 24 * Tema.escala) / Math.max(1, porFila))
            readonly property real tam: Math.min((mesa.height > 420 * Tema.escala ? 68 : 46) * Tema.escala, anchoSilla * 0.5)
            width: porFila * anchoSilla + 1  // el redondeo mandaba la última a otra fila
            anchors.horizontalCenter: parent.horizontalCenter
            y: rotulos.y + rotulos.height + Math.max(0, (botones.y - rotulos.y - rotulos.height - height) / 2)
            Repeater {
                model: sillas.plazas
                delegate: Item {
                    id: silla
                    required property int index
                    readonly property string nombre: lobby.conectados && index < lobby.conectados.count ? lobby.conectados.get(index).nombre : ""
                    readonly property bool mia: nombre !== "" && nombre === lobby.yo
                    width: sillas.anchoSilla
                    height: sillas.tam * 1.5 + 24 * Tema.escala
                    Loader {
                        x: parent.width / 2
                        y: sillas.tam * 0.75
                        active: silla.nombre !== ""
                        sourceComponent: Avatar {
                            x: -width / 2
                            y: -height / 2
                            readonly property var puesto: silla.mia ? lobby.loadoutPropio : ({})
                            tamano: sillas.tam
                            letra: silla.nombre.charAt(0).toUpperCase()
                            accountId: silla.mia ? lobby.miAccountId : 0
                            marco: silla.mia ? lobby.marcoPropio : ""
                            textura: puesto.textura || ""
                            efecto: puesto.efecto || ""
                            decoracionLateral1: puesto.decoracionLateral1 || ""
                            decoracionLateral2: puesto.decoracionLateral2 || ""
                            decoracionSuperior: puesto.decoracionSuperior || ""
                            acabadoLateral1: puesto.acabadoLateral1 || ""
                            acabadoLateral2: puesto.acabadoLateral2 || ""
                            acabadoSuperior: puesto.acabadoSuperior || ""
                            NumberAnimation on scale { from: 0.6; to: 1; duration: 260; easing.type: Easing.OutBack }
                        }
                    }
                    MarcoHueco {
                        visible: silla.nombre === ""
                        x: (parent.width - width) / 2
                        y: sillas.tam * 0.75 - height / 2
                        width: sillas.tam
                        height: width
                        radius: width / 2
                        IconoLinea {
                            visible: lobby.puedeInvitar
                            anchors.centerIn: parent
                            width: parent.width * 0.44
                            height: width
                            nombre: "mas"
                            color: Tema.colorOroTexto
                        }
                    }
                    Text {
                        anchors.bottom: parent.bottom
                        width: parent.width - 6 * Tema.escala
                        x: 3 * Tema.escala
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: silla.nombre !== "" ? silla.nombre
                            : lobby.faltan[silla.index - (lobby.conectados ? lobby.conectados.count : 0)] || Idioma.t("lobby_libre")
                        color: silla.nombre === "" ? Tema.colorTextoTenue : silla.mia ? Tema.colorOroTexto : Tema.colorTexto
                        font.pixelSize: 15 * Tema.escala
                        font.bold: silla.nombre !== ""
                        font.family: Tema.fuenteElegante
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: silla.nombre === "" && lobby.puedeInvitar
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: lobby.invitar()
                    }
                }
            }
        }

        // Con bots se pasa por aquí un instante, sin nadie a quien esperar.
        Column {
            visible: lobby.preparando
            anchors.centerIn: parent
            spacing: 14 * Tema.escala
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12 * Tema.escala
                Repeater {
                    model: ["S", "H", "C", "D"]
                    delegate: PaloIcono {
                        id: paloEspera
                        required property string modelData
                        required property int index
                        width: 26 * Tema.escala
                        height: width
                        letraPalo: modelData
                        colorPalo: Tema.colorOroTexto
                        opacity: 0.25
                        SequentialAnimation on opacity {
                            running: lobby.preparando && lobby.visible
                            loops: Animation.Infinite
                            PauseAnimation { duration: paloEspera.index * 140 }
                            NumberAnimation { to: 1; duration: 200 }
                            NumberAnimation { to: 0.25; duration: 340 }
                            PauseAnimation { duration: (3 - paloEspera.index) * 140 + 160 }
                        }
                    }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Idioma.t("lobby_preparando")
                color: Tema.colorTexto
                font.pixelSize: 19 * Tema.escala
                font.family: Tema.fuenteElegante
            }
        }

        Row {
            id: botones
            visible: !lobby.preparando
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 13 * Tema.escala
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10 * Tema.escala
            BotonContorno {
                // El anfitrión ya tiene dos botones; para salir, la flecha de arriba.
                visible: !lobby.soyAnfitrion
                implicitHeight: 48 * Tema.escala
                text: Idioma.t(lobby.observando ? "boton_dejar_de_observar" : "boton_abandonar_sala")
                onClicked: lobby.salir()
            }
            BotonContorno {
                visible: lobby.puedeInvitar
                implicitHeight: 48 * Tema.escala
                text: Idioma.t("boton_invitar_amigos")
                onClicked: lobby.invitar()
            }
            BotonRelleno {
                visible: lobby.soyAnfitrion
                implicitHeight: 48 * Tema.escala
                text: Idioma.t("boton_empezar_ahora")
                onClicked: lobby.empezar()
            }
        }
    }

    ChatBox {
        id: chat
        visible: lobby.chatActivo && !lobby.observando && !lobby.preparando
        activo: visible
        anchors.right: parent.right
        anchors.top: mesa.top
        anchors.bottom: mesa.bottom
        anchors.rightMargin: 12 * Tema.escala
        width: Math.min(330 * Tema.escala, lobby.width * 0.36)
        radius: 14 * Tema.escala
        modelo: lobby.mensajes
        miNombre: lobby.yo
        onEnviar: (texto) => lobby.enviarChat(texto)
    }
}
