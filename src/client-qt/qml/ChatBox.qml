// ChatBox.qml — mismo chat de burbujas del cliente de escritorio.
// Caso "frecuente" del punto 2 del plan de diseño móvil: NO usa
// CampoEmergente (sería un popup por cada mensaje, muy incómodo) — en su
// lugar se traslada a sí mismo hacia arriba cuando el teclado del sistema
// aparece, atado a Qt.inputMethod.keyboardRectangle, para que el campo de
// entrada y los últimos mensajes queden siempre por encima. El botón
// Enviar ya usa BotonRelleno (tacto: pressed) y el campo respeta
// Tema.tamanoMinTactil.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

Superficie {
    tipo: "panel"
    id: cajaChat
    property var modelo
    property string miNombre
    required property bool activo
    // Quien instancia esto decide A DÓNDE va el mensaje (chat de sala vía
    // redcliente.enviarChat(), o un chat directo vía
    // redcliente.enviarMensajeDirecto() -- ver VistaChatDirecto.qml) --
    // mismo cambio que en escritorio (ver ChatBox.qml de qml/).
    signal enviar(string texto)
    visible: activo
    width: 300 * Tema.escala
    height: 320 * Tema.escala
    radius: 8 * Tema.escala

    // Ver cabecera: sube la caja entera cuando el teclado tapa el campo de
    // entrada. Sin verificar todavía contra un teclado de Android real
    // (keyboardRectangle solo se puede probar de verdad en el dispositivo,
    // ver Parte 7 del plan — verificación).
    // qmllint disable missing-property
    // Qt.inputMethod es la API real de Qt (QInputMethod), pero qmllint no
    // conoce su tipo estático — "missing-property" aquí es un falso
    // positivo conocido, no un error real.
    property real ocultoPorTeclado: (textoChat.activeFocus && Qt.inputMethod.keyboardRectangle.height > 0)
                                     ? Qt.inputMethod.keyboardRectangle.height : 0
    // qmllint enable missing-property
    Behavior on ocultoPorTeclado { NumberAnimation { duration: 150 } }
    transform: Translate { y: -cajaChat.ocultoPorTeclado }

    ListaMensajes {
        id: listaBurbujas
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: filaEntrada.top
        anchors.margins: 10 * Tema.escala
        anchors.bottomMargin: 8 * Tema.escala
        spacing: 8 * Tema.escala
        model: cajaChat.modelo
        delegate: Item {
            required property string autor
            required property string mensaje
            property bool esPropio: autor === cajaChat.miNombre
            width: listaBurbujas.width
            height: columnaBurbuja.height

            // Medidor invisible, sin wrap ni restricción de ancho -- ver
            // columnaBurbuja.width. Da el ancho de una sola línea de
            // verdad, sin la dependencia circular de antes (el ancho de
            // la burbuja salía de textoBurbuja.implicitWidth, pero el
            // propio textoBurbuja tomaba su ancho DE la burbuja vía
            // anchors.fill -- con wrap activo eso es un bucle que Qt no
            // siempre resuelve bien, y el texto se salía por fuera en
            // mensajes largos/multilínea).
            Text {
                id: medidor
                visible: false
                text: mensaje
                textFormat: Text.PlainText
                // Ver el comentario largo en main-mobile.cpp: la fuente de emoji NUNCA va
                // en la fuente por defecto de la app (rompía los dígitos en toda la app),
                // solo aquí -- este Text sí puede recibir un emoji de verdad tecleado por
                // otro jugador. QML no expone font.families (no es una Q_PROPERTY de
                // QFont), y no se puede combinar `font: x` con `font.pixelSize: y` en el
                // mismo Item -- por eso el tamaño se pide ya puesto desde C++.
                font.pixelSize: 15 * Tema.escala; font.family: Tema.fuenteElegante
            }

            Column {
                id: columnaBurbuja
                x: esPropio ? parent.width - width : 0
                width: Math.min(medidor.implicitWidth + 24 * Tema.escala, parent.width * 0.8)
                spacing: 2 * Tema.escala

                Text {
                    text: esPropio ? Idioma.t("yo_chat") : autor
                    color: Tema.colorTextoTenue
                    font.pixelSize: 13 * Tema.escala
                }
                Rectangle {
                    width: parent.width
                    height: textoBurbuja.implicitHeight + 16 * Tema.escala
                    radius: 12 * Tema.escala
                    color: esPropio ? Tema.conAlfa(Tema.colorAccent, 0.22) : Tema.conAlfa(Tema.colorTexto, 0.10)
                    border.width: 1
                    border.color: Tema.conAlfa(Tema.colorAccent, esPropio ? 0.75 : 0.22)
                    Text {
                        id: textoBurbuja
                        anchors.fill: parent
                        anchors.margins: 8 * Tema.escala
                        text: mensaje
                        textFormat: Text.PlainText
                        color: Tema.colorTexto
                        wrapMode: Text.Wrap
                        // Ver el comentario en main-mobile.cpp y en "medidor" arriba.
                        font.pixelSize: 15 * Tema.escala; font.family: Tema.fuenteElegante
                    }
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -filaEntrada.height / 2
        width: parent.width - 40 * Tema.escala
        visible: cajaChat.modelo ? cajaChat.modelo.count === 0 : true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: Idioma.t("chat_vacio")
        color: Tema.colorTextoTenue
        font.pixelSize: 16 * Tema.escala
        font.italic: true
        font.family: Tema.fuenteElegante
    }

    Row {
        id: filaEntrada
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 10 * Tema.escala
        spacing: 8 * Tema.escala

        TextField {
            id: textoChat
            width: parent.width - botonEnviar.width - parent.spacing
            height: Tema.tactil
            color: Tema.colorTexto
            font.pixelSize: 15 * Tema.escala
            // Ver CampoEmergente.qml: sin esto, borrar una letra solo
            // retrocedía el cursor sin borrarla de verdad.
            inputMethodHints: Qt.ImhNoPredictiveText
            placeholderText: activeFocus || length > 0 ? "" : (activeFocus || text.length > 0) ? "" : Idioma.t("placeholder_mensaje_chat")
            placeholderTextColor: Tema.colorTextoTenue
            background: MarcoHueco {
                radius: 8 * Tema.escala
                activo: textoChat.activeFocus
            }
            onAccepted: botonEnviar.clicked()
        }
        BotonRelleno {
            id: botonEnviar
            height: Tema.tactil
            text: Idioma.t("boton_enviar")
            onClicked: {
                if (textoChat.text.length === 0) return;
                cajaChat.enviar(textoChat.text);
                cajaChat.modelo.append({
                    autor: cajaChat.miNombre,
                    mensaje: textoChat.text,
                    hora: Qt.formatTime(new Date(), "hh:mm")
                });
                textoChat.text = "";
            }
        }
    }
}
