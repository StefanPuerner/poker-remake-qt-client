// SelectorMotivo.qml — por qué se denuncia o se suspende a alguien: dos filas que llenan el
// ancho, tres motivos y dos. Los mismos que acepta el servidor (Convivencia.cpp).
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Column {
    id: selector
    property string motivo: ""
    readonly property var motivos: ["insultos", "sexual", "odio", "suplantar", "otro"]
    signal elegido(string cual)
    spacing: 7 * Tema.escala
    Repeater {
        model: [selector.motivos.slice(0, 3), selector.motivos.slice(3)]
        delegate: Row {
            id: hilera
            required property var modelData
            width: selector.width
            spacing: 8 * Tema.escala
            Repeater {
                model: hilera.modelData
                delegate: BotonContorno {
                    required property string modelData
                    width: (hilera.width - (hilera.modelData.length - 1) * hilera.spacing) / hilera.modelData.length
                    implicitHeight: 44 * Tema.escala
                    text: Idioma.t("motivo_" + modelData)
                    activo: selector.motivo === modelData
                    onClicked: selector.elegido(modelData)
                }
            }
        }
    }
}
