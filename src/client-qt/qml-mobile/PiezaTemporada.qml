// PiezaTemporada.qml (móvil) — cualquier objeto de temporada dibujado a partir de su código,
// para la vitrina, la tienda y los retos. Con "viva" se mueve; sin ella es una miniatura
// quieta. "treboles" es el único código que no es un objeto.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: pieza
    property string codigo: ""
    property bool viva: false
    /// Quién lo lleva, para los que se ponen en el avatar.
    property string letra: ""
    property int accountId: 0
    property string marco: ""
    readonly property var datos: Temporadas.leer(codigo)
    readonly property string _tipo: codigo === "treboles" ? "treboles" : datos ? datos.pieza : ""
    readonly property real _lado: Math.min(width, height)
    readonly property real _anchoMesa: Math.min(width, height / 0.54)
    width: 60 * Tema.escala
    height: width

    Loader {
        anchors.centerIn: parent
        active: pieza._tipo !== "" && pieza._lado > 0
        // Las miniaturas, repartidas en varios fotogramas: la vitrina enseña quince de golpe.
        asynchronous: !pieza.viva
        sourceComponent: ({ treboles: cTreboles, decoracion: cDecoracion, reverso: cReverso, marco: cMarco, aura: cAura,
                            titulo: cTitulo, reto: cReto, borde: cMesa, pano: cMesa, campeon: cMesa, allin: cMesa })[pieza._tipo] || null
    }
    Component { id: cTreboles; IconoTrebol { width: pieza._lado * 0.62; height: width; colorTrebol: Tema.colorOroTexto } }
    Component {
        id: cDecoracion
        Item {
            width: pieza._lado
            height: width
            DecoracionPoker { anchors.centerIn: parent; variante: pieza.codigo; animado: pieza.viva; scale: pieza._lado / 128 }
        }
    }
    Component { id: cReverso; Carta { height: pieza._lado * 0.94; width: height / 1.4; reversoSkin: pieza.codigo } }
    Component {
        id: cMarco
        Avatar {
            tamano: pieza._lado * 0.68
            letra: pieza.letra; accountId: pieza.accountId
            textura: pieza.codigo
            conEfectos: pieza.viva
        }
    }
    Component {
        id: cAura
        Avatar {
            tamano: pieza._lado * 0.5
            letra: pieza.letra; accountId: pieza.accountId
            marco: pieza.marco || "oro"
            efecto: pieza.codigo
            aura: "gana"
            conEfectos: pieza.viva
        }
    }
    Component {
        id: cTitulo
        TituloTemporada {
            width: pieza.width
            // Más bajo si la palabra no cabe: la letra mide 0,42 del alto.
            height: Math.min(pieza.height, pieza.width / Math.max(3, pieza.datos.puesto === 2 ? 4.6 : 3.7), 64 * Tema.escala)
            tema: pieza.datos.tema
            puesto: pieza.datos.puesto
            animado: pieza.viva
        }
    }
    Component { id: cReto; PaloIcono { width: pieza._lado * 0.5; height: width; letraPalo: Temporadas.datos(pieza.datos.tema).palo; colorPalo: Temporadas.datos(pieza.datos.tema).color } }
    Component {
        id: cMesa
        Tapete {
            id: mesa
            readonly property string base: "t_" + pieza.datos.tema + "_"
            width: pieza._anchoMesa
            height: width * 0.54
            preset: pieza._tipo === "borde" ? "" : pieza._tipo === "allin" ? base + "pano" : pieza.codigo
            bordePreset: pieza._tipo === "borde" || (pieza._tipo === "campeon" && pieza.datos.tema !== "origen") ? base + "borde" : ""
            miniatura: !pieza.viva && pieza._tipo === "borde"
            animado: pieza.viva
            EfectoAllIn {
                id: efecto
                anchors.fill: parent
                visible: pieza._tipo === "allin"
                grosorRiel: mesa.grosorRiel
                congelado: visible && !pieza.viva
                Component.onCompleted: if (congelado) { tema = pieza.datos.tema; origen = Qt.point(width * 0.28, height * 0.9); }
                Timer {
                    interval: 3000
                    running: pieza.viva && efecto.visible
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: efecto.disparar(pieza.datos.tema, efecto.width * 0.28, efecto.height * 0.9, "allin")
                }
            }
        }
    }
}
