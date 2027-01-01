// PantallaAmigos.qml — tus amigos (tocar abre el chat; tocar el avatar, su perfil),
// añadir gente (buscar por nombre o de tus últimas mesas), las solicitudes y, si has
// bloqueado a alguien, la lista de bloqueados.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: pagina
    property int pestana: 0         ///< 0 amigos, 1 añadir, 2 solicitudes, 3 bloqueados
    property var amigos
    property var encontrados
    property var recientes
    property var solicitudes
    property var bloqueados
    /// La pestaña sale si hay alguien bloqueado, y no se va mientras estás en ella: al
    /// desbloquear a la última persona, la lista se queda vacía y lo dice.
    readonly property bool conBloqueados: pestana === 3 || (!!bloqueados && bloqueados.count > 0)
    function esAmigo(accountId) {
        for (var i = 0; amigos && i < amigos.count; i++) if (amigos.get(i).accountId === accountId) return true;
        return false;
    }
    property int pendientes: 0
    property string mensaje: ""
    property string buscado: ""
    signal pestanaElegida(int indice)
    signal chatear(int accountId, string username, string estado)
    signal verPerfil(int accountId)
    signal buscar(string texto)
    signal pedirAmistad(string username)
    signal responder(int solicitudId, bool aceptar)
    signal desbloquear(int accountId, string username)
    signal atras()
    signal abrirAjustes()
    onVisibleChanged: if (visible) buscado = ""

    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        textoCentro: Idioma.t("portada_amigos")
        onAtras: pagina.atras()
        onAbrirAjustes: pagina.abrirAjustes()
        SelectorSegmentado {
            width: Math.min((pagina.conBloqueados ? 560 : 430) * Tema.escala, pagina.width * (pagina.conBloqueados ? 0.62 : 0.52))
            anchors.verticalCenter: parent.verticalCenter
            opciones: [Idioma.t("tab_amigos"), Idioma.t("amigos_anadir"), Idioma.t("tab_solicitudes")].concat(pagina.conBloqueados ? [Idioma.t("tab_bloqueados")] : [])
            avisos: [false, false, pagina.pendientes > 0]
            seleccionado: pagina.pestana
            onElegido: (indice) => pagina.pestanaElegida(indice)
        }
    }
    AvisoError {
        id: aviso
        anchors.top: barra.bottom
        anchors.topMargin: 8 * Tema.escala
        anchors.horizontalCenter: parent.horizontalCenter
        texto: pagina.mensaje
    }
    Item {
        id: hueco
        anchors.top: aviso.visible ? aviso.bottom : barra.bottom
        anchors.topMargin: 10 * Tema.escala
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 24 * Tema.escala, 1100 * Tema.escala)
    }

    // ── Amigos ───────────────────────────────────────────────────────────
    GridView {
        id: rejilla
        visible: pagina.pestana === 0
        anchors.fill: hueco
        clip: true
        cellWidth: Math.floor(width / Math.max(1, Math.floor(width / (285 * Tema.escala))))
        cellHeight: 88 * Tema.escala
        model: pagina.amigos
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: IndicadorFino {}
        delegate: Item {
            id: celda
            required property var model
            readonly property bool enLinea: Idioma.enLinea(model.estado)
            width: rejilla.cellWidth
            height: rejilla.cellHeight
            Superficie {
                anchors.fill: parent
                anchors.margins: 4 * Tema.escala
                tipo: "panel"
                radio: 12 * Tema.escala
                fuerzaHilo: celda.model.noLeidos > 0 ? 1 : 0.35
                pulsado: areaCelda.pressed
                realzado: areaCelda.containsMouse
                scale: areaCelda.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: areaCelda.pressed ? 70 : 190; easing.type: areaCelda.pressed ? Easing.OutQuad : Easing.OutBack } }
                MouseArea {
                    id: areaCelda
                    anchors.fill: parent
                    hoverEnabled: Tema.conRaton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pagina.chatear(celda.model.accountId, celda.model.username, celda.model.estado)
                }
                Item {
                    id: retrato
                    x: 8 * Tema.escala
                    width: 64 * Tema.escala
                    height: parent.height
                    Avatar {
                        anchors.centerIn: parent
                        tamano: 40 * Tema.escala
                        opacity: celda.enLinea ? 1 : 0.6
                        letra: celda.model.username.charAt(0).toUpperCase()
                        accountId: celda.model.accountId
                        marco: Tema.marcoPorPartidasGanadas(celda.model.partidasGanadas, celda.model.tieneMarcoBasico)
                        textura: celda.model.textura
                        efecto: celda.model.efecto
                        decoracionLateral1: celda.model.decoracionLateral1
                        decoracionLateral2: celda.model.decoracionLateral2
                        decoracionSuperior: celda.model.decoracionSuperior
                        acabadoLateral1: celda.model.acabadoLateral1
                        acabadoLateral2: celda.model.acabadoLateral2
                        acabadoSuperior: celda.model.acabadoSuperior
                    }
                    Rectangle {
                        visible: celda.enLinea
                        x: parent.width / 2 + 13 * Tema.escala
                        y: parent.height / 2 + 13 * Tema.escala
                        width: 13 * Tema.escala
                        height: width
                        radius: width / 2
                        color: celda.model.estado === "CONECTADO" ? "#6FBF7C" : Tema.colorAccent
                        border.width: 2
                        border.color: Tema.colorPanel
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pagina.verPerfil(celda.model.accountId)
                    }
                }
                Column {
                    anchors.left: retrato.right
                    anchors.leftMargin: 6 * Tema.escala
                    anchors.right: sinLeer.visible ? sinLeer.left : parent.right
                    anchors.rightMargin: 12 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: celda.model.username
                        color: Tema.colorTexto
                        font.pixelSize: 18 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: celda.model.ultimoTexto !== ""
                              ? (celda.model.ultimoEsMio ? Idioma.t("prefijo_tu_dos_puntos") : "") + celda.model.ultimoTexto
                              : Idioma.t("placeholder_toca_chatear")
                        color: celda.model.noLeidos > 0 ? Tema.colorTexto : Tema.colorTextoTenue
                        font.pixelSize: 14.5 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        visible: celda.enLinea
                        text: Idioma.presencia(celda.model.estado)
                        color: Tema.colorOroTexto
                        font.pixelSize: 13 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                }
                Superficie {
                    id: sinLeer
                    visible: celda.model.noLeidos > 0
                    tipo: "oro"
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(height, cuenta.implicitWidth + 12 * Tema.escala)
                    height: 26 * Tema.escala
                    radio: height / 2
                    Text {
                        id: cuenta
                        anchors.centerIn: parent
                        text: celda.model.noLeidos > 9 ? "9+" : celda.model.noLeidos
                        color: Tema.colorSobreOro
                        font.pixelSize: 15 * Tema.escala
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                }
            }
        }
    }
    PantallaVacia {
        visible: rejilla.visible && rejilla.count === 0
        anchors.centerIn: hueco
        palo: "H"
        texto: Idioma.t("amigos_ninguno")
        textoBoton: Idioma.t("amigos_anadir")
        onPulsado: pagina.pestanaElegida(1)
    }

    // ── Añadir ───────────────────────────────────────────────────────────
    component FilaPersona: Superficie {
        id: persona
        property int accountId: 0
        property string username: ""
        default property alias botones: filaBotones.data
        width: ListView.view ? ListView.view.width - 2 : 0
        height: 62 * Tema.escala
        tipo: "panel"
        radio: 12 * Tema.escala
        MouseArea { anchors.fill: parent; onClicked: pagina.verPerfil(persona.accountId) }
        Avatar {
            id: suAvatar
            x: 16 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            tamano: 34 * Tema.escala
            letra: persona.username.charAt(0).toUpperCase()
            accountId: persona.accountId
        }
        Text {
            anchors.left: suAvatar.right
            anchors.leftMargin: 14 * Tema.escala
            anchors.right: filaBotones.left
            anchors.rightMargin: 10 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: persona.username
            color: Tema.colorTexto
            font.pixelSize: 18 * Tema.escala
            font.bold: true
            font.family: Tema.fuenteElegante
        }
        Row {
            id: filaBotones
            anchors.right: parent.right
            anchors.rightMargin: 9 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8 * Tema.escala
        }
    }
    CampoDatos {
        id: campoBuscar
        visible: pagina.pestana === 1
        anchors.top: hueco.top
        anchors.horizontalCenter: hueco.horizontalCenter
        width: Math.min(hueco.width, 760 * Tema.escala)
        etiqueta: Idioma.t("etiqueta_buscar_jugadores_movil")
        pista: Idioma.t("placeholder_buscar_username_movil")
        onValorChanged: { pagina.buscado = valor; if (valor !== "") pagina.buscar(valor); }
        Connections { target: pagina; function onBuscadoChanged() { if (pagina.buscado === "") campoBuscar.valor = ""; } }
    }
    Text {
        id: rotuloAnadir
        visible: pagina.pestana === 1 && listaAnadir.count > 0
        anchors.left: campoBuscar.left
        anchors.leftMargin: 4 * Tema.escala
        anchors.top: campoBuscar.bottom
        anchors.topMargin: 9 * Tema.escala
        text: Idioma.t(pagina.buscado !== "" ? "amigos_encontrados" : "amigos_recientes")
        color: Tema.colorOroTexto
        font.pixelSize: 15 * Tema.escala
        font.bold: true
        font.family: Tema.fuenteElegante
    }
    ListView {
        id: listaAnadir
        visible: pagina.pestana === 1
        anchors.left: campoBuscar.left
        anchors.right: campoBuscar.right
        anchors.top: rotuloAnadir.bottom
        anchors.topMargin: 5 * Tema.escala
        anchors.bottom: parent.bottom
        clip: true
        spacing: 7 * Tema.escala
        bottomMargin: 12 * Tema.escala
        model: pagina.buscado !== "" ? pagina.encontrados : pagina.recientes
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: IndicadorFino {}
        delegate: FilaPersona {
            id: candidato
            required property var model
            accountId: model.accountId
            username: model.username
            readonly property bool esAmigo: pagina.esAmigo(accountId)
            BotonContorno {
                implicitHeight: 44 * Tema.escala
                enabled: !candidato.esAmigo && candidato.model.pendiente !== 1
                text: Idioma.t(candidato.esAmigo ? "ya_amigos" : candidato.model.pendiente === 1 ? "estado_solicitud_enviada" : "amigos_anadir")
                onClicked: pagina.pedirAmistad(candidato.model.username)
            }
        }
    }
    PantallaVacia {
        visible: listaAnadir.visible && listaAnadir.count === 0
        anchors.centerIn: listaAnadir
        palo: "C"
        texto: Idioma.t(pagina.buscado !== "" ? "amigos_no_encontrado" : "amigos_sin_recientes")
    }

    // ── Solicitudes ──────────────────────────────────────────────────────
    ListView {
        id: listaSolicitudes
        visible: pagina.pestana === 2
        anchors.top: hueco.top
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: hueco.horizontalCenter
        width: Math.min(hueco.width, 760 * Tema.escala)
        clip: true
        spacing: 7 * Tema.escala
        bottomMargin: 12 * Tema.escala
        model: pagina.solicitudes
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: IndicadorFino {}
        delegate: FilaPersona {
            id: solicitud
            required property var model
            accountId: model.fromAccountId
            username: model.fromUsername
            BotonContorno {
                implicitHeight: 44 * Tema.escala
                text: Idioma.t("boton_rechazar")
                onClicked: pagina.responder(solicitud.model.solicitudId, false)
            }
            BotonRelleno {
                implicitHeight: 44 * Tema.escala
                text: Idioma.t("boton_aceptar")
                onClicked: pagina.responder(solicitud.model.solicitudId, true)
            }
        }
    }
    PantallaVacia {
        visible: listaSolicitudes.visible && listaSolicitudes.count === 0
        anchors.centerIn: hueco
        palo: "D"
        texto: Idioma.t("vacio_solicitudes")
    }

    // ── Bloqueados ───────────────────────────────────────────────────────
    Text {
        id: notaBloqueados
        visible: pagina.pestana === 3 && listaBloqueados.count > 0
        anchors.top: hueco.top
        anchors.left: listaBloqueados.left
        anchors.right: listaBloqueados.right
        wrapMode: Text.WordWrap
        text: Idioma.t("bloqueados_nota")
        color: Tema.colorTextoTenue
        font.pixelSize: 15 * Tema.escala
        font.family: Tema.fuenteElegante
    }
    ListView {
        id: listaBloqueados
        visible: pagina.pestana === 3
        anchors.top: notaBloqueados.bottom
        anchors.topMargin: 9 * Tema.escala
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: hueco.horizontalCenter
        width: Math.min(hueco.width, 760 * Tema.escala)
        clip: true
        spacing: 7 * Tema.escala
        bottomMargin: 12 * Tema.escala
        model: pagina.bloqueados
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: IndicadorFino {}
        delegate: FilaPersona {
            id: bloqueado
            required property var model
            accountId: model.accountId
            username: model.username
            BotonContorno {
                implicitHeight: 44 * Tema.escala
                text: Idioma.t("persona_desbloquear")
                onClicked: pagina.desbloquear(bloqueado.model.accountId, bloqueado.model.username)
            }
        }
    }
    PantallaVacia {
        visible: listaBloqueados.visible && listaBloqueados.count === 0
        anchors.centerIn: hueco
        palo: "S"
        texto: Idioma.t("bloqueados_ninguno")
    }
}
