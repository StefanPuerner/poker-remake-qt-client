// VistaChatDirecto.qml (móvil) — mismo rol que el de escritorio (ver
// src/client-qt/qml/VistaChatDirecto.qml): conversación 1:1 con un amigo,
// como overlay (Popup), no un panel embebido en la pestaña "Chats" -- ver
// el comentario largo de la versión de escritorio para el porqué
// (corrección post-playtest 2026-08-27). Reutiliza ChatBox.qml.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

PopupRoyal {
    id: popup
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(520 * Tema.escala, (parent ? parent.width : 520) - 32 * Tema.escala)
    padding: 14 * Tema.escala
    // Para que la lista de Amigos enseñe lo último que has escrito tú.
    onClosed: redcliente.listarResumenChats(servidorHost, servidorPuerto)

    property int accountId: -1
    property string username: ""
    signal accionPersona(string accion, int accountId, string username)
    function abrirOpciones() { opciones.abrir(); }
    // Se mantiene al día desde reconstruirModeloAmigosConChat() (Main.qml),
    // no solo en el instante de abrir -- mismo criterio que escritorio, así
    // la cabecera no se queda con un estado de presencia congelado
    // mientras la conversación sigue abierta.
    property string estado: ""
    property string miUsername: ""
    property string servidorHost
    property int servidorPuerto

    ListModel {
        id: modeloConversacion
    }

    function abrir(id, nombre, estadoInicial) {
        popup.accountId = id;
        popup.username = nombre;
        popup.estado = estadoInicial || "";
        modeloConversacion.clear();
        redcliente.listarConversacion(popup.servidorHost, popup.servidorPuerto, id);
        popup.open();
    }

    Connections {
        target: redcliente
        function onConversacionActualizada(mensajes) {
            // El servidor marca como leídos los mensajes de esta conversación
            // ANTES de devolverla, así que ahora el resumen (el aviso de no
            // leídos de la lista de Amigos, en Main.qml) sale al día. Sin esto,
            // abrir el chat y cerrarlo dejaba el aviso puesto (visto
            // 2026-09-10).
            redcliente.listarResumenChats(popup.servidorHost, popup.servidorPuerto);
            modeloConversacion.clear();
            for (var i = 0; i < mensajes.length; i++) {
                var m = mensajes[i];
                modeloConversacion.append({
                    autor: m.fromAccountId === popup.accountId ? popup.username : popup.miUsername,
                    mensaje: m.texto,
                    hora: Qt.formatTime(new Date(m.creadoEn * 1000), "hh:mm")
                });
            }
        }
        function onMensajeDirectoRecibido(fromAccountId, fromUsername, texto, creadoEn, mensajeId) {
            if (popup.visible && fromAccountId === popup.accountId) {
                redcliente.listarConversacion(popup.servidorHost, popup.servidorPuerto, popup.accountId);
            }
        }
    }


    contentItem: Column {
        spacing: 8 * Tema.escala

        CabeceraPopup {
            id: cabecera
            width: popup.availableWidth
            texto: popup.username
            onCerrar: popup.close()
            BotonPersona {
                id: opciones
                esAmigo: true
                onElegida: (accion) => popup.accionPersona(accion, popup.accountId, popup.username)
            }
        }
        Text {
            id: estadoAmigo
            text: Idioma.presencia(popup.estado)
            color: Idioma.enLinea(popup.estado) ? Tema.colorOroTexto : Tema.colorTextoTenue
            font.pixelSize: 14.5 * Tema.escala
            font.family: Tema.fuenteElegante
        }
        ChatBox {
            sombra: false
            fuerzaHilo: 0.18
            width: popup.availableWidth
            height: Math.min(420 * Tema.escala, (popup.parent ? popup.parent.height : 420) - 24 * Tema.escala - 2 * popup.padding - cabecera.height - estadoAmigo.height - 16 * Tema.escala)
            activo: true
            modelo: modeloConversacion
            miNombre: popup.miUsername
            onEnviar: (texto) => redcliente.enviarMensajeDirecto(popup.servidorHost, popup.servidorPuerto, popup.accountId, texto)
        }
    }
}
