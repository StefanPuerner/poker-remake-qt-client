// Deslizador.qml — elegir una cantidad arrastrando: pista hundida, tramo recorrido
// en oro y pomo de metal. "valor" es de quien lo usa: aquí solo se avisa con
// "movido", así no se rompe el binding de fuera.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: desliz
    property real minimo: 0
    property real maximo: 1
    property real valor: 0
    property real paso: 1
    signal movido(real valor)

    height: 40 * Tema.escala
    implicitWidth: 200 * Tema.escala
    readonly property real _pomo: 32 * Tema.escala
    readonly property real _fraccion: maximo > minimo ? Math.max(0, Math.min(1, (valor - minimo) / (maximo - minimo))) : 1
    Accessible.role: Accessible.Slider

    function _aValor(x) {
        var f = Math.max(0, Math.min(1, (x - _pomo / 2) / Math.max(1, width - _pomo)));
        var v = minimo + f * (maximo - minimo);
        // Los extremos, exactos: el máximo no suele ser múltiplo del paso.
        if (f >= 0.995) return maximo;
        if (f <= 0.005) return minimo;
        return Math.max(minimo, Math.min(maximo, Math.round(v / paso) * paso));
    }

    MarcoHueco {
        id: pista
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 14 * Tema.escala
        radius: height / 2
        Rectangle {
            x: 3 * Tema.escala
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(height, pomo.x + pomo.width / 2 - x)
            height: parent.height - 6 * Tema.escala
            radius: height / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.lighter(Tema.colorAccent, 1.35) }
                GradientStop { position: 1.0; color: Qt.darker(Tema.colorAccent, 1.2) }
            }
        }
    }
    MarcoRelieve {
        id: pomo
        width: desliz._pomo
        height: width
        radioMarco: width / 2
        colorBase: Tema.colorAccent
        anchors.verticalCenter: parent.verticalCenter
        x: desliz._fraccion * (desliz.width - width)
        // Al elegir con una ficha, el pomo viaja; al arrastrar, va pegado al dedo.
        Behavior on x { enabled: !area.pressed; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        scale: area.pressed ? 1.12 : 1
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.42
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Math.max(1, 1.2 * Tema.escala)
            border.color: Tema.conAlfa(Tema.colorSobreOro, 0.45)
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -4 * Tema.escala
        preventStealing: true
        onPressed: (m) => desliz.movido(desliz._aValor(m.x - 4 * Tema.escala))
        onPositionChanged: (m) => { if (pressed) desliz.movido(desliz._aValor(m.x - 4 * Tema.escala)); }
        onWheel: (w) => desliz.movido(Math.max(desliz.minimo, Math.min(desliz.maximo,
                            desliz.valor + (w.angleDelta.y > 0 ? 1 : -1) * desliz.paso)))
    }
}
