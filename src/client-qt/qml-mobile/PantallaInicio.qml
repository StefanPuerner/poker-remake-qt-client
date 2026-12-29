// PantallaInicio.qml — la puerta: quién eres. Con servidor, cuenta o invitado; sin él,
// lo que se puede jugar sin conexión. Con sesión guardada no llega a verse.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: inicio
    property bool comprobando: true
    property bool conectado: false
    property bool permiteLocal: true
    /// Nombre de la última cuenta usada aquí; "" = ninguna.
    property string cuentaGuardada: ""
    property string mensajeError: ""
    property string version: ""
    property string versionNueva: ""
    signal entrar()
    signal crearCuenta()
    signal entrarInvitado()
    /// conCuenta: con el progreso de cuentaGuardada.
    signal jugarSinConexion(bool conCuenta)
    signal abrirAjustes()
    signal salir()
    /// El puente del cliente web (PaginaWeb.hpp); null en las aplicaciones. Una
    /// página no se puede cerrar a sí misma: en su sitio va la pantalla completa.
    property var navegador: null
    readonly property real k: Math.min(width / 900, height / 416)

    Tapete {
        anchors.fill: parent
        elipse: true
        centro: Qt.point(width / 2, height * 0.17)
        radios: Qt.size(width * 0.56, height * 0.70)
    }
    Row {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14 * Tema.escala
        spacing: 10 * Tema.escala
        BotonIcono {
            icono: "ajustes"
            descripcion: Idioma.t("menu_ajustes")
            onClicked: inicio.abrirAjustes()
        }
        BotonIcono {
            visible: inicio.navegador !== null && inicio.navegador.admiteCompleta
            icono: inicio.navegador !== null && inicio.navegador.completa ? "reducir" : "completa"
            descripcion: Idioma.t("boton_pantalla_completa")
            onClicked: inicio.navegador.alternarCompleta()
        }
        BotonIcono {
            visible: inicio.navegador === null
            icono: "cerrar"
            descripcion: Idioma.t("boton_salir")
            onClicked: inicio.salir()
        }
    }
    AvisoError {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 14 * Tema.escala
        anchoMaximo: inicio.width - 300 * Tema.escala
        z: 5
        texto: inicio.mensajeError
    }

    // ── Izquierda: el nombre del juego sobre una mano ────────────────────
    Item {
        id: marca
        width: 340 * inicio.k
        height: 250 * inicio.k
        x: inicio.width / 2 - width - 24 * inicio.k
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: [{ v: "A", p: "C", g: -13, x: -46 }, { v: "K", p: "H", g: 0, x: 0 }, { v: "Q", p: "S", g: 13, x: 46 }]
            delegate: Carta {
                required property var modelData
                codigo: modelData.v + modelData.p
                width: 82 * inicio.k
                height: width * 1.4
                x: marca.width / 2 - width / 2 + modelData.x * inicio.k
                y: (Math.abs(modelData.g) > 0 ? 9 : 0) * inicio.k
                rotation: modelData.g
            }
        }
        Superficie {
            y: 128 * inicio.k
            anchors.horizontalCenter: parent.horizontalCenter
            width: titulo.width + 48 * inicio.k
            height: 88 * inicio.k
            tipo: "panel"
            radio: 14 * inicio.k
            fuerzaHilo: 0.5
            Column {
                anchors.centerIn: parent
                Text {
                    id: titulo
                    text: "PokerRemake"
                    color: Tema.colorTexto
                    font.pixelSize: 40 * inicio.k
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Texas Hold'em"
                    color: Tema.colorOroTexto
                    font.pixelSize: 17 * inicio.k
                    font.family: Tema.fuenteElegante
                }
            }
        }
    }

    // ── Derecha: por dónde se entra ──────────────────────────────────────
    Superficie {
        x: inicio.width / 2 + 24 * inicio.k
        anchors.verticalCenter: parent.verticalCenter
        width: 300 * inicio.k
        height: opciones.height + 40 * inicio.k
        tipo: "panel"
        radio: 15 * inicio.k
        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Column {
            id: opciones
            anchors.centerIn: parent
            width: parent.width - 40 * inicio.k
            spacing: 11 * inicio.k
            component Opcion: BotonContorno {
                width: opciones.width
                implicitHeight: Math.max(Tema.tamanoMinTactil, 48 * inicio.k)
                tamanoTexto: 18 * inicio.k
                radioBorde: 11 * inicio.k
            }
            component OpcionOro: BotonRelleno {
                width: opciones.width
                implicitHeight: Math.max(Tema.tamanoMinTactil, 50 * inicio.k)
                tamanoTexto: 19 * inicio.k
                radioBorde: 11 * inicio.k
            }
            component Nota: Text {
                width: opciones.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: Tema.colorTextoTenue
                font.pixelSize: 14 * inicio.k
                font.family: Tema.fuenteElegante
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8 * inicio.k
                Rectangle {
                    id: luz
                    anchors.verticalCenter: parent.verticalCenter
                    width: 9 * inicio.k
                    height: width
                    radius: width / 2
                    color: inicio.comprobando ? Tema.colorTextoTenue : inicio.conectado ? "#7FC98A" : Tema.colorPeligroTexto
                    SequentialAnimation on opacity {
                        running: inicio.comprobando && inicio.visible
                        loops: Animation.Infinite
                        onStopped: luz.opacity = 1
                        NumberAnimation { to: 0.25; duration: 500 }
                        NumberAnimation { to: 1; duration: 500 }
                    }
                }
                Text {
                    text: Idioma.t(inicio.comprobando ? "conexion_comprobando" : inicio.conectado ? "conexion_conectado" : "conexion_sin_conexion")
                    color: Tema.colorTextoTenue
                    font.pixelSize: 14 * inicio.k
                    font.family: Tema.fuenteElegante
                }
            }
            OpcionOro { visible: inicio.conectado; text: Idioma.t("boton_iniciar_sesion"); onClicked: inicio.entrar() }
            Opcion { visible: inicio.conectado; text: Idioma.t("boton_crear_cuenta"); onClicked: inicio.crearCuenta() }
            Opcion { visible: inicio.conectado; text: Idioma.t("boton_entrar_invitado"); onClicked: inicio.entrarInvitado() }

            readonly property bool sinServidor: inicio.permiteLocal && !inicio.conectado && !inicio.comprobando
            OpcionOro {
                visible: opciones.sinServidor && inicio.cuentaGuardada !== ""
                text: Idioma.t("boton_jugar_sin_conexion")
                onClicked: inicio.jugarSinConexion(true)
            }
            Nota {
                visible: opciones.sinServidor
                text: inicio.cuentaGuardada !== "" ? Idioma.tf("offline_como_usuario", [inicio.cuentaGuardada]) : Idioma.t("offline_sin_cuenta_cacheada")
            }
            Opcion {
                visible: opciones.sinServidor
                text: Idioma.t("boton_jugar_como_invitado")
                onClicked: inicio.jugarSinConexion(false)
            }
        }
    }
    Text {
        visible: inicio.version !== ""
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 14 * Tema.escala
        text: "v" + inicio.version + (inicio.versionNueva !== "" ? "  ·  " + Idioma.tf("inicio_version_nueva", [inicio.versionNueva]) : "")
        color: inicio.versionNueva !== "" ? Tema.colorOroTexto : Tema.colorTextoMuyTenue
        font.pixelSize: 13 * Tema.escala
    }
}
