// CasillaNumero.qml — un dato de estadísticas: la cifra en oro y debajo qué es.
import QtQuick
import PokerQuickMobile

Superficie {
    id: casilla
    property string etiqueta: ""
    property string valor: ""
    property bool ficha: false
    height: 74 * Tema.escala
    radio: 11 * Tema.escala
    fuerzaHilo: 0.35
    Column {
        anchors.centerIn: parent
        width: parent.width - 14 * Tema.escala
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 5 * Tema.escala
            Text {
                width: Math.min(implicitWidth, casilla.width - (casilla.ficha ? 36 : 14) * Tema.escala)
                elide: Text.ElideRight
                text: casilla.valor
                color: Tema.colorOroTexto
                font.pixelSize: (casilla.valor.length > 9 ? 18 : 24) * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            IconoFicha {
                visible: casilla.ficha
                anchors.verticalCenter: parent.verticalCenter
                width: 16 * Tema.escala
                height: width
                colorFicha: Tema.colorOroTexto
            }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: casilla.etiqueta
            color: Tema.colorTextoTenue
            font.pixelSize: 13.5 * Tema.escala
            font.family: Tema.fuenteElegante
        }
    }
}
