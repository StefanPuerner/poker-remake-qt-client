// BotonPersona.qml — los tres puntos de la ficha y del chat de alguien: quitarlo de amigos,
// bloquearlo o denunciarlo. Solo avisa de lo elegido; lo hace Main.qml (accionPersona).
import QtQuick
import PokerQuickMobile

BotonIcono {
    id: boton
    property bool esAmigo: false
    property bool bloqueado: false
    signal elegida(string accion)
    function abrir() { menu.open(); }
    width: 42 * Tema.escala
    icono: "opciones"
    descripcion: Idioma.t("persona_opciones")
    encendido: menu.visible
    onClicked: abrir()
    MenuOpciones {
        id: menu
        x: boton.width - width
        y: boton.height + 6 * Tema.escala
        opciones: (boton.esAmigo ? [{ icono: "quitarPersona", texto: Idioma.t("persona_quitar"), accion: "quitar" }] : [])
            .concat([boton.bloqueado ? { icono: "prohibido", texto: Idioma.t("persona_desbloquear"), accion: "desbloquear" }
                                     : { icono: "prohibido", texto: Idioma.t("persona_bloquear"), accion: "bloquear" },
                     { icono: "bandera", texto: Idioma.t("persona_denunciar"), accion: "denunciar", peligro: true }])
        onElegida: (accion) => boton.elegida(accion)
    }
}
