// ListaMensajes.qml (móvil) — lista de burbujas de chat pegada al último mensaje.
//
// No es un ListView a propósito: el ListView solo crea lo que se ve y estima el alto del
// resto, y con mensajes cortos y largos mezclados "ir al final" cambiaba la estimación, eso
// recolocaba la lista y vuelta a empezar, sin fin: el juego se quedaba colgado al abrir
// ciertas conversaciones (2026-12-29, 1 de cada 10 al azar). Aquí todas las burbujas
// existen y su alto es el real; son pocas (50 en un chat directo, 200 en una sala).
import QtQuick

Flickable {
    id: lista
    property alias model: repetidor.model
    property alias delegate: repetidor.delegate
    property alias spacing: pila.spacing
    readonly property alias count: repetidor.count

    function alFinal() { contentY = Math.max(0, contentHeight - height); }

    clip: true
    contentWidth: width
    contentHeight: pila.height
    onContentHeightChanged: alFinal()
    onHeightChanged: alFinal()

    Column {
        id: pila
        width: lista.width
        Repeater { id: repetidor }
    }
}
