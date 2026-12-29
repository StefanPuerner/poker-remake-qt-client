// Hornear.qml — escribe en disco las imágenes de temporada que usan los clientes: el aro del
// marco, la placa de cada puesto y el reverso de carta. Se dibujan una vez aquí, con sus
// texturas y shaders, y en la partida son una imagen más.
//   ./build/TemporadasTest --hornear assets/temporadas/piezas
import QtQuick
import QtQuick.Window

Window {
    id: ventana
    visible: true
    width: 1200
    height: 900
    color: "transparent"
    property var cola: []
    FontLoader { id: fuente; source: "qrc:/qt/qml/PokerTemporadasTest/assets/fonts/EBGaramond.ttf" }
    Binding { target: Tema; property: "fuenteElegante"; value: fuente.name }
    function siguiente() {
        if (cola.length === 0) { Qt.quit(); return; }
        const p = cola.shift();
        p.item.grabToImage(function (r) {
            if (!r.saveToFile(destinoHorno + "/" + p.nombre + ".png")) console.warn("no se pudo escribir", p.nombre);
            ventana.siguiente();
        }, Qt.size(p.w, p.h));
    }
    Repeater {
        id: aros
        model: ["origen", "fuego", "hielo", "rayo"]
        delegate: MarcoFuente {
            required property string modelData
            readonly property var d: Temporadas.datos(modelData)
            tamano: 384
            tema: modelData
            textura: d.textura
            tinteCentro: d.centro; tinteBorde: d.borde; brillo: d.brillo; saturacion: d.saturacion
        }
    }
    Repeater {
        id: placas
        model: 12
        delegate: Item {
            required property int index
            readonly property string tema: ["origen", "fuego", "hielo", "rayo"][Math.floor(index / 3)]
            readonly property int puesto: index % 3 + 1
            // Solo la placa: un trozo del marco con el centro de la placa en el centro.
            width: 128
            height: 128
            clip: true
            MarcoFuente {
                id: m
                conAro: false
                tamano: 384
                tema: parent.tema
                puesto: parent.puesto
                x: 64 - tamano / 2
                y: 64 - (tamano / 2 + (radioExterior + radioInterior) / 2)
            }
        }
    }
    Repeater {
        id: reversos
        model: ["fuego", "hielo", "rayo"]
        delegate: ReversoFuente { required property string modelData; width: 320; height: 448; tema: modelData }
    }
    Timer {
        interval: 2000
        running: true
        onTriggered: {
            for (let i = 0; i < aros.count; i++) ventana.cola.push({ item: aros.itemAt(i), nombre: "marco_" + aros.itemAt(i).modelData, w: 384, h: 384 });
            for (let i = 0; i < placas.count; i++) ventana.cola.push({ item: placas.itemAt(i), nombre: "placa_" + placas.itemAt(i).tema + "_" + placas.itemAt(i).puesto, w: 128, h: 128 });
            for (let i = 0; i < reversos.count; i++) ventana.cola.push({ item: reversos.itemAt(i), nombre: "t_" + reversos.itemAt(i).modelData + "_reverso", w: 320, h: 448 });
            ventana.siguiente();
        }
    }
}
