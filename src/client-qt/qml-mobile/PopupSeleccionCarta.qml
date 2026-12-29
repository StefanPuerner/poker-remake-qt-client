// PopupSeleccionCarta.qml (móvil) — mismo rol que el de escritorio (ver
// src/client-qt/qml/PopupSeleccionCarta.qml): selector de "qué carta de
// la baraja" para la tarjeta sintética "Carta de póker" de la Tienda.
// Port de escritorio, Fase M2 del port de progresión a móvil
// (2026-09-01, ver memoria qt_mobile_progression_port_plan), con DOS
// diferencias deliberadas:
// - Layout en Flow (envuelve solo) en vez de una Row fija de 13
//   columnas por palo -- a 58*escala por carta, 13 en fila son ~750px,
//   más ancho que la mayoría de móviles en vertical. Flow deja que cada
//   palo ocupe las filas que hagan falta según el ancho real.
// - "pressed" en vez de "hover" para el feedback al tocar (no hay ratón
//   en móvil, ver el resto de qml-mobile/).
// Solo ELIGE (cartaElegida) y se cierra -- comprar/equipar de verdad
// vive en la tarjeta "Carta de póker" de la Tienda (Main.qml), igual
// que escritorio.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

PopupRoyal {
    id: popup
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(480 * Tema.escala, (parent ? parent.width : 480) - 32 * Tema.escala)
    height: Math.min(620 * Tema.escala, (parent ? parent.height : 620) - 32 * Tema.escala)
    padding: 16 * Tema.escala
    // Registro en EstadoOverlays -- mismo criterio que CampoEmergente/
    // PanelVoto/ChuletaFlotante: "closePolicy: CloseOnEscape" ya cierra
    // con la tecla Esc de verdad, pero el gesto de atrás de Android
    // llega como cierre de ventana, no como tecla -- sin este registro,
    // Main.qml::consumirAtras() no sabe que este popup está abierto y
    // se salta directo a navegar la pantalla de detrás (bug real
    // reportado 2026-09-02, "no funciona en las secciones nuevas").
    // Tamaño de cada carta del selector -- más compacto que escritorio
    // (58/80) para caber varias por fila en un móvil en vertical, sin
    // bajar del suelo de accesibilidad táctil.
    // Se reparten el ancho entero de la fila, sin hueco suelto a la derecha.
    readonly property real anchoLista: width - 2 * padding - 12 * Tema.escala
    readonly property real huecoCeldas: 6 * Tema.escala
    readonly property int porFila: Math.max(1, Math.floor((anchoLista + huecoCeldas)
                                   / (Math.max(Tema.tamanoMinTactil, 50 * Tema.escala) + huecoCeldas)))
    readonly property real anchoCelda: Math.floor((anchoLista - (porFila - 1) * huecoCeldas) / porFila)
    // Bajo el naipe, el precio (o que ya es tuya): encima de él no se leía.
    readonly property real altoPie: 17 * Tema.escala
    readonly property real altoCelda: anchoCelda * 1.24 + altoPie

    signal cartaElegida(string codigo)

    property var cartas: []
    property string decoracionLateral1: ""
    property string decoracionLateral2: ""
    property string seleccionActual: ""

    readonly property var suits: ["treboles", "diamantes", "corazones", "picas"]
    readonly property var suitsNombre: ({
        "treboles": Idioma.t("palo_treboles"), "diamantes": Idioma.t("palo_diamantes"),
        "corazones": Idioma.t("palo_corazones"), "picas": Idioma.t("palo_picas")
    })
    readonly property var rangos: ["2", "3", "4", "5", "6", "7", "8", "9", "10",
                                    "jack", "queen", "king", "ace"]

    function cartaDe(rango, palo) {
        var buscado = "carta_" + rango + "_" + palo;
        for (var i = 0; i < cartas.length; i++) {
            if (cartas[i].codigo === buscado) return cartas[i];
        }
        return null;
    }
    // Duplicado a propósito de Avatar.qml::colorPaloCarta() -- mismo
    // criterio que escritorio, este fichero no depende de Avatar.qml
    // para nada más.
    function colorPaloCarta(codigo) {
        return (codigo.indexOf("_corazones") >= 0 || codigo.indexOf("_diamantes") >= 0)
               ? "#8a2c22" : "#1c1c1c";
    }
    // Proporción del naipe y cuánto del PNG es margen transparente (el
    // naipe mide 218x288 en un lienzo de 320x320) -- mismo criterio y
    // mismos números que Avatar.qml::aspectoCarta/escalaLienzoCarta, ver
    // allí el porqué. Aquí pasaba lo mismo que en el avatar: la Image se
    // ponía "del tamaño de la celda" y PreserveAspectFit, con un lienzo
    // cuadrado dentro de una celda que no lo es, dejaba el naipe más
    // pequeño que su propio respaldo de color.
    readonly property real aspectoCarta: 0.756
    readonly property real escalaLienzoCarta: 320 / 218


    contentItem: Item {

        Text {
            id: tituloPopup
            text: Idioma.t("popup_carta_titulo")
            color: Tema.colorTexto
            font.family: Tema.fuenteElegante
            font.pixelSize: 22 * Tema.escala
            font.bold: true
        }
        Text {
            id: descripcionPopup
            anchors.top: tituloPopup.bottom
            anchors.topMargin: 6 * Tema.escala
            width: parent.width
            wrapMode: Text.WordWrap
            text: Idioma.t("popup_carta_descripcion")
            color: Tema.colorTextoTenue
            font.pixelSize: 15 * Tema.escala
        }

        ScrollView {
            anchors.top: descripcionPopup.bottom
            anchors.topMargin: 10 * Tema.escala
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            Column {
                width: popup.anchoLista
                spacing: 10 * Tema.escala

                Repeater {
                    model: popup.suits
                    delegate: Column {
                        id: filaPalo
                        required property string modelData
                        width: parent ? parent.width : 0
                        spacing: 4 * Tema.escala

                        Text {
                            text: popup.suitsNombre[filaPalo.modelData]
                            color: Tema.colorTextoMuyTenue
                            font.pixelSize: 12.5 * Tema.escala
                            font.letterSpacing: 1
                        }
                        Flow {
                            width: parent.width
                            spacing: popup.huecoCeldas

                            Repeater {
                                model: popup.rangos
                                // "filaPalo" por id -- mismo motivo que
                                // escritorio: bajo "pragma
                                // ComponentBehavior: Bound" un Repeater
                                // anidado dos niveles no puede tipar
                                // parent.parent.modelData.
                                delegate: Superficie {
                                    tipo: "panel"
                                    colorHilo: elegida ? Tema.colorAccent : equipada ? "#FFFFFF" : Tema.colorBorde
                                    fuerzaHilo: elegida ? 1 : 0.4
                                    id: celdaCarta
                                    required property string modelData
                                    property string codigoCarta: "carta_" + modelData + "_" + filaPalo.modelData
                                    property var infoCarta: popup.cartaDe(modelData, filaPalo.modelData)
                                    property bool poseida: infoCarta ? infoCarta.poseido === 1 : false
                                    property bool equipada: codigoCarta === popup.decoracionLateral1 ||
                                                             codigoCarta === popup.decoracionLateral2
                                    property bool elegida: codigoCarta === popup.seleccionActual

                                    width: popup.anchoCelda
                                    height: popup.altoCelda
                                    readonly property real altoCarta: popup.altoCelda - popup.altoPie - 9 * Tema.escala
                                    readonly property real anchoCarta: altoCarta * popup.aspectoCarta
                                    scale: zonaClic.pressed ? 0.94 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 90 } }
                                    radius: 6 * Tema.escala

                                    // El naipe manda: el respaldo se calcula a
                                    // partir de él con un margen fino, y la
                                    // Image se hace más grande que él para
                                    // compensar el margen transparente del PNG.
                                    Rectangle {
                                        id: respaldo
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: 5 * Tema.escala
                                        width: celdaCarta.anchoCarta * 1.06
                                        height: celdaCarta.altoCarta * 1.05
                                        radius: width * 0.14
                                        color: popup.colorPaloCarta(celdaCarta.codigoCarta)
                                    }
                                    Image {
                                        anchors.centerIn: respaldo
                                        width: celdaCarta.anchoCarta * popup.escalaLienzoCarta
                                        height: width
                                        opacity: celdaCarta.poseida ? 1.0 : 0.8
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        // Ver Avatar.qml: sin mipmap, encoger el
                                        // PNG a este tamaño deja bordes dentados.
                                        mipmap: true
                                        source: "qrc:/qt/qml/PokerQuickMobile/assets/iconos/" + celdaCarta.codigoCarta + ".png"
                                    }
                                    Item {
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 1 * Tema.escala
                                        width: parent.width
                                        height: popup.altoPie
                                        Row {
                                            anchors.centerIn: parent
                                            visible: !celdaCarta.poseida
                                            spacing: 3 * Tema.escala
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "30"
                                                color: Tema.colorOroTexto
                                                font.family: Tema.fuenteElegante
                                                font.pixelSize: 13 * Tema.escala
                                            }
                                            IconoTrebol {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 10 * Tema.escala
                                                height: width
                                                colorTrebol: Tema.colorOroTexto
                                            }
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            visible: celdaCarta.poseida
                                            width: parent.width - 4 * Tema.escala
                                            horizontalAlignment: Text.AlignHCenter
                                            fontSizeMode: Text.HorizontalFit
                                            minimumPixelSize: 6
                                            text: Idioma.t(celdaCarta.equipada ? "tienda_puesto" : "tienda_tuyo")
                                            color: celdaCarta.equipada ? Tema.colorOroTexto : Tema.colorTextoTenue
                                            font.family: Tema.fuenteElegante
                                            font.pixelSize: 12 * Tema.escala
                                        }
                                    }

                                    MouseArea {
                                        id: zonaClic
                                        anchors.fill: parent
                                        onClicked: {
                                            popup.cartaElegida(celdaCarta.codigoCarta);
                                            popup.close();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
