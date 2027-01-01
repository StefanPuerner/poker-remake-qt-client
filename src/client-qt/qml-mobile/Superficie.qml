// Superficie.qml — el material de toda la interfaz: una pieza con canto, relleno
// con brillo de barra y doble borde (canto oscuro + hilo dorado por dentro).
//
// Existe para que el aspecto "royal" viva en UN sitio. Antes cada botón, tarjeta
// y panel dibujaba su versión a mano (degradado + borde de 1 px) y no había dos
// iguales. Tres tipos:
//   "placa" : botones secundarios, placas de jugador, barras.
//   "oro"   : la acción principal. Metal limpio, SIN grano (pedido explícito).
//   "panel" : superficies grandes (tarjetas, cajones), con grano de fieltro.
//
// Los filos son bordes de Rectangle redondeado, nunca rayas rectas de 1 px: una
// raya no sigue la curva y se le ven los extremos (ver MarcoHueco.qml).
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: sup
    property string tipo: "placa"
    property bool pulsado: false
    /// Ratón encima (solo donde lo hay).
    property bool realzado: false
    property real radio: 9 * Tema.escala
    /// Mismo nombre que en Rectangle, para poder sustituir uno por otro.
    property alias radius: sup.radio
    /// Metal del tipo "oro": el acento, o el rojo de las acciones peligrosas.
    property color colorMetal: Tema.colorAccent
    /// Hilo interior de "placa" y "panel".
    property color colorHilo: Tema.colorAccent
    property real fuerzaHilo: tipo === "panel" ? 0.34 : 0.6
    property bool sombra: true
    /// Separación entre el canto y el hilo: el "doble borde".
    property real separacion: Math.max(2, 2.4 * Tema.escala)
    default property alias contenido: cara.data

    readonly property real _r: Math.min(radio, Math.min(width, height) / 2)
    readonly property bool _oro: tipo === "oro"

    // Sombra de contacto + sombra amplia. Al pulsar se recoge: la pieza baja.
    Rectangle {
        visible: sup.sombra
        x: 0; width: sup.width; height: sup.height
        y: sup.pulsado ? 1 : 2 * Tema.escala
        radius: sup._r
        color: "black"
        opacity: sup.pulsado ? 0.30 : 0.42
        Behavior on y { NumberAnimation { duration: 90 } }
    }
    Rectangle {
        visible: sup.sombra
        x: -1.5 * Tema.escala; width: sup.width + 3 * Tema.escala; height: sup.height + 2 * Tema.escala
        y: 3 * Tema.escala
        radius: sup._r + 1.5 * Tema.escala
        color: "black"
        opacity: sup.pulsado ? 0 : 0.17
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    // Canto.
    Rectangle {
        anchors.fill: parent
        radius: sup._r
        color: sup._oro ? Qt.darker(sup.colorMetal, 1.9)
                        : (Tema.esTemaClaro ? "#8F7A4C" : Qt.darker(Tema.colorPanel, 2.4))
    }

    // Relleno.
    Rectangle {
        id: relleno
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, sup._r - 1)
        gradient: sup._oro ? (sup.pulsado ? gOroHundido : gOro) : sup.tipo === "panel" ? gPanel
                : (sup.pulsado ? gPlacaHundida : gPlaca)
        layer.enabled: sup.tipo === "panel"
        layer.effect: ShaderEffect {
            property variant source
            property real amplitud: Tema.esTemaClaro ? 12.0 : 26.0
            fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/shaders/dither_movil.frag.qsb"
        }
    }
    Gradient {
        id: gOro
        GradientStop { position: 0.0; color: Qt.lighter(sup.colorMetal, 1.42) }
        GradientStop { position: 0.28; color: Qt.lighter(sup.colorMetal, 1.18) }
        GradientStop { position: 0.54; color: sup.colorMetal }
        GradientStop { position: 1.0; color: Qt.darker(sup.colorMetal, 1.28) }
    }
    Gradient {
        id: gOroHundido
        GradientStop { position: 0.0; color: Qt.darker(sup.colorMetal, 1.35) }
        GradientStop { position: 0.35; color: Qt.darker(sup.colorMetal, 1.12) }
        GradientStop { position: 1.0; color: Qt.lighter(sup.colorMetal, 1.08) }
    }
    Gradient {
        id: gPlaca
        GradientStop { position: 0.0; color: Tema.placaAlta }
        GradientStop { position: 0.46; color: Tema.placaMedia }
        GradientStop { position: 0.55; color: Tema.placaBaja }
        GradientStop { position: 1.0; color: Tema.placaBaja }
    }
    Gradient {
        id: gPlacaHundida
        GradientStop { position: 0.0; color: Qt.darker(Tema.placaBaja, 1.25) }
        GradientStop { position: 1.0; color: Tema.placaMedia }
    }
    Gradient {
        id: gPanel
        GradientStop { position: 0.0; color: Tema.esTemaClaro ? "#F7EFDD" : Qt.lighter(Tema.colorPanel, 1.6) }
        GradientStop { position: 0.2; color: Tema.esTemaClaro ? "#FBF6EA" : Qt.lighter(Tema.colorPanel, 1.36) }
        GradientStop { position: 1.0; color: Tema.colorPanel }
    }

    // Realce de ratón: una luz general, sin cambiar de color.
    Rectangle {
        anchors.fill: relleno
        radius: relleno.radius
        color: "white"
        opacity: sup.realzado && !sup.pulsado ? 0.07 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    // Oro: filo claro pegado al canto + reflejo en la mitad de arriba.
    Rectangle {
        visible: sup._oro
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, sup._r - 1)
        color: "transparent"
        border.width: Math.max(1, 1.2 * Tema.escala)
        border.color: Qt.lighter(sup.colorMetal, sup.pulsado ? 1.05 : 1.38)
    }
    Rectangle {
        // En una pieza redonda se saldría por las esquinas: ahí basta el degradado.
        visible: sup._oro && !sup.pulsado && sup._r - anchors.margins <= height / 2 + 1
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Math.max(2, 2.2 * Tema.escala)
        height: Math.max(0, (parent.height - 2 * anchors.margins) * 0.46)
        radius: Math.min(height / 2, Math.max(0, sup._r - anchors.margins))
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.42) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.03) }
        }
    }
    // Placa y panel: el hilo dorado, separado del canto.
    Rectangle {
        visible: !sup._oro
        anchors.fill: parent
        anchors.margins: 1 + sup.separacion * 0.6
        radius: Math.max(0, sup._r - 1 - sup.separacion * 0.6)
        color: "transparent"
        border.width: Math.max(1, 1 * Tema.escala)
        border.color: Tema.conAlfa(sup.colorHilo, sup.fuerzaHilo)
    }

    Item {
        id: cara
        anchors.fill: parent
    }
}
