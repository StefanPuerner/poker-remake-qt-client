// MarcoTemporada.qml (móvil) — el aro de temporada, que sustituye al de nivel. "tamano" es el
// diámetro exterior. El aro y la placa del puesto son imágenes horneadas desde el banco
// (temporadas-test/Hornear.qml); aquí solo se mueven las partículas del tema.
import QtQuick

Item {
    id: marco
    property string tema: "origen"
    property int puesto: 0          ///< 1-3: placa con el número; 0, sin placa
    property real tamano: 100
    /// Llamas, copos o arcos alrededor. Apagado, el marco es una imagen quieta.
    property bool conEfectos: true
    readonly property var datos: Temporadas.datos(tema)
    readonly property string _dir: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/piezas/"
    width: tamano
    height: tamano
    Image {
        anchors.fill: parent
        source: marco._dir + "marco_" + marco.tema + ".png"
        mipmap: true
    }
    Loader {
        anchors.centerIn: parent
        active: marco.conEfectos && marco.tema !== "origen" && marco.visible
        sourceComponent: EfectosMarco {
            width: 220
            height: 220
            scale: marco.tamano / 220
            tema: marco.tema
            modo: marco.datos.modo
        }
    }
    Image {
        // La placa mide 1,35 veces el grosor del aro; en avatares pequeños crece para que el
        // número se lea. En la imagen ocupa 83 de 128 (el resto es margen para la sombra).
        readonly property real radio: Math.max(marco.tamano * 0.108, Math.min(marco.tamano * 0.17, 9))
        visible: marco.puesto >= 1 && marco.puesto <= 3
        width: radio * 2 * 128 / 83
        height: width
        x: (marco.width - width) / 2
        y: marco.height / 2 * (1 + (1 + 215 / 256) / 2) - height / 2
        source: visible ? marco._dir + "placa_" + marco.tema + "_" + marco.puesto + ".png" : ""
        mipmap: true
    }
}
