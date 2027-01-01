// BandejaServidor.qml — reiniciar el servidor sin cortar a nadie (dentro de
// PopupFuncionalidadesAdmin, solo PC): qué mesas hay, y esperar a que acaben. Al acabar la última
// el servidor sale solo y lo vuelve a levantar systemd o Docker (ver Cierre.hpp).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

Item {
    id: bandeja
    property bool activa: false      ///< A la vista: se pregunta cada poco.
    property bool responde: true
    property int segundos: -1        ///< Hasta la hora límite; 0 = guardándose, -1 = no se reinicia.
    property real desde: 0
    property var mesas: []           ///< [{ nombre, jugadores, mano (0 = sin empezar), manos }]
    property int espera: 1           ///< índice en "plazos"
    readonly property var plazos: [10, 30, 60]
    readonly property bool cerrando: segundos >= 0
    /// Solo si se había pedido. Que no conteste, sin más, no es un reinicio: un servidor anterior
    /// a esta función cierra la conexión sin decir nada.
    readonly property bool reiniciando: cerrando && (!responde || mesas.length === 0)
    readonly property bool sinRespuesta: !responde && !cerrando
    /// minutos: "" = solo mirar, "-1" = dejarlo estar, "0" = ya.
    signal pedir(string minutos)
    onActivaChanged: if (activa) { espera = 1; pedir(""); }
    Timer { interval: 2500; repeat: true; running: bandeja.activa; onTriggered: bandeja.pedir("") }

    function recibir(estado) {
        responde = estado.responde;
        if (!responde) return;
        segundos = estado.segundos;
        desde = estado.desde;
        // Sin rehacer la lista si no ha cambiado: perdería el sitio.
        if (JSON.stringify(estado.mesas) !== JSON.stringify(mesas)) mesas = estado.mesas;
    }
    implicitHeight: 400 * Tema.escala

    ListView {
        id: lista
        visible: !bandeja.reiniciando && !bandeja.sinRespuesta
        width: 265 * Tema.escala
        height: parent.height
        clip: true
        spacing: 6 * Tema.escala
        model: bandeja.mesas
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: IndicadorFino {}
        delegate: FilaBandeja {
            required property var modelData
            width: lista.width - 2
            enabled: false
            icono: "persona"
            titulo: modelData.nombre
            detalle: modelData.mano > 0 ? Idioma.tf("admin_mesa_detalle", [modelData.jugadores, modelData.mano, modelData.manos])
                                        : Idioma.tf("admin_mesa_espera", [modelData.jugadores])
        }
    }
    PantallaVacia {
        visible: lista.visible && lista.count === 0
        anchors.centerIn: lista
        width: lista.width
        palo: "S"
        texto: Idioma.t("admin_sin_mesas")
    }
    PantallaVacia {
        visible: bandeja.reiniciando
        anchors.centerIn: parent
        palo: "D"
        texto: Idioma.t("admin_reiniciando") + "\n" + Idioma.t("admin_reiniciando_detalle")
    }
    PantallaVacia {
        visible: bandeja.sinRespuesta
        anchors.centerIn: parent
        palo: "C"
        texto: Idioma.t("admin_servidor_sin_respuesta")
    }
    component Linea: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        color: Tema.colorTextoTenue
        font.pixelSize: 16 * Tema.escala
        font.family: Tema.fuenteElegante
    }
    Item {
        visible: !bandeja.reiniciando && !bandeja.sinRespuesta
        anchors.left: lista.right
        anchors.leftMargin: 20 * Tema.escala
        anchors.right: parent.right
        height: parent.height
        Column {
            width: parent.width
            spacing: 14 * Tema.escala
            Text {
                text: Idioma.t(bandeja.cerrando ? "admin_reinicio_marcha" : "admin_reinicio")
                color: Tema.colorOroTexto
                font.pixelSize: 21 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Linea { visible: !bandeja.cerrando; text: Idioma.t("admin_reinicio_que_pasa") }
            Linea { visible: !bandeja.cerrando && bandeja.desde > 0; text: Idioma.tf("admin_reinicio_desde", [Idioma.fechaHora(bandeja.desde)]) }
            MarcoHueco {
                visible: bandeja.cerrando
                width: parent.width
                height: estado.height + 32 * Tema.escala
                Column {
                    id: estado
                    x: 16 * Tema.escala
                    y: 16 * Tema.escala
                    width: parent.width - 32 * Tema.escala
                    spacing: 6 * Tema.escala
                    Linea {
                        color: Tema.colorTexto
                        font.pixelSize: 22 * Tema.escala
                        text: Idioma.tf("admin_reinicio_quedan", [bandeja.mesas.length])
                    }
                    Linea {
                        text: bandeja.segundos <= 0 ? Idioma.t("admin_reinicio_guardando")
                            : Idioma.tf("admin_reinicio_limite", [new Date(Date.now() + bandeja.segundos * 1000).toLocaleString(Qt.locale(Idioma.actual), "HH:mm"),
                                                                  Math.ceil(bandeja.segundos / 60)])
                    }
                }
            }
        }
        Column {
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 9 * Tema.escala
            readonly property bool eligiendo: !bandeja.cerrando && bandeja.mesas.length > 0
            Linea { visible: parent.eligiendo; font.pixelSize: 14 * Tema.escala; text: Idioma.t("admin_reinicio_esperar") }
            SelectorSegmentado {
                visible: parent.eligiendo
                opciones: bandeja.plazos.map((m) => Idioma.tf("minutos", [m]))
                seleccionado: bandeja.espera
                onElegido: (indice) => bandeja.espera = indice
            }
            BotonRelleno {
                visible: !bandeja.cerrando
                width: parent.width
                text: Idioma.t(bandeja.mesas.length > 0 ? "admin_reiniciar_al_acabar" : "admin_reiniciar")
                onClicked: bandeja.pedir(String(bandeja.plazos[bandeja.espera]))
            }
            Row {
                id: enMarcha
                visible: bandeja.cerrando
                width: parent.width
                spacing: 9 * Tema.escala
                readonly property bool puedeYa: bandeja.segundos > 0
                BotonContorno {
                    width: enMarcha.puedeYa ? (parent.width - parent.spacing) / 2 : parent.width
                    text: Idioma.t("admin_reinicio_cancelar")
                    onClicked: bandeja.pedir("-1")
                }
                BotonContorno {
                    visible: enMarcha.puedeYa
                    width: (parent.width - parent.spacing) / 2
                    colorBorde: Tema.colorPeligro
                    text: Idioma.t("admin_reinicio_ya")
                    onClicked: bandeja.pedir("0")
                }
            }
        }
    }
}
