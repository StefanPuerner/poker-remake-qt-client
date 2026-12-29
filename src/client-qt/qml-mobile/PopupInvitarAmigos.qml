// PopupInvitarAmigos.qml (móvil) — mismo rol que el de escritorio (ver
// src/client-qt/qml/PopupInvitarAmigos.qml): invita a un amigo CONECTADO
// ahora mismo a la sala actual, desde el Lobby.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

PopupRoyal {
    id: popup
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(430 * Tema.escala, (parent ? parent.width : 430) - 40 * Tema.escala)
    padding: 18 * Tema.escala

    property string servidorHost
    property int servidorPuerto
    property string salaId
    property var listaAmigos

    // Solo quien está en los menús: a quien juega no se le interrumpe, y el servidor tampoco le
    // pasaría la invitación.
    property var amigosConectados: []
    function recalcularAmigosConectados() {
        var out = [];
        for (var i = 0; i < (popup.listaAmigos ? popup.listaAmigos.count : 0); i++) {
            var f = popup.listaAmigos.get(i);
            if (f.estado === "CONECTADO") out.push(f);
        }
        popup.amigosConectados = out;
    }

    property string mensajeEstado: ""
    // Aquí y no en la fila: la lista se rehace cada vez que alguien entra o sale.
    property var invitados: []

    function abrir() {
        mensajeEstado = "";
        invitados = [];
        redcliente.listarAmigos(servidorHost, servidorPuerto);
        popup.open();
    }

    Connections {
        target: popup.listaAmigos
        function onCountChanged() { popup.recalcularAmigosConectados(); }
        function onDataChanged() { popup.recalcularAmigosConectados(); }
    }
    Connections {
        target: redcliente
        function onInvitacionEnviada() { popup.mensajeEstado = "invitacion_enviada"; }
        function onInvitacionError(mensaje) { popup.mensajeEstado = mensaje; }
    }


    contentItem: Column {
        spacing: 10 * Tema.escala

        CabeceraPopup {
            width: popup.availableWidth
            texto: Idioma.t("titulo_invitar_sala")
            onCerrar: popup.close()
        }
        Text {
            width: popup.availableWidth
            visible: popup.amigosConectados.length === 0
            wrapMode: Text.WordWrap
            text: Idioma.t("vacio_amigos_conectados")
            color: Tema.colorTextoTenue
            font.pixelSize: 16 * Tema.escala
            font.family: Tema.fuenteElegante
        }
        ListView {
            id: lista
            visible: count > 0
            width: popup.availableWidth
            height: Math.min(contentHeight, (popup.parent ? popup.parent.height : 400) * 0.55)
            clip: true
            spacing: 7 * Tema.escala
            model: popup.amigosConectados
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: IndicadorFino {}
            delegate: MarcoHueco {
                id: amigo
                required property var modelData
                readonly property bool invitado: popup.invitados.indexOf(modelData.accountId) !== -1
                width: lista.width
                height: 60 * Tema.escala
                Avatar {
                    id: suAvatar
                    x: 14 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    tamano: 34 * Tema.escala
                    letra: amigo.modelData.username.charAt(0).toUpperCase()
                    accountId: amigo.modelData.accountId
                }
                Text {
                    anchors.left: suAvatar.right
                    anchors.leftMargin: 13 * Tema.escala
                    anchors.right: botonInvitar.left
                    anchors.rightMargin: 8 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: amigo.modelData.username
                    color: Tema.colorTexto
                    font.pixelSize: 18 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                BotonContorno {
                    id: botonInvitar
                    anchors.right: parent.right
                    anchors.rightMargin: 8 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    implicitHeight: 44 * Tema.escala
                    enabled: !amigo.invitado
                    text: Idioma.t(amigo.invitado ? "estado_solicitud_enviada" : "boton_invitar")
                    onClicked: {
                        popup.mensajeEstado = "";
                        popup.invitados = popup.invitados.concat([amigo.modelData.accountId]);
                        redcliente.invitarASala(popup.servidorHost, popup.servidorPuerto,
                                                amigo.modelData.accountId, popup.salaId);
                    }
                }
            }
        }
        Text {
            visible: popup.mensajeEstado !== ""
            width: popup.availableWidth
            wrapMode: Text.WordWrap
            text: Idioma.t(popup.mensajeEstado)
            color: Tema.colorOroTexto
            font.pixelSize: 15 * Tema.escala
            font.family: Tema.fuenteElegante
        }
    }
}
