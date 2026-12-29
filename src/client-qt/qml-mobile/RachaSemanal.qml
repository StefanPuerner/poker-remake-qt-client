// RachaSemanal.qml — los siete días de la racha como fichas: doradas las cobradas, con
// filo la de hoy. La usan la Portada (4 + 3) y Retos (en fila, con lo que da cada día).
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Grid {
    id: racha
    /// Días ya cobrados de esta semana (0-7).
    property int dias: 0
    property bool cobradaHoy: false
    property real lado: 32 * Tema.escala
    property bool conPremio: false
    columns: 7
    spacing: 6 * Tema.escala
    Repeater {
        model: 7
        delegate: Column {
            id: dia
            required property int index
            readonly property bool hecho: index < racha.dias
            readonly property bool hoy: !racha.cobradaHoy && index === racha.dias
            spacing: 2 * Tema.escala
            Superficie {
                id: ficha
                width: racha.lado
                height: width
                tipo: dia.hecho ? "oro" : "placa"
                radio: width / 2
                separacion: 1.4
                fuerzaHilo: dia.hoy ? 1 : 0.3
                onTipoChanged: if (dia.hecho) estreno.restart()
                SequentialAnimation {   // al cobrarla, la ficha da un bote
                    id: estreno
                    NumberAnimation { target: ficha; property: "scale"; to: 1.22; duration: 130; easing.type: Easing.OutQuad }
                    NumberAnimation { target: ficha; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack }
                }
                Text {
                    anchors.centerIn: parent
                    text: String(dia.index + 1)
                    color: dia.hecho ? Tema.colorSobreOro : dia.hoy ? Tema.colorOroTexto : Tema.colorTextoTenue
                    font.pixelSize: racha.lado * 0.44
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
            }
            Text {
                visible: racha.conPremio
                anchors.horizontalCenter: parent.horizontalCenter
                text: dia.index === 6 ? "+20" : "+3"
                color: dia.hoy ? Tema.colorOroTexto : Tema.colorTextoTenue
                font.pixelSize: racha.lado * 0.36
                font.family: Tema.fuenteElegante
            }
        }
    }
}
