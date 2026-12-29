// AvisoError.qml — un error en una placa roja, con entrada suave. Vacío = no está.
import QtQuick
import PokerQuickMobile

Superficie {
    id: aviso
    property string texto: ""
    property real anchoMaximo: 620 * Tema.escala
    visible: texto !== ""
    radio: 9 * Tema.escala
    colorHilo: Tema.colorPeligroTexto
    width: Math.min(rotulo.implicitWidth + 32 * Tema.escala, Math.min(anchoMaximo, parent ? parent.width - 24 * Tema.escala : anchoMaximo))
    height: rotulo.height + 16 * Tema.escala
    onVisibleChanged: if (visible) entrada.restart()
    NumberAnimation { id: entrada; target: aviso; property: "scale"; from: 0.94; to: 1; duration: 200; easing.type: Easing.OutBack }
    Accessible.role: Accessible.AlertMessage
    Accessible.name: texto
    Text {
        id: rotulo
        anchors.centerIn: parent
        width: aviso.width - 32 * Tema.escala
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: aviso.texto
        color: Tema.colorPeligroTexto
        font.pixelSize: 14 * Tema.escala
    }
}
