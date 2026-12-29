// CodigoRecuperacion.qml — el código de recuperación en una carta de la casa y, al lado,
// para qué sirve y cómo guardarlo. Lo usan el registro, Cuenta y administración.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: pieza
    property string codigo: ""
    property string usuario: ""
    property string texto: ""
    /// function(imagen, nombre) -> bool. null: sin botón de guardar.
    property var guardarImagen: null
    implicitHeight: Math.max(carta.height, lado.height)

    onCodigoChanged: { copiar.hecho = false; guardar.estado = ""; }

    Item {
        id: carta
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(286 * Tema.escala, pieza.width * 0.52)
        height: width * 0.6
        readonly property real u: width / 286
        Rectangle {
            x: carta.u; y: 4 * carta.u
            width: parent.width - 2 * carta.u; height: parent.height - 4 * carta.u
            radius: cara.radius; color: "black"; opacity: 0.38
        }
        Rectangle {
            id: cara
            width: parent.width
            height: parent.height - 3 * carta.u
            radius: 11 * carta.u
            antialiasing: true
            border.width: Math.max(1, carta.u)
            border.color: "#7A6034"
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#FFFBF1" }
                GradientStop { position: 0.6; color: "#F4EAD5" }
                GradientStop { position: 1.0; color: "#E0D2B4" }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 5 * carta.u
                radius: 7 * carta.u
                color: "transparent"
                antialiasing: true
                border.width: Math.max(1, 1.2 * carta.u)
                border.color: "#C79A4B"
            }
            AroMetal {
                id: medallon
                x: 18 * carta.u
                y: 17 * carta.u
                width: 44 * carta.u
                height: width
                interior: 0.80
                claro: "#FFE7AE"
                medio: "#D9A44C"
                oscuro: "#5E3B10"
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.80
                    height: width
                    radius: width / 2
                    antialiasing: true
                    color: "#F6EEDC"
                    PaloIcono {
                        anchors.centerIn: parent
                        width: Math.round(parent.width * 0.62)
                        height: width
                        letraPalo: "C"
                        colorPalo: "#161C18"
                    }
                }
            }
            Column {
                anchors.left: medallon.right
                anchors.leftMargin: 11 * carta.u
                anchors.right: parent.right
                anchors.rightMargin: 16 * carta.u
                anchors.verticalCenter: medallon.verticalCenter
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: pieza.usuario
                    color: "#1E140A"
                    font.pixelSize: 21 * carta.u
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    width: parent.width
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9 * carta.u
                    text: Idioma.t("codigo_recuperacion")
                    color: "#5A4A32"
                    font.pixelSize: 14 * carta.u
                    font.family: Tema.fuenteElegante
                }
            }
            // La banda del código, como la de un cheque.
            Rectangle {
                x: 6 * carta.u
                width: parent.width - 12 * carta.u
                y: 76 * carta.u
                height: 52 * carta.u
                color: Qt.rgba(0.78, 0.60, 0.29, 0.20)
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 28 * carta.u
                    horizontalAlignment: Text.AlignHCenter
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 12 * carta.u
                    text: pieza.codigo
                    color: "#1E140A"
                    font.pixelSize: 26 * carta.u
                    font.letterSpacing: 0.6 * carta.u
                    font.bold: true
                    font.family: Tema.fuenteElegante
                    font.features: { "lnum": 1, "tnum": 1 }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 138 * carta.u
                text: "PokerRemake"
                color: "#8A6B33"
                font.pixelSize: 13 * carta.u
                font.bold: true
                font.family: Tema.fuenteElegante
            }
        }
    }
    Column {
        id: lado
        anchors.left: carta.right
        anchors.leftMargin: 18 * Tema.escala
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 9 * Tema.escala
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            bottomPadding: 3 * Tema.escala
            text: pieza.texto
            color: Tema.colorTexto
            lineHeight: 0.96
            font.pixelSize: 15.5 * Tema.escala
            font.family: Tema.fuenteElegante
        }
        Row {
            width: parent.width
            spacing: 8 * Tema.escala
            readonly property real ancho: guardar.visible ? (width - spacing) / 2 : width
            BotonContorno {
                id: copiar
                property bool hecho: false
                width: parent.ancho
                implicitHeight: 44 * Tema.escala
                padding: 4
                leftPadding: 6 * Tema.escala
                rightPadding: 6 * Tema.escala
                text: Idioma.t(hecho ? "texto_copiado" : "boton_copiar")
                onClicked: {
                    portapapeles.text = pieza.codigo;
                    portapapeles.selectAll();
                    portapapeles.copy();
                    hecho = true;
                    vuelta.restart();
                }
                Timer { id: vuelta; interval: 1800; onTriggered: copiar.hecho = false }
                // QML no tiene API de portapapeles: un TextEdit oculto hace de puente.
                TextEdit { id: portapapeles; visible: false }
            }
            BotonContorno {
                id: guardar
                property string estado: ""
                visible: pieza.guardarImagen !== null
                width: parent.ancho
                implicitHeight: 44 * Tema.escala
                padding: 4
                leftPadding: 6 * Tema.escala
                rightPadding: 6 * Tema.escala
                enabled: estado !== "hecho"
                text: Idioma.t(estado === "hecho" ? "texto_imagen_guardada" : "boton_guardar_imagen")
                onClicked: carta.grabToImage((r) => estado = pieza.guardarImagen(r.image, "PokerRemake-" + pieza.usuario) ? "hecho" : "fallo",
                                             Qt.size(1144, Math.round(1144 * carta.height / carta.width)))
            }
        }
        Text {
            visible: guardar.estado === "fallo"
            width: parent.width
            wrapMode: Text.WordWrap
            text: Idioma.t("error_guardar_imagen")
            color: Tema.colorPeligroTexto
            font.pixelSize: 14 * Tema.escala
            font.family: Tema.fuenteElegante
        }
    }
}
