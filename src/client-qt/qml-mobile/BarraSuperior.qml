// BarraSuperior.qml (móvil) — cabecera de cada página: volver, título, lo que
// aporte la página (saldo) y ajustes.
//
// El canto va fino a propósito (pedido del usuario sobre el prototipo): es una
// barra ancha y un doble borde como el de los botones la hacía pesada.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Superficie {
    id: barra
    property string textoCentro: ""
    /// Saldo de Tréboles; -1 = no enseñarlo.
    property int treboles: -1
    property bool mostrarAtras: true
    signal abrirAjustes()
    signal atras()
    /// Botones propios de la página, a la izquierda del saldo.
    default property alias acciones: filaAcciones.data

    tipo: "panel"
    radio: 13 * Tema.escala
    separacion: 1
    fuerzaHilo: 0.38
    height: Math.max(Tema.tamanoMinTactil + 10 * Tema.escala, 54 * Tema.escala)

    BotonIcono {
        id: botonAtras
        visible: barra.mostrarAtras
        icono: "atras"
        descripcion: Idioma.t("boton_volver")
        width: Math.max(Tema.tamanoMinTactil, 42 * Tema.escala)
        anchors.left: parent.left
        anchors.leftMargin: 7 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        onClicked: barra.atras()
    }
    Text {
        anchors.left: botonAtras.visible ? botonAtras.right : parent.left
        anchors.leftMargin: 14 * Tema.escala
        anchors.right: filaAcciones.left
        anchors.rightMargin: 10 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        text: barra.textoCentro
        color: Tema.colorTexto
        elide: Text.ElideRight
        font.pixelSize: 23 * Tema.escala
        font.bold: true
        font.family: Tema.fuenteElegante
    }
    Row {
        id: filaAcciones
        anchors.right: saldo.visible ? saldo.left : botonAjustes.left
        anchors.rightMargin: 10 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8 * Tema.escala
    }
    SaldoTreboles {
        id: saldo
        visible: barra.treboles >= 0
        cantidad: Math.max(0, barra.treboles)
        anchors.right: botonAjustes.left
        anchors.rightMargin: 12 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
    }
    BotonIcono {
        id: botonAjustes
        icono: "ajustes"
        descripcion: Idioma.t("titulo_ajustes")
        width: botonAtras.width
        anchors.right: parent.right
        anchors.rightMargin: 7 * Tema.escala
        anchors.verticalCenter: parent.verticalCenter
        onClicked: barra.abrirAjustes()
    }
}
