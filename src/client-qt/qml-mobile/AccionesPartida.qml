// AccionesPartida.qml — todo lo que puedes HACER en la mesa, siempre en el mismo
// sitio: retirarse abajo a la izquierda; pasar/igualar y subir abajo a la derecha.
// Se superpone a Mesa.qml y usa su misma unidad "u".
//
// Según el momento enseña un grupo u otro (nunca dos a la vez):
//   tu turno        retirarse, igualar, fichas de subida, deslizador y subir
//   turno de otro   lo que harás cuando te toque (preacciones)
//   fin de la mano  siguiente, abandonar, guardar, enseñar cartas
//   sin fichas      recomprar
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: acc
    property real u: Tema.escala
    /// PC: enseña la tecla de cada acción.
    property bool atajos: false

    property bool tuTurno: false
    property bool enMano: false          ///< sentado, con cartas y sin retirarse
    property int aPagar: 0
    property int saldo: 0
    property int minSubida: 0
    property int maxSubida: 0            ///< 0 = no se puede subir
    property int bote: 0
    property int ciega: 0
    property int apuestaCalle: 0         ///< lo que ya llevas puesto en esta calle
    property bool confirmarAllIn: false
    property bool votoAbierto: false
    property int votoSegundos: 0
    property bool votoConPlazo: false
    property bool esperandoVotos: false
    property bool soyHost: false
    property bool puedeMostrarCartas: false
    property bool puedoRecomprar: false
    property bool recompraSolicitada: false

    signal accion(string tipo, int cantidad)
    signal recomprar()
    signal seguir()
    signal abandonar()
    signal guardar()
    signal mostrarCartas()

    // ── Estado de la subida ──────────────────────────────────────────────
    /// Lo que subes POR ENCIMA de igualar.
    property int subida: 0
    property bool confirmando: false
    readonly property bool puedeSubir: maxSubida > 0
    /// La subida máxima es todo lo que tienes (en límite de bote, puede no serlo).
    readonly property bool maximoEsTodo: aPagar + maxSubida >= saldo
    readonly property bool vaTodo: puedeSubir && maximoEsTodo && subida >= maxSubida
    /// Igualar ya te deja sin fichas.
    readonly property bool igualarEsTodo: aPagar > 0 && aPagar >= saldo

    function nuevoTurno() {
        confirmando = false;
        // De partida, una ciega: en No-Limit sin mínima el mínimo es 1 ficha, y
        // "Subir a 21" no es lo que quiere nadie.
        subida = Math.max(minSubida, Math.min(maxSubida, ciega));
        if (previa !== "") reloj.restart();
    }
    function fijar(v) {
        confirmando = false;
        subida = Math.max(minSubida, Math.min(maxSubida, Math.round(v)));
    }
    /// Subir una fracción del bote (contando que antes igualas).
    function porBote(f) { return Math.max(minSubida, Math.min(maxSubida, Math.round((bote + aPagar) * f))); }

    function retirarse() { if (tuTurno) accion("FOLD", 0); }
    function igualar() {
        if (!tuTurno) return;
        if (aPagar > 0) accion("CALL", Math.min(aPagar, saldo));
        else accion("CHECK", 0);
    }
    function subir() {
        if (!tuTurno || !puedeSubir) return;
        if (vaTodo) {
            if (confirmarAllIn && !confirmando) { confirmando = true; return; }
            confirmando = false;
            accion("ALL_IN", saldo);
        } else {
            accion("RAISE", Math.min(aPagar + subida, saldo));
        }
    }

    // ── Teclado (PC) ─────────────────────────────────────────────────────
    // Escribiendo en el chat no saltan: el campo de texto se queda la tecla.
    readonly property bool _teclado: atajos && visible && enabled
    Shortcut { enabled: acc._teclado && acc.tuTurno; sequence: "F"; onActivated: acc.retirarse() }
    Shortcut { enabled: acc._teclado && acc.tuTurno; sequence: "C"; onActivated: acc.igualar() }
    Shortcut { enabled: acc._teclado && acc.tuTurno && acc.puedeSubir; sequence: "R"; onActivated: acc.subir() }
    Shortcut { enabled: acc._teclado && acc.tuTurno && acc.puedeSubir; sequence: "1"; onActivated: acc.fijar(acc.porBote(0.5)) }
    Shortcut { enabled: acc._teclado && acc.tuTurno && acc.puedeSubir; sequence: "2"; onActivated: acc.fijar(acc.porBote(0.75)) }
    Shortcut { enabled: acc._teclado && acc.tuTurno && acc.puedeSubir; sequence: "3"; onActivated: acc.fijar(acc.porBote(1)) }
    Shortcut { enabled: acc._teclado && acc.tuTurno && acc.puedeSubir; sequence: "4"; onActivated: acc.fijar(acc.maxSubida) }
    Shortcut { enabled: acc._teclado && acc.votoAbierto && !acc.tuTurno; sequence: "Space"; onActivated: acc.seguir() }

    // ── Preacciones ──────────────────────────────────────────────────────
    /// "" | "pasarRetirar" | "pasar" | "igualar"
    property string previa: ""
    onEnManoChanged: if (!enMano) previa = ""
    // Un instante a la vista antes de jugarse sola: que se note que era tu turno.
    Timer {
        id: reloj
        interval: 420
        onTriggered: {
            var p = acc.previa;
            acc.previa = "";
            if (!acc.tuTurno) return;
            if (p === "pasarRetirar") { if (acc.aPagar > 0) acc.retirarse(); else acc.igualar(); }
            else if (p === "pasar") { if (acc.aPagar === 0) acc.igualar(); }
            // "Lo que sea" no incluye jugárselo todo si pediste confirmarlo.
            else if (p === "igualar") { if (!(acc.igualarEsTodo && acc.confirmarAllIn)) acc.igualar(); }
        }
    }

    // ── Piezas ───────────────────────────────────────────────────────────
    // Un grupo entra subiendo un poco y se va sin hacer ruido.
    component Grupo: Item {
        id: grupo
        property bool activo: false
        anchors.fill: parent
        enabled: activo
        opacity: activo ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: grupo.activo ? 190 : 110; easing.type: Easing.OutQuad } }
        transform: Translate {
            y: grupo.activo ? 0 : 16 * acc.u
            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }
    }
    component Tecla: Text {
        visible: acc.atajos && text !== ""
        anchors.right: parent ? parent.right : undefined
        anchors.top: parent ? parent.top : undefined
        anchors.rightMargin: 8 * acc.u
        anchors.topMargin: 4 * acc.u
        color: Tema.colorTextoTenue
        font.pixelSize: 10 * acc.u
        font.bold: true
    }
    readonly property real _alto: 56 * u
    readonly property real _base: height - _alto - 14 * u
    readonly property real _der: width - 16 * u
    readonly property real _letra: 18 * u

    // ── Tu turno ─────────────────────────────────────────────────────────
    Grupo {
        activo: acc.tuTurno
        BotonContorno {
            x: 14 * acc.u
            y: acc._base
            width: 130 * acc.u
            height: acc._alto
            tamanoTexto: acc._letra
            radioBorde: 12 * acc.u
            colorBorde: Tema.colorPeligro
            text: Idioma.t("boton_retirarse")
            onClicked: acc.retirarse()
            Tecla { text: "F" }
        }
        BotonContorno {
            id: botonIgualar
            width: (acc.puedeSubir ? 146 : 308) * acc.u
            height: acc._alto
            x: acc._der - 308 * acc.u
            y: acc._base
            tamanoTexto: acc._letra
            radioBorde: 12 * acc.u
            text: acc.aPagar <= 0 ? Idioma.t("boton_pasar")
                  : acc.igualarEsTodo ? Idioma.tf("accion_todo", [Idioma.num(acc.saldo)])
                  : Idioma.tf("accion_igualar", [Idioma.num(acc.aPagar)])
            onClicked: acc.igualar()
            Tecla { text: "C" }
        }
        BotonRelleno {
            visible: acc.puedeSubir
            width: 154 * acc.u
            height: acc._alto
            x: acc._der - width
            y: acc._base
            tamanoTexto: acc._letra
            radioBorde: 12 * acc.u
            colorBorde: acc.confirmando ? Tema.colorPeligro : Tema.colorAccent
            text: acc.confirmando ? Idioma.t("accion_confirmar_todo")
                  : acc.vaTodo ? Idioma.tf("accion_todo", [Idioma.num(acc.saldo)])
                  : Idioma.tf(acc.aPagar + acc.apuestaCalle > 0 ? "accion_subir_a" : "accion_apostar",
                              [Idioma.num(acc.apuestaCalle + acc.aPagar + acc.subida)])
            onClicked: acc.subir()
            Tecla { text: "R"; color: Tema.colorSobreOro }
        }
        Deslizador {
            id: desliz
            visible: acc.puedeSubir
            x: acc._der - 308 * acc.u
            y: acc._base - 52 * acc.u
            width: 216 * acc.u
            height: 44 * acc.u
            minimo: acc.minSubida
            maximo: acc.maxSubida
            valor: acc.subida
            paso: Math.max(1, Math.round(acc.ciega / 2))
            onMovido: (v) => acc.fijar(v)
        }
        // La cantidad exacta: se toca y se escribe.
        EntradaCantidad {
            visible: acc.puedeSubir
            x: acc._der - width
            y: acc._base - 50 * acc.u
            width: 82 * acc.u
            height: 40 * acc.u
            letra: 17 * acc.u
            valor: acc.apuestaCalle + acc.aPagar + acc.subida
            onEscrito: (v) => acc.fijar(v - acc.apuestaCalle - acc.aPagar)
        }
        Row {
            visible: acc.puedeSubir
            x: acc._der - width - 2 * acc.u
            y: acc._base - 122 * acc.u
            spacing: 22 * acc.u
            Repeater {
                model: [
                    { t: "ficha_medio", v: "voz_medio", f: 0.5, c: "#C4342B" },
                    { t: "ficha_tres_cuartos", v: "voz_tres_cuartos", f: 0.75, c: "#2C9050" },
                    { t: "ficha_bote", v: "voz_bote", f: 1, c: "#3568BC" },
                    { t: "ficha_todo", v: "voz_todo", f: 0, c: "#4A4A4A" }
                ]
                delegate: FichaApuesta {
                    id: fichaSalto
                    required property var modelData
                    required property int index
                    readonly property int cantidad: modelData.f === 0 ? acc.maxSubida : acc.porBote(modelData.f)
                    width: 60 * acc.u
                    texto: Idioma.t(modelData.t)
                    descripcion: Idioma.t(modelData.v)
                    colorFicha: modelData.c
                    colorMuesca: modelData.f === 0 ? "#E0AC58" : "#F5E9D2"
                    // Un salto que ya es el máximo sobra: para eso está "Todo".
                    enabled: modelData.f === 0 || cantidad < acc.maxSubida
                    elegida: enabled && acc.subida === cantidad
                             && (index === 0 || acc.porBote([0.5, 0.75, 1][index - 1] || 1) !== cantidad || modelData.f === 0)
                    onPulsada: acc.fijar(cantidad)
                    Tecla { text: String(fichaSalto.index + 1); anchors.rightMargin: -6 * acc.u; anchors.topMargin: -6 * acc.u; color: Tema.colorTexto }
                }
            }
        }
    }

    // ── Turno de otro: qué harás cuando te toque ─────────────────────────
    Grupo {
        activo: acc.enMano && !acc.tuTurno && !acc.votoAbierto && !acc.puedoRecomprar && acc.saldo > 0
        Column {
            x: acc._der - width
            y: acc.height - height - 14 * acc.u
            width: 214 * acc.u
            spacing: 7 * acc.u
            Repeater {
                model: [ { k: "pasarRetirar", t: "previa_pasar_retirar" }, { k: "pasar", t: "previa_pasar" }, { k: "igualar", t: "previa_igualar" } ]
                delegate: Superficie {
                    id: opcion
                    required property var modelData
                    readonly property bool marcada: acc.previa === modelData.k
                    width: 214 * acc.u
                    height: 43 * acc.u
                    radio: 11 * acc.u
                    pulsado: areaOpcion.pressed || marcada
                    realzado: areaOpcion.containsMouse
                    fuerzaHilo: marcada ? 1 : 0.42
                    scale: areaOpcion.pressed ? 0.97 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: Idioma.t(modelData.t)
                    Accessible.checked: marcada
                    MarcoHueco {
                        id: casilla
                        x: 12 * acc.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20 * acc.u
                        height: width
                        radius: width / 2
                        Superficie {
                            anchors.centerIn: parent
                            width: 12 * acc.u
                            height: width
                            tipo: "oro"
                            radio: width / 2
                            sombra: false
                            scale: opcion.marcada ? 1 : 0
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        }
                    }
                    Text {
                        anchors.left: casilla.right
                        anchors.leftMargin: 10 * acc.u
                        anchors.right: parent.right
                        anchors.rightMargin: 10 * acc.u
                        anchors.verticalCenter: parent.verticalCenter
                        text: Idioma.t(opcion.modelData.t)
                        color: opcion.marcada ? Tema.colorOroTexto : Tema.colorTexto
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 9 * acc.u
                        font.pixelSize: 16 * acc.u
                        font.bold: opcion.marcada
                        font.family: Tema.fuenteElegante
                    }
                    MouseArea {
                        id: areaOpcion
                        anchors.fill: parent
                        hoverEnabled: Tema.conRaton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: acc.previa = opcion.marcada ? "" : opcion.modelData.k
                    }
                }
            }
        }
    }

    // ── Fin de la mano ───────────────────────────────────────────────────
    Grupo {
        activo: acc.votoAbierto && !acc.tuTurno
        BotonContorno {
            x: 14 * acc.u
            y: acc._base
            width: 130 * acc.u
            height: acc._alto
            tamanoTexto: acc._letra
            radioBorde: 12 * acc.u
            colorBorde: Tema.colorPeligro
            text: Idioma.t("fin_abandonar")
            onClicked: acc.abandonar()
        }
        Column {
            x: acc._der - width
            y: acc.height - height - 14 * acc.u
            width: 236 * acc.u
            spacing: 8 * acc.u
            // Sin fichas y con la votación abierta: que recomprar no quede escondido.
            BotonContorno {
                visible: acc.puedoRecomprar
                enabled: !acc.recompraSolicitada
                width: parent.width
                height: 46 * acc.u
                tamanoTexto: 16 * acc.u
                radioBorde: 12 * acc.u
                text: acc.recompraSolicitada ? Idioma.t("texto_enviada_corta") : Idioma.t("boton_recomprar")
                onClicked: acc.recomprar()
            }
            BotonContorno {
                visible: acc.puedeMostrarCartas
                width: parent.width
                height: 46 * acc.u
                tamanoTexto: 16 * acc.u
                radioBorde: 12 * acc.u
                text: Idioma.t("fin_ensenar")
                onClicked: acc.mostrarCartas()
            }
            BotonContorno {
                visible: acc.soyHost
                width: parent.width
                height: 46 * acc.u
                tamanoTexto: 16 * acc.u
                radioBorde: 12 * acc.u
                text: Idioma.t("fin_guardar")
                onClicked: acc.guardar()
            }
            BotonRelleno {
                width: parent.width
                height: acc._alto
                tamanoTexto: acc._letra
                radioBorde: 12 * acc.u
                text: Idioma.t("fin_siguiente_mano") + (acc.votoConPlazo && acc.votoSegundos > 0 ? " (" + acc.votoSegundos + ")" : "")
                onClicked: acc.seguir()
            }
        }
    }

    // ── Sin fichas ───────────────────────────────────────────────────────
    Grupo {
        activo: acc.puedoRecomprar && !acc.votoAbierto && !acc.tuTurno
        BotonRelleno {
            x: acc._der - width
            y: acc._base
            width: 214 * acc.u
            height: acc._alto
            tamanoTexto: acc._letra
            radioBorde: 12 * acc.u
            enabled: !acc.recompraSolicitada
            text: acc.recompraSolicitada ? Idioma.t("texto_enviada_corta") : Idioma.t("boton_recomprar")
            onClicked: acc.recomprar()
        }
    }
}
