// CampoDatos.qml — una casilla de formulario. En PC es un campo de texto normal; en
// el móvil, el componente del mismo nombre abre CampoEmergente. Las páginas
// compartidas no saben cuál es cuál.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

MarcoHueco {
    id: casilla
    property alias valor: campo.text
    property string etiqueta: ""
    /// Texto cuando está vacía; si no se da, la etiqueta.
    property string pista: etiqueta
    property bool esPassword: false
    property alias maxLongitud: campo.maximumLength
    /// Intro.
    signal aceptado()
    function enfocar() { campo.forceActiveFocus(); }
    height: 52 * Tema.escala
    radius: 10 * Tema.escala
    activo: campo.activeFocus
    TextField {
        id: campo
        anchors.fill: parent
        maximumLength: 32
        background: null
        verticalAlignment: TextInput.AlignVCenter
        leftPadding: 14 * Tema.escala
        rightPadding: (casilla.esPassword ? 46 : 14) * Tema.escala
        topPadding: 0
        bottomPadding: 0
        property bool aLaVista: false
        echoMode: casilla.esPassword && !aLaVista ? TextInput.Password : TextInput.Normal
        color: Tema.colorTexto
        selectByMouse: true
        selectionColor: Tema.conAlfa(Tema.colorAccent, 0.5)
        font.pixelSize: 17 * Tema.escala
        font.family: Tema.fuenteElegante
        Accessible.name: casilla.etiqueta
        onAccepted: casilla.aceptado()
        // Pista propia: la de Material se sube encima del borde al escribir. Esta se
        // queda hasta la primera letra, que con el foco puesto ya no se sabría qué pide.
        Text {
            visible: campo.length === 0
            x: campo.leftPadding + 3 * Tema.escala
            width: campo.width - x - campo.rightPadding
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: casilla.pista
            color: Tema.colorTextoTenue
            font: campo.font
        }
    }
    IconoOjo {
        visible: casilla.esPassword
        oculto: !campo.aLaVista
        anchors.right: parent.right
        anchors.rightMargin: 6 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        onToggled: campo.aLaVista = !campo.aLaVista
    }
}
