// SaldoTreboles.qml — los Tréboles que tienes. Al cambiar, el número corre hasta
// el valor nuevo y da un golpecito: se nota que has cobrado o pagado.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Row {
    id: saldo
    property int cantidad: 0
    property real tamano: 20 * Tema.escala
    property real _mostrado: cantidad
    property bool _listo: false
    Component.onCompleted: _listo = true
    Behavior on _mostrado { enabled: saldo._listo; NumberAnimation { duration: 550; easing.type: Easing.OutCubic } }
    onCantidadChanged: if (_listo && visible) golpe.restart()
    spacing: 5 * Tema.escala

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: Idioma.num(Math.round(saldo._mostrado))
        color: Tema.colorOroTexto
        font.pixelSize: saldo.tamano
        font.bold: true
        font.family: Tema.fuenteElegante
    }
    IconoTrebol {
        anchors.verticalCenter: parent.verticalCenter
        width: saldo.tamano * 0.95
        height: width
        colorTrebol: Tema.colorOroTexto
    }
    SequentialAnimation {
        id: golpe
        NumberAnimation { target: saldo; property: "scale"; to: 1.14; duration: 130; easing.type: Easing.OutQuad }
        NumberAnimation { target: saldo; property: "scale"; to: 1; duration: 320; easing.type: Easing.OutBack }
    }
}
