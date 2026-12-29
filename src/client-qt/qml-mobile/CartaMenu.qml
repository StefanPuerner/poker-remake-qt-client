// CartaMenu.qml — una de las cuatro cartas de la portada: palo en un medallón de
// oro, título y una línea de detalle. Se pulsa como una carta: se hunde y vuelve.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: carta
    property real u: Tema.escala
    property string palo: "S"
    property string titulo: ""
    property string detalle: ""
    property real giro: 0
    /// Orden de entrada: al llegar a la portada se reparten una a una.
    property int orden: 0
    property bool apagada: false
    signal pulsada()
    width: 122 * u
    height: 172 * u
    readonly property bool _abajo: area.pressed
    readonly property bool _encima: area.containsMouse && !area.pressed
    Accessible.role: Accessible.Button
    Accessible.name: titulo + ". " + detalle
    Accessible.onPressAction: carta.pulsada()

    /// Entrada: llega desde fuera de la pantalla, por abajo, con un poco de giro de más.
    /// Siempre opaca: con transparencia se le veían la sombra y los filos por dentro.
    /// Con Animators: los mueve el hilo que dibuja, así que en el teléfono y en PC no dan
    /// tirones aunque la interfaz esté ocupada.
    property real recorrido: 400 * u
    signal colocada()
    function esconder() { reparto.stop(); llegada.y = recorrido; llegada.rotation = 14; }
    function repartir() { reparto.restart(); }
    SequentialAnimation {
        id: reparto
        PauseAnimation { duration: carta.orden * 80 }
        ParallelAnimation {
            YAnimator { target: llegada; from: carta.recorrido; to: 0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.7 }
            RotationAnimator { target: llegada; from: 14; to: 0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.7 }
        }
        ScriptAction { script: carta.colocada() }
    }

    Item {
        id: llegada
        width: parent.width
        height: parent.height
        Item {
            id: cuerpo
            width: parent.width
            height: parent.height
            y: carta._encima ? -7 * carta.u : 0
            rotation: carta.giro
            scale: carta._abajo ? 0.955 : 1
            Behavior on scale { NumberAnimation { duration: carta._abajo ? 70 : 220; easing.type: carta._abajo ? Easing.OutQuad : Easing.OutBack } }

            Rectangle {
                x: 1 * carta.u; y: (carta._abajo ? 2 : 5) * carta.u
                width: parent.width; height: parent.height
                radius: cara.radius; color: "black"; opacity: 0.38
            }
            Rectangle {
                x: -2 * carta.u; y: (carta._abajo ? 2 : 8) * carta.u
                width: parent.width + 4 * carta.u; height: parent.height + 2 * carta.u
                radius: cara.radius; color: "black"; opacity: carta._abajo ? 0 : 0.14
            }
            Rectangle {
                id: cara
                anchors.fill: parent
                radius: 10 * carta.u
                antialiasing: true
                border.width: Math.max(1, carta.u)
                border.color: "#7A6034"
                gradient: Gradient {
                    GradientStop { position: 0.0; color: carta._abajo ? "#EFE4CC" : "#FFFBF1" }
                    GradientStop { position: 0.6; color: "#F4EAD5" }
                    GradientStop { position: 1.0; color: "#E0D2B4" }
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5 * carta.u
                    radius: 6 * carta.u
                    color: "transparent"
                    antialiasing: true
                    border.width: Math.max(1, 1.2 * carta.u)
                    border.color: "#C79A4B"
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 8 * carta.u
                    radius: 4 * carta.u
                    color: "transparent"
                    antialiasing: true
                    border.width: Math.max(0.8, 0.7 * carta.u)
                    border.color: Qt.rgba(0.70, 0.52, 0.22, 0.45)
                }
                AroMetal {
                    id: medallon
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 16 * carta.u
                    width: 66 * carta.u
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
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#EADFC6" }
                            GradientStop { position: 1.0; color: "#FCF6E8" }
                        }
                        PaloIcono {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.60)
                            height: width
                            letraPalo: carta.palo
                            colorPalo: carta.palo === "H" || carta.palo === "D" ? "#B8382C" : "#161C18"
                        }
                    }
                }
                Column {
                    anchors.top: medallon.bottom
                    anchors.topMargin: 8 * carta.u
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 12 * carta.u
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: carta.titulo
                        color: "#1E140A"
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 10 * carta.u
                        font.pixelSize: 21 * carta.u
                        font.bold: true
                        font.family: Tema.fuenteElegante
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: carta.detalle
                        color: "#5A4A32"
                        lineHeight: 0.95
                        font.pixelSize: 12.5 * carta.u
                        font.family: Tema.fuenteElegante
                    }
                }
                Rectangle {
                    visible: carta.apagada
                    anchors.fill: parent
                    radius: parent.radius
                    color: Qt.rgba(0.05, 0.03, 0.02, 0.5)
                }
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: Tema.conRaton
        cursorShape: Qt.PointingHandCursor
        onClicked: carta.pulsada()
    }
}
