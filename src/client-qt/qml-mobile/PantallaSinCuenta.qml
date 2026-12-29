// PantallaSinCuenta.qml — lo que ve un invitado en Tienda, Amigos y Cuenta: por qué
// hace falta una cuenta y cómo tenerla.
import QtQuick
import PokerQuickMobile

Item {
    id: pagina
    property string titulo: ""
    property string texto: ""
    signal entrar()
    signal crearCuenta()
    signal atras()
    signal abrirAjustes()
    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        textoCentro: pagina.titulo
        onAtras: pagina.atras()
        onAbrirAjustes: pagina.abrirAjustes()
    }
    Superficie {
        tipo: "panel"
        radio: 15 * Tema.escala
        anchors.horizontalCenter: parent.horizontalCenter
        y: barra.y + barra.height + (pagina.height - barra.y - barra.height - height) / 2
        width: Math.min(460 * Tema.escala, pagina.width - 32 * Tema.escala)
        height: columna.height + 44 * Tema.escala
        Column {
            id: columna
            anchors.centerIn: parent
            width: parent.width - 48 * Tema.escala
            spacing: 14 * Tema.escala
            PaloIcono {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(42 * Tema.escala)
                height: width
                letraPalo: "C"
                colorPalo: Tema.colorOroTexto
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: pagina.texto
                color: Tema.colorTexto
                font.pixelSize: 18 * Tema.escala
                font.family: Tema.fuenteElegante
            }
            Row {
                width: parent.width
                spacing: 12 * Tema.escala
                BotonContorno {
                    width: (parent.width - parent.spacing) / 2
                    implicitHeight: 50 * Tema.escala
                    text: Idioma.t("boton_crear_cuenta")
                    onClicked: pagina.crearCuenta()
                }
                BotonRelleno {
                    width: (parent.width - parent.spacing) / 2
                    implicitHeight: 50 * Tema.escala
                    text: Idioma.t("boton_iniciar_sesion")
                    onClicked: pagina.entrar()
                }
            }
        }
    }
}
