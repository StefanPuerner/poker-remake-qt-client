// RepartoVolando.qml — capa transparente sobre la mesa por la que vuelan cartas
// boca abajo: el reparto de la mano (mazo -> asientos) y la recogida (al revés).
//
// Uso: lanzar(x0, y0, x1, y1, w0, h0, w1, h1, rotFinal, retrasoMs, vueloMs, reverso,
//             nombre, indice)
// Las coordenadas son las de esta capa (Mesa.qml la estira sobre toda la mesa). La
// carta sale midiendo w0 x h0, llega midiendo w1 x h1 y termina girada "rotFinal"
// grados. Al aterrizar emite aterrizo(nombre, indice); cuando ya no queda ninguna en
// el aire, todasAterrizaron().
//
// Las cartas están creadas de antemano y en vuelo solo se MUEVEN, giran y escalan:
// crear dieciocho de golpe, o cambiarles el tamaño en cada fotograma, obligaba a
// rehacerlas enteras justo cuando más fluido tiene que ir.
pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: capa

    // Tope de seguridad: 9 jugadores x 2 cartas = 18. Por encima no se anima.
    readonly property int maximoEnVuelo: 24
    property int enVuelo: 0

    signal aterrizo(string nombre, int indice)
    signal todasAterrizaron()

    enabled: false   // no captura ratón

    function lanzar(x0, y0, x1, y1, w0, h0, w1, h1, rotFinal, retrasoMs, vueloMs, reverso, nombre, indice) {
        for (var i = 0; i < cartas.count; i++) {
            var c = cartas.itemAt(i);
            if (!c || c.ocupada) continue;
            c.x0 = x0; c.y0 = y0; c.x1 = x1; c.y1 = y1;
            c.w0 = w0; c.h0 = h0; c.w1 = w1; c.h1 = h1;
            c.rotFinal = rotFinal; c.retraso = retrasoMs; c.vuelo = vueloMs;
            c.reverso = reverso; c.nombre = nombre; c.indice = indice;
            c.salir(enVuelo);
            enVuelo++;
            return true;
        }
        return false;
    }

    function cartaAterrizada(nombre, indice) {
        enVuelo = Math.max(0, enVuelo - 1);
        aterrizo(nombre, indice);
        if (enVuelo === 0) todasAterrizaron();
    }

    Repeater {
        id: cartas
        model: capa.maximoEnVuelo
        delegate: Item {
            id: vuela
            property bool ocupada: false
            property real x0: 0
            property real y0: 0
            property real x1: 0
            property real y1: 0
            property real w0: 1
            property real h0: 1
            property real w1: 1
            property real h1: 1
            property real rotFinal: 0
            property int retraso: 0
            property int vuelo: 300
            property string reverso: ""
            property string nombre: ""
            property int indice: 0
            // 0 = en el mazo, 1 = en el asiento.
            property real progreso: 0
            // Curva suave con un pequeño arco (las cartas "se lanzan", no se arrastran).
            readonly property real arco: Math.min(30 * Tema.escala,
                Math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)) * 0.10)

            function salir(orden) {
                progreso = 0;
                z = orden;
                ocupada = true;
                animando.restart();
            }

            // Del tamaño mayor de los dos, para que nunca se vea ampliada.
            width: Math.max(w0, w1)
            height: Math.max(h0, h1)
            visible: ocupada && progreso > 0
            x: x0 + (x1 - x0) * progreso - width / 2
            y: y0 + (y1 - y0) * progreso - Math.sin(Math.PI * progreso) * arco - height / 2
            rotation: rotFinal * progreso
            transform: Scale {
                origin.x: vuela.width / 2
                origin.y: vuela.height / 2
                xScale: (vuela.w0 + (vuela.w1 - vuela.w0) * vuela.progreso) / vuela.width
                yScale: (vuela.h0 + (vuela.h1 - vuela.h0) * vuela.progreso) / vuela.height
            }

            SequentialAnimation {
                id: animando
                PauseAnimation { duration: vuela.retraso }
                NumberAnimation {
                    target: vuela
                    property: "progreso"
                    from: 0
                    to: 1
                    duration: vuela.vuelo
                    easing.type: Easing.OutCubic
                }
                ScriptAction {
                    script: {
                        vuela.ocupada = false;
                        capa.cartaAterrizada(vuela.nombre, vuela.indice);
                    }
                }
            }

            // Sombra corta + la carta (dorso con el reverso equipado, si lo hay).
            Rectangle {
                x: vuela.width * 0.012
                y: vuela.width * 0.045
                width: vuela.width
                height: vuela.height
                radius: dorso.radio
                color: "black"
                opacity: 0.36
            }
            ReversoCarta {
                id: dorso
                anchors.fill: parent
                skin: vuela.reverso
            }
        }
    }
}
