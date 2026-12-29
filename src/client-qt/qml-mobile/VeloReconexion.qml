// VeloReconexion.qml — conexión perdida: tapa todo y cuenta atrás. Se traga los
// toques, o se podría pulsar una acción sin conexión y volver con la mesa en otro
// estado.
import QtQuick
import PokerQuickMobile

Rectangle {
    id: velo
    property int segundos: 0
    color: Tema.conAlfa("#060D09", 0.88)
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: (rueda) => rueda.accepted = true
    }
    Superficie {
        anchors.centerIn: parent
        tipo: "panel"
        radio: 16 * Tema.escala
        width: Math.min(400 * Tema.escala, velo.width - 40 * Tema.escala)
        height: columna.height + 44 * Tema.escala
        Column {
            id: columna
            anchors.centerIn: parent
            width: parent.width - 44 * Tema.escala
            spacing: 12 * Tema.escala
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 58 * Tema.escala
                height: width
                FichaApuesta {
                    pulsable: false
                    anchors.fill: parent
                    NumberAnimation on rotation { running: velo.visible; from: 0; to: 360; duration: 2600; loops: Animation.Infinite }
                }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Idioma.t("texto_conexion_perdida")
                color: Tema.colorTexto
                font.pixelSize: 20 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Idioma.tf("reconexion_quedan", [velo.segundos])
                color: Tema.colorTextoTenue
                font.pixelSize: 16 * Tema.escala
                font.family: Tema.fuenteElegante
            }
        }
    }
}
