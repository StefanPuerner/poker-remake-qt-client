// SelectorNumerico.qml (móvil) — un número entre − y +. Mantener pulsado repite, cada
// vez más deprisa; tocar la cifra abre el teclado para escribirla.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Row {
    id: selectorNumerico
    property int valor: 0
    property int minimo: 0
    property int maximo: 999999
    property int paso: 1
    property bool compacto: false
    readonly property real tamBoton: compacto ? 40 * Tema.escala : Tema.tactil
    signal cambiado(int nuevoValor)

    spacing: 6 * Tema.escala

    function fijar(v) {
        var acotado = Math.max(minimo, Math.min(maximo, v));
        if (acotado !== valor) {
            valor = acotado;
            cambiado(acotado);
        }
    }

    component Tecla: BotonIcono {
        id: tecla
        property int sentido: 1
        property int repeticiones: 0
        width: selectorNumerico.tamBoton
        icono: sentido > 0 ? "mas" : "menos"
        descripcion: sentido > 0 ? "+" : "−"
        enabled: sentido > 0 ? selectorNumerico.valor < selectorNumerico.maximo : selectorNumerico.valor > selectorNumerico.minimo
        opacity: enabled ? 1 : 0.45
        onClicked: if (repeticiones === 0) selectorNumerico.fijar(selectorNumerico.valor + sentido * selectorNumerico.paso)
        onPulsadoChanged: if (pulsado) repeticiones = 0
        Timer {
            running: tecla.pulsado
            repeat: true
            interval: tecla.repeticiones === 0 ? 420 : tecla.repeticiones < 8 ? 110 : 45
            onTriggered: {
                tecla.repeticiones++;
                selectorNumerico.fijar(selectorNumerico.valor + tecla.sentido * selectorNumerico.paso);
            }
        }
    }

    Tecla { sentido: -1 }
    Item {
        width: Math.max(textoValor.implicitWidth + 20 * Tema.escala, (selectorNumerico.compacto ? 66 : 84) * Tema.escala)
        height: selectorNumerico.tamBoton
        MarcoHueco { anchors.fill: parent; radius: 9 * Tema.escala }
        Text {
            id: textoValor
            anchors.centerIn: parent
            text: Idioma.num(selectorNumerico.valor)
            font.pixelSize: 18 * Tema.escala
            font.bold: true
            font.family: Tema.fuenteElegante
            color: Tema.colorTexto
        }
        MouseArea {
            anchors.fill: parent
            onClicked: campoExacto.abrir(selectorNumerico.valor.toString())
        }
    }
    Tecla { sentido: 1 }

    CampoEmergente {
        id: campoExacto
        parent: Overlay.overlay
        etiqueta: Idioma.t("etiqueta_valor_exacto")
        soloNumerico: true
        onAceptado: (texto) => {
            var n = parseInt(texto, 10);
            if (!isNaN(n)) selectorNumerico.fijar(n);
        }
    }
}
