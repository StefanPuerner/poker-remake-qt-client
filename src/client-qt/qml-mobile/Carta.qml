// Carta.qml — una carta de la baraja, o su dorso si no se pasa "codigo".
// Puramente informativa: ni ratón ni estado de juego.
//
// La cara es marfil con luz de arriba y canto; el índice va grande a propósito
// (0,36 del ancho): en un móvil la carta mide un centímetro y lo único que
// importa es leer "Q de picas" de un vistazo.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Rectangle {
    id: carta
    // Codigo vacío: dorso (comunitaria sin revelar, cartas de un rival).
    readonly property bool bocaAbajo: codigo.length === 0
    property string codigo
    // El motor usa "T" para el diez; en la mesa se lee "10".
    property string rango: { var r = codigo.slice(0, codigo.length - 1); return r === "T" ? "10" : r; }
    // Letra del palo (H/D/C/S); PaloIcono la dibuja.
    property string letraPalo: codigo.slice(-1)
    property bool propia: false
    /// No forma parte de la mano ganadora: se OSCURECE (no se transparenta: con el
    /// paño asomando a través, la carta parecía a medio cargar).
    property bool apagada: false
    // Cartas que se solapan en un asiento: la de atrás va un tono más gris.
    property bool degradadoCara: false
    property int tonoCara: 1
    // Reverso equipado; "" = el dorso básico. Quien decide CUÁL toca (el del dealer,
    // o el propio contra bots) es Mesa.qml.
    property string reversoSkin: ""
    readonly property bool esRojo: letraPalo === "H" || letraPalo === "D"
    readonly property color _tinta: esRojo ? "#B8382C" : "#161C18"
    readonly property bool _atras: degradadoCara && tonoCara === 0

    width: (propia ? 80 : 60) * Tema.escala
    height: (propia ? 112 : 80) * Tema.escala
    radius: Math.max(3, width * 0.085)
    color: bocaAbajo ? "transparent" : "#FFFFFF"
    gradient: bocaAbajo ? null : gCara
    Gradient {
        id: gCara
        GradientStop { position: 0.0; color: carta._atras ? "#EFE6D4" : "#FFFBF1" }
        GradientStop { position: 0.55; color: carta._atras ? "#E2D7C0" : "#F6EDDA" }
        GradientStop { position: 1.0; color: carta._atras ? "#CFC2A7" : "#E6DAC0" }
    }
    border.width: bocaAbajo ? 0 : Math.max(1, width * 0.014)
    border.color: Qt.rgba(0.36, 0.28, 0.16, 0.55)

    // Sombra sobre el paño (z negativo: por detrás de la propia carta).
    Rectangle {
        z: -1
        x: carta.width * 0.012
        y: carta.width * 0.045
        width: carta.width
        height: carta.height
        radius: carta.radius
        color: "black"
        opacity: 0.36
    }

    // Tus cartas: aro dorado flotante, separado de la carta.
    Rectangle {
        visible: carta.propia && !carta.bocaAbajo
        anchors.centerIn: parent
        width: parent.width + 2 * carta._sepAro
        height: parent.height + 2 * carta._sepAro
        radius: parent.radius + carta._sepAro
        color: "transparent"
        border.width: Math.max(1.2, 1.5 * Tema.escala)
        border.color: Tema.colorAccent
    }
    readonly property real _sepAro: Math.max(2, width * 0.04)

    ReversoCarta {
        visible: carta.bocaAbajo
        anchors.fill: parent
        radio: carta.radius
        skin: carta.reversoSkin
    }

    // ── Índices ──────────────────────────────────────────────────────────
    component Indice: Column {
        spacing: -carta.width * 0.035
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: carta.rango
            color: carta._tinta
            font.pixelSize: Math.max(1, carta.width * 0.38)
            font.letterSpacing: carta.rango === "10" ? -carta.width * 0.045 : 0
            font.family: Tema.fuenteElegante
            font.bold: true
            // La caja de línea de EB Garamond trae mucho aire arriba y abajo.
            lineHeight: 0.80
            lineHeightMode: Text.ProportionalHeight
        }
        PaloIcono {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(1, Math.round(carta.width * 0.27))
            height: width
            letraPalo: carta.letraPalo
            colorPalo: carta._tinta
        }
    }
    Indice {
        visible: !carta.bocaAbajo
        x: carta.width * 0.07
        y: carta.width * 0.05
    }
    Indice {
        visible: !carta.bocaAbajo
        // El "10" lleva las cifras juntas, y ese recorte también se lo resta a su ancho.
        x: carta.width - width - carta.width * (carta.rango === "10" ? 0.115 : 0.07)
        y: carta.height - height - carta.width * 0.07
    }

    Rectangle {
        anchors.fill: parent
        radius: carta.radius
        color: "#0A0604"
        opacity: carta.apagada ? 0.52 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 260 } }
    }
}
