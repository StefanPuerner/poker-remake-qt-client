// PanelPartida.qml — Jugada, Historial y Chat de la partida. En el móvil es un
// cajón que entra por la derecha (ControlesPartida.qml); en el PC, la columna fija.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: panel
    property var modeloHistorial
    property var modeloChat
    property string miNombre: ""
    /// Los espectadores leen el chat pero no escriben.
    property bool soloLectura: false
    property string comboActual: ""
    property string comboProbable: ""
    property string comboMaxima: ""
    /// Con tus cartas ocultas, la jugada las delataría.
    property bool cartasOcultas: false
    property int aPagar: 0
    property int bote: 0
    property bool tuTurno: false
    property string resumenMano: ""
    /// Panel a la vista: solo entonces se dan por leídos los mensajes.
    property bool abierto: true
    /// "jugada" | "historial" | "chat"
    property string pestana: "jugada"
    readonly property var _pestanas: ["jugada", "historial", "chat"]
    property int sinLeer: 0
    property int _conteoPrevio: 0
    property alias cabecera: huecoCabecera.data
    onPestanaChanged: _leer()
    onAbiertoChanged: _leer()
    function _leer() { if (abierto && pestana === "chat") sinLeer = 0; }
    Connections {
        target: panel.modeloChat
        function onCountChanged() {
            var n = panel.modeloChat.count;
            if (n > panel._conteoPrevio && !(panel.abierto && panel.pestana === "chat")) panel.sinLeer += n - panel._conteoPrevio;
            if (n === 0) panel.sinLeer = 0;
            panel._conteoPrevio = n;
        }
    }

    function _html(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
    function _colorTipo(tipo) {
        switch (tipo) {
            case "fold": case "error": return Tema.colorPeligroTexto;
            case "agresion": case "showdown": return Tema.colorAccent;
            default: return Tema.colorTextoTenue;
        }
    }

    /// PC: columna pegada al borde (el fondo se sale por arriba, por abajo y por la derecha).
    property bool pegado: false
    Superficie {
        anchors.fill: parent
        readonly property real fuera: panel.pegado ? -26 * Tema.escala : 0
        anchors.topMargin: fuera
        anchors.bottomMargin: fuera
        anchors.rightMargin: fuera
        tipo: "panel"
        radio: 14 * Tema.escala
    }

    Item {
        anchors.fill: parent
        anchors.margins: 12 * Tema.escala

        Item {
            id: huecoCabecera
            width: parent.width
            height: childrenRect.height
        }
        SelectorSegmentado {
            id: selector
            anchors.top: huecoCabecera.bottom
            anchors.topMargin: huecoCabecera.height > 0 ? 8 * Tema.escala : 0
            opciones: [Idioma.t("tab_jugada"), Idioma.t("tab_historial"), Idioma.t("tab_chat")]
            avisos: [false, false, panel.sinLeer > 0]
            seleccionado: panel._pestanas.indexOf(panel.pestana)
            onElegido: (i) => panel.pestana = panel._pestanas[i]
        }

        Item {
            anchors.top: selector.bottom
            anchors.topMargin: 10 * Tema.escala
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            // ── Jugada ───────────────────────────────────────────────────
            Flickable {
                visible: panel.pestana === "jugada"
                anchors.fill: parent
                contentHeight: columnaJugada.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: columnaJugada
                    width: parent.width
                    spacing: 7 * Tema.escala
                    component Dato: MarcoHueco {
                        id: dato
                        property string etiqueta: ""
                        property string valor: ""
                        property bool fuerte: false
                        width: parent ? parent.width : 0
                        height: textoValorDato.implicitHeight + textoEtiqueta.implicitHeight + 13 * Tema.escala
                        radius: 9 * Tema.escala
                        Text {
                            id: textoEtiqueta
                            x: 12 * Tema.escala
                            y: 5 * Tema.escala
                            text: dato.etiqueta
                            color: Tema.colorTextoTenue
                            font.pixelSize: 13 * Tema.escala
                            font.family: Tema.fuenteElegante
                        }
                        Text {
                            id: textoValorDato
                            x: 12 * Tema.escala
                            anchors.top: textoEtiqueta.bottom
                            width: parent.width - 24 * Tema.escala
                            text: dato.valor
                            color: dato.fuerte ? Tema.colorOroTexto : Tema.colorTexto
                            wrapMode: Text.WordWrap
                            font.pixelSize: (dato.fuerte ? 20 : 17) * Tema.escala
                            font.bold: true
                            font.family: Tema.fuenteElegante
                        }
                    }
                    function _combo(c) { return panel.cartasOcultas ? "···" : c !== "" ? c : "—"; }
                    Text {
                        visible: text !== ""
                        text: panel.resumenMano
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                    Dato { visible: !panel.soloLectura; etiqueta: Idioma.t("jugada_tienes"); valor: columnaJugada._combo(panel.comboActual); fuerte: true }
                    Dato { visible: !panel.soloLectura && panel.comboProbable !== ""; etiqueta: Idioma.t("jugada_probable"); valor: columnaJugada._combo(panel.comboProbable) }
                    Dato { visible: !panel.soloLectura && panel.comboMaxima !== ""; etiqueta: Idioma.t("jugada_maxima"); valor: columnaJugada._combo(panel.comboMaxima) }
                    Dato {
                        visible: panel.tuTurno && panel.aPagar > 0
                        etiqueta: Idioma.t("jugada_igualar_cuesta")
                        valor: Idioma.tf("jugada_para_ganar", [Idioma.num(panel.aPagar), Idioma.num(panel.bote)])
                    }
                    Dato {
                        visible: panel.tuTurno && panel.aPagar > 0
                        etiqueta: Idioma.t("jugada_necesitas")
                        valor: Idioma.tf("jugada_una_de", [String(Math.max(2, Math.round((panel.bote + panel.aPagar) / Math.max(1, panel.aPagar) * 10) / 10)).replace(".", Idioma.actual === "en" ? "." : ",")])
                    }
                }
            }

            // ── Historial ────────────────────────────────────────────────
            ListView {
                visible: panel.pestana === "historial"
                anchors.fill: parent
                clip: true
                spacing: 3 * Tema.escala
                model: panel.modeloHistorial
                onCountChanged: Qt.callLater(positionViewAtEnd)
                onVisibleChanged: if (visible) Qt.callLater(positionViewAtEnd)
                ScrollIndicator.vertical: IndicadorFino {}
                delegate: Item {
                    id: fila
                    required property string linea
                    required property string tipo
                    required property string jugador
                    readonly property bool esSeparador: tipo === "separador"
                    readonly property bool esMio: jugador === panel.miNombre && jugador.length > 0
                    width: ListView.view.width - 7 * Tema.escala
                    height: esSeparador ? 28 * Tema.escala : textoLinea.implicitHeight + 9 * Tema.escala
                    Row {
                        visible: fila.esSeparador
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        spacing: 8 * Tema.escala
                        Rectangle {
                            width: Math.max(0, (parent.width - rotuloMano.implicitWidth - 2 * parent.spacing) / 2)
                            height: 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: Tema.conAlfa(Tema.colorAccent, 0.35)
                        }
                        Text {
                            id: rotuloMano
                            text: Idioma.lineaHistorial(fila.linea).replace(/[─—-]/g, "").trim()
                            color: Tema.colorOroTexto
                            font.pixelSize: 14 * Tema.escala
                            font.bold: true
                            font.family: Tema.fuenteElegante
                        }
                        Rectangle {
                            width: Math.max(0, (parent.width - rotuloMano.implicitWidth - 2 * parent.spacing) / 2)
                            height: 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: Tema.conAlfa(Tema.colorAccent, 0.35)
                        }
                    }
                    Rectangle {
                        visible: !fila.esSeparador
                        anchors.fill: parent
                        radius: 7 * Tema.escala
                        color: fila.esMio ? Tema.conAlfa(Tema.colorAccent, 0.11) : Tema.conAlfa(Tema.colorTexto, 0.035)
                        Rectangle {
                            x: 4 * Tema.escala
                            width: 3 * Tema.escala
                            height: parent.height - 8 * Tema.escala
                            anchors.verticalCenter: parent.verticalCenter
                            radius: width / 2
                            color: panel._colorTipo(fila.tipo)
                        }
                        Text {
                            id: textoLinea
                            x: 14 * Tema.escala
                            width: parent.width - 20 * Tema.escala
                            anchors.verticalCenter: parent.verticalCenter
                            textFormat: Text.RichText
                            wrapMode: Text.WordWrap
                            font.pixelSize: 13 * Tema.escala
                            color: Tema.colorTexto
                            text: (fila.jugador.length > 0
                                   ? "<font color=\"" + Tema.colorHex(fila.esMio ? Tema.colorOroTexto : Tema.colorNombreAjeno)
                                     + "\"><b>" + panel._html(fila.jugador) + "</b></font>" : "")
                                  + panel._html(Idioma.lineaHistorial(fila.linea))
                        }
                    }
                }
            }

            // ── Chat ─────────────────────────────────────────────────────
            Item {
                visible: panel.pestana === "chat"
                anchors.fill: parent
                Text {
                    visible: listaChat.count === 0
                    anchors.centerIn: listaChat
                    text: Idioma.t("chat_vacio")
                    color: Tema.colorTextoTenue
                    font.pixelSize: 15 * Tema.escala
                    font.family: Tema.fuenteElegante
                }
                ListaMensajes {
                    id: listaChat
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: filaEntrada.visible ? filaEntrada.top : parent.bottom
                    anchors.bottomMargin: filaEntrada.visible ? 8 * Tema.escala : 0
                    spacing: 7 * Tema.escala
                    model: panel.modeloChat
                    onVisibleChanged: if (visible) alFinal()
                    ScrollIndicator.vertical: IndicadorFino {}
                    delegate: Item {
                        id: burbuja
                        required property string autor
                        required property string mensaje
                        required property string hora
                        readonly property bool mio: autor === panel.miNombre
                        width: listaChat.width - 5 * Tema.escala
                        height: columnaBurbuja.height
                        // Mide el texto sin ajustar: si el ancho de la burbuja saliera de su
                        // propio Text con wrap sería una dependencia circular (los mensajes
                        // largos se salían, reportado en el móvil).
                        Text {
                            id: medidor
                            visible: false
                            text: burbuja.mensaje
                            textFormat: Text.PlainText
                            font.pixelSize: 14 * Tema.escala
                        }
                        Column {
                            id: columnaBurbuja
                            x: burbuja.mio ? parent.width - width : 0
                            width: Math.min(Math.max(medidor.implicitWidth + 24 * Tema.escala, 70 * Tema.escala), parent.width * 0.86)
                            spacing: 2 * Tema.escala
                            Text {
                                x: burbuja.mio ? parent.width - width : 0
                                text: (burbuja.mio ? Idioma.t("yo_chat") : burbuja.autor) + ", " + burbuja.hora
                                color: burbuja.mio ? Tema.colorOroTexto : Tema.colorTextoTenue
                                font.pixelSize: 11 * Tema.escala
                            }
                            Rectangle {
                                width: parent.width
                                height: textoBurbuja.implicitHeight + 14 * Tema.escala
                                radius: 11 * Tema.escala
                                color: burbuja.mio ? Tema.conAlfa(Tema.colorAccent, 0.20) : Tema.conAlfa(Tema.colorTexto, 0.07)
                                border.width: 1
                                border.color: burbuja.mio ? Tema.conAlfa(Tema.colorAccent, 0.7) : Tema.conAlfa(Tema.colorTexto, 0.12)
                                Text {
                                    id: textoBurbuja
                                    anchors.fill: parent
                                    anchors.margins: 7 * Tema.escala
                                    anchors.leftMargin: 11 * Tema.escala
                                    text: burbuja.mensaje
                                    textFormat: Text.PlainText
                                    color: Tema.colorTexto
                                    font.pixelSize: 14 * Tema.escala
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }
                Row {
                    id: filaEntrada
                    visible: !panel.soloLectura
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    spacing: 7 * Tema.escala
                    TextField {
                        id: campo
                        width: parent.width - botonEnviar.width - parent.spacing
                        height: Tema.tactil
                        color: Tema.colorTexto
                        font.pixelSize: 14 * Tema.escala
                        leftPadding: 12 * Tema.escala
                        // Sin esto, en Android borrar una letra solo movía el cursor.
                        inputMethodHints: Qt.ImhNoPredictiveText
                        placeholderText: activeFocus || length > 0 ? "" : Idioma.t("placeholder_mensaje_chat")
                        placeholderTextColor: Tema.colorTextoTenue
                        background: MarcoHueco { radius: 9 * Tema.escala; activo: campo.activeFocus }
                        onAccepted: panel._enviar()
                    }
                    BotonIcono {
                        id: botonEnviar
                        icono: "adelante"
                        descripcion: Idioma.t("boton_enviar")
                        encendido: true
                        enabled: campo.text.trim().length > 0
                        opacity: enabled ? 1 : 0.5
                        onClicked: panel._enviar()
                    }
                }
            }
        }
    }
    function _enviar() {
        var texto = campo.text.trim();
        if (texto.length === 0) return;
        redcliente.enviarChat(texto, "partida");
        panel.modeloChat.append({ autor: panel.miNombre, mensaje: texto, hora: Qt.formatTime(new Date(), "hh:mm") });
        campo.text = "";
    }
}
