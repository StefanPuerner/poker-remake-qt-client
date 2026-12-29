// Main.qml (TemporadasTest) — exposición de las temporadas, un tema por pestaña.
// Cada pestaña enseña, en este orden, todo lo que lleva una temporada:
//   1. Avatar: marco de temporada, reverso de carta y aura de ganador (liderando / ganando)
//   2. Decoraciones de póker
//   3. Mesa: paño y riel (miniatura o tamaño real)
//   4. Efecto all-in (se dispara solo cada 4 s; también con el botón)
//   5. Lote del podio
// Estado y decisiones: docs/plan-temporadas.md, docs/propuesta-elementos-temporada.md
// y docs/temas-temporada-recursos.md.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: ventana
    visible: true
    width: 1800
    height: 1000
    title: "Banco de temporadas"
    color: "#0b1a12"
    FontLoader { id: fuente; source: "qrc:/qt/qml/PokerTemporadasTest/assets/fonts/EBGaramond.ttf" }
    Binding { target: Tema; property: "fuenteElegante"; value: fuente.name }

    readonly property string rutaTexturas: "qrc:/qt/qml/PokerTemporadasTest/assets/temporadas/texturas/"

    readonly property var temas: [
        { nombre: "Temporada 0 · Primigenio", efecto: "origen",
          base: "La primera de todas: oro, esmeralda y madera, los materiales del propio juego. Solo podio." },
        { nombre: "Fuego", efecto: "fuego",
          base: "Brasas, llamas, metal carbonizado. Rojo y ámbar sobre negro.",
          textura: "oxido_variante_b.jpg", tinteCentro: "#140600", tinteBorde: "#ff5a1f", brillo: -0.3, saturacion: -0.5 },
        { nombre: "Hielo", efecto: "hielo",
          base: "Escarcha, cristal, nieve. Azul y blanco sobre azul noche.",
          textura: "hielo_ice001.jpg", tinteCentro: "#06203a", tinteBorde: "#9fdcff", brillo: 0, saturacion: 0 },
        { nombre: "Rayo", efecto: "rayo", modo: "electrico",
          base: "Electricidad sobre acero. Blanco y azul eléctrico sobre negro.",
          textura: "placa_diamante.jpg", tinteCentro: "#0e0220", tinteBorde: "#8a5cff", brillo: 0, saturacion: 0 },
        { nombre: "Cuarto tema", efecto: "",
          base: "Pendiente: el humo se descarta; queda por elegir el cuarto tema." }
    ]

    readonly property var tema: temas[pestanas.currentIndex]
    readonly property bool conDiseno: tema.efecto !== ""
    /// La temporada 0 solo tiene los premios del podio: ni tienda, ni escalera, ni all-in.
    readonly property bool conObjetos: conDiseno && tema.efecto !== "origen"

    // Decoraciones de póker (DecoracionPoker.qml). Todas se quedan (2026-10-04).
    readonly property var decoracionesPoker: [
        { v: "ficha_brasa", n: "Ficha de brasa", tema: "fuego" },
        { v: "as_llamas", n: "As en llamas", tema: "fuego" },
        { v: "rey_brasas", n: "Rey chamuscado", tema: "fuego" },
        { v: "trio_ases_fuego", n: "Trío de ases ardiendo", tema: "fuego" },
        { v: "pila_fundida", n: "Pila de fichas fundiéndose", tema: "fuego" },
        { v: "picas_lava", n: "Picas de lava", tema: "fuego" },
        { v: "ficha_congelada", n: "Ficha congelada", tema: "hielo" },
        { v: "reina_escarcha", n: "Reina de escarcha", tema: "hielo" },
        { v: "escalera_hielo", n: "Escalera real helada", tema: "hielo" },
        { v: "diamante_hielo", n: "Diamante de hielo", tema: "hielo" },
        { v: "carta_bloque_hielo", n: "As en bloque de hielo", tema: "hielo" },
        { v: "ficha_carambanos", n: "Ficha con carámbanos", tema: "hielo" },
        { v: "ficha_electrica", n: "Ficha electrificada", tema: "rayo" },
        { v: "as_cargado", n: "As cargado", tema: "rayo" },
        { v: "trio_sietes_arco", n: "Trío de sietes en cadena", tema: "rayo" },
        { v: "trebol_tormenta", n: "Trébol de tormenta", tema: "rayo" },
        { v: "pila_chispa", n: "Pila con chispas", tema: "rayo" },
        { v: "poker_reyes", n: "Póker de reyes", tema: "rayo" }
    ]

    // Lo que es exclusivo del podio (docs/plan-temporadas.md §14). Lo demás se
    // consigue en la tienda de temporada o en la escalera de Torneos.
    readonly property var lote: [
        { premio: "Marco de temporada (placa de oro, plata o bronce)", p1: true, p2: true, p3: true },
        { premio: "Aura de ganador", p1: true, p2: false, p3: false },
        { premio: "Título con puesto (con efecto del tema)", p1: true, p2: true, p3: true },
        { premio: "Mesa de campeón (puesto bordado)", p1: true, p2: true, p3: true }
    ]

    // Puesto que se enseña en el marco y en la mesa de campeón (1.º a 3.º).
    property int puesto: puestoInicial

    // Mesa a tamaño real (1600×820) o en miniatura.
    property bool mesaReal: mesaRealInicial

    // Contador de fotogramas, para medir el coste de los efectos.
    property int fotogramas: 0
    property int fps: 0
    FrameAnimation { running: true; onTriggered: ventana.fotogramas++ }
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: {
            ventana.fps = ventana.fotogramas;
            if (medir) console.log("[medir] tema=" + pestanas.currentIndex + " fps=" + ventana.fps);
            ventana.fotogramas = 0;
        }
    }
    Text {
        z: 10
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        text: ventana.fps + " fps"
        color: ventana.fps >= 50 ? "#7fd39a" : ventana.fps >= 30 ? "#d8b35c" : "#e07a7a"
        font.pixelSize: 14
        font.bold: true
    }

    header: TabBar {
        id: pestanas
        currentIndex: Math.min(Math.max(temaInicial, 0), ventana.temas.length - 1)
        Repeater {
            model: ventana.temas
            TabButton { text: modelData.nombre }
        }
    }

    component Titulo: Text {
        Layout.leftMargin: 24
        Layout.topMargin: 10
        color: "#f0c96a"
        font.pixelSize: 20
        font.bold: true
    }
    component Pie: Text {
        color: "#c9bfa6"
        font.pixelSize: 13
        horizontalAlignment: Text.AlignHCenter
    }

    ScrollView {
        id: desplazable
        anchors.fill: parent
        Component.onCompleted: Qt.callLater(function () { desplazable.contentItem.contentY = desplazamientoInicial; })
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            width: parent.width
            spacing: 14

            Text {
                Layout.leftMargin: 24
                Layout.topMargin: 12
                Layout.fillWidth: true
                Layout.rightMargin: 24
                text: ventana.tema.base
                color: "#e8dcc0"
                font.pixelSize: 16
                wrapMode: Text.WordWrap
            }

            // ── 1. Avatar ──────────────────────────────────────────────────
            Titulo { text: "Avatar: marco, reverso y aura de ganador"; visible: ventana.conDiseno }
            Row {
                Layout.leftMargin: 24
                spacing: 40
                visible: ventana.conDiseno

                Column {
                    spacing: 6
                    Item {
                        width: 260; height: 260
                        MarcoTemporada {
                            anchors.centerIn: parent
                            tamano: 220
                            tema: ventana.tema.efecto
                            puesto: ventana.puesto
                        }
                    }
                    Pie { width: 260; text: "Marco de temporada · " + ventana.puesto + ".º" }
                }
                Column {
                    visible: ventana.conObjetos
                    spacing: 6
                    Item {
                        width: 160; height: 260
                        ReversoCarta { anchors.centerIn: parent; width: 140; height: 196; skin: ventana.conObjetos ? "t_" + ventana.tema.efecto + "_reverso" : "" }
                    }
                    Pie { width: 160; text: "Reverso de carta" }
                }
                Column {
                    spacing: 6
                    Item {
                        width: 240; height: 260
                        Avatar { anchors.centerIn: parent; letra: "P"; tamano: 90; marco: "oro"; efecto: "t_" + ventana.tema.efecto + "_aura"; aura: "lidera" }
                    }
                    Pie { width: 240; text: "Aura · liderando la partida" }
                }
                Column {
                    spacing: 6
                    Item {
                        width: 240; height: 260
                        Avatar {
                            anchors.centerIn: parent; letra: "P"; tamano: 90; marco: "oro"; aura: "gana"
                            efecto: "t_" + ventana.tema.efecto + "_aura"; textura: "t_" + ventana.tema.efecto + "_marco_" + Math.max(1, ventana.puesto)
                            readonly property var decos: Temporadas.decoraciones[ventana.tema.efecto] || ["", "", "", "", "", ""]
                            decoracionLateral1: decos[0]; decoracionLateral2: decos[2]; decoracionSuperior: decos[5]
                        }
                    }
                    Pie { width: 240; text: "Aura · gana la partida" }
                }
            }

            // ── Títulos con puesto ─────────────────────────────────────────
            Titulo { text: "Títulos con puesto"; visible: ventana.conDiseno }
            Row {
                Layout.leftMargin: 24
                spacing: 30
                visible: ventana.conDiseno
                Repeater {
                    model: [1, 2, 3]
                    delegate: Rectangle {
                        width: 320; height: 84; radius: 10
                        color: "#0f2318"; border.color: "#2c4a36"
                        TituloTemporada { anchors.centerIn: parent; tema: ventana.tema.efecto; puesto: modelData }
                    }
                }
            }

            // ── 2. Decoraciones ────────────────────────────────────────────
            Titulo { text: "Decoraciones de póker"; visible: ventana.conObjetos }
            Flow {
                Layout.leftMargin: 24
                Layout.rightMargin: 24
                Layout.fillWidth: true
                spacing: 18
                visible: ventana.conObjetos
                Repeater {
                    model: ventana.decoracionesPoker.filter(function (d) { return d.tema === ventana.tema.efecto; })
                    delegate: Column {
                        spacing: 4
                        Rectangle {
                            width: 170; height: 170; radius: 12
                            color: "#0f2318"; border.color: "#2c4a36"
                            DecoracionPoker { anchors.centerIn: parent; variante: modelData.v }
                        }
                        Pie { text: modelData.n; width: 170; wrapMode: Text.WordWrap }
                    }
                }
            }

            // ── 3. Mesa ────────────────────────────────────────────────────
            RowLayout {
                visible: ventana.conDiseno
                spacing: 16
                Titulo { text: "Mesa: paño y riel" }
                Button {
                    Layout.topMargin: 10
                    text: ventana.puesto === 0 ? "Mesa de tienda (sin puesto)" : "Mesa de campeón: " + ventana.puesto + ".º"
                    onClicked: ventana.puesto = (ventana.puesto + 1) % 4
                }
                Button {
                    Layout.topMargin: 10
                    text: ventana.mesaReal ? "Ver en miniatura" : "Ver a tamaño real (1600×820)"
                    onClicked: ventana.mesaReal = !ventana.mesaReal
                }
            }
            Tapete {
                Layout.leftMargin: 24
                visible: ventana.conDiseno
                Layout.preferredWidth: ventana.mesaReal ? 1600 : 600
                Layout.preferredHeight: ventana.mesaReal ? 820 : 310
                animado: true
                preset: "t_" + ventana.tema.efecto + (ventana.puesto > 0 ? "_campeon_" + ventana.puesto : "_pano")
                bordePreset: ventana.conDiseno ? "t_" + ventana.tema.efecto + "_borde" : ""
            }

            // ── 4. All-in ──────────────────────────────────────────────────
            // Se dispara una sola vez por evento: al ir all-in y cuando ese mismo
            // jugador gana la mano. Puede salir de cualquiera de los 8 asientos.
            // Aquí con la forma de la mesa de la partida: una elipse que se sale.
            RowLayout {
                visible: ventana.conObjetos
                spacing: 12
                Titulo { text: "Efecto all-in" }
                Button { Layout.topMargin: 10; text: "All-in"; onClicked: mesaAllIn.disparar(0, "allin") }
                Button { Layout.topMargin: 10; text: "Gana tras all-in"; onClicked: mesaAllIn.disparar(0, "gana") }
                Button { Layout.topMargin: 10; text: "Desde otro sitio"; onClicked: mesaAllIn.disparar(1 + Math.floor(Math.random() * 4), "allin") }
            }
            Tapete {
                id: mesaAllIn
                objectName: "efectoAllIn"
                Layout.leftMargin: 24
                Layout.preferredWidth: 900
                Layout.preferredHeight: 416
                visible: ventana.conObjetos
                clip: true
                animado: true
                elipse: true
                centro: Qt.point(width / 2, height * 0.17)
                radios: Qt.size(width * 0.545, height * 0.6425)
                centroEmblema: Qt.point(width / 2, height * 0.45)
                preset: "t_" + ventana.tema.efecto + "_pano"
                bordePreset: "t_" + ventana.tema.efecto + "_borde"
                function disparar(asiento, motivo) {
                    const sitios = [[0.24, 0.88], [0.06, 0.5], [0.3, 0.12], [0.7, 0.12], [0.94, 0.5]];
                    const s = sitios[asiento % sitios.length];
                    efectoAllIn.disparar(ventana.tema.efecto, width * s[0], height * s[1], motivo);
                }
                EfectoAllIn {
                    id: efectoAllIn
                    anchors.fill: parent
                    elipse: true
                    centro: mesaAllIn.centro
                    radios: mesaAllIn.radios
                }
            }

            // ── 5. Lote del podio ──────────────────────────────────────────
            Titulo { text: "Exclusivo del podio (por puesto)" }
            ColumnLayout {
                Layout.leftMargin: 24
                Layout.preferredWidth: 620
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Premio"; color: "#9fb3a6"; font.bold: true; Layout.fillWidth: true }
                    Text { text: "1.º"; color: "#9fb3a6"; font.bold: true; Layout.preferredWidth: 40 }
                    Text { text: "2.º"; color: "#9fb3a6"; font.bold: true; Layout.preferredWidth: 40 }
                    Text { text: "3.º"; color: "#9fb3a6"; font.bold: true; Layout.preferredWidth: 40 }
                }
                Repeater {
                    model: ventana.lote
                    delegate: RowLayout {
                        Layout.fillWidth: true
                        Text { text: modelData.premio; color: "#e8dcc0"; Layout.fillWidth: true }
                        Text { text: modelData.p1 ? "✔" : "—"; color: "#e8dcc0"; Layout.preferredWidth: 40 }
                        Text { text: modelData.p2 ? "✔" : "—"; color: "#e8dcc0"; Layout.preferredWidth: 40 }
                        Text { text: modelData.p3 ? "✔" : "—"; color: "#e8dcc0"; Layout.preferredWidth: 40 }
                    }
                }
            }

            Item { Layout.preferredHeight: 30 }
        }
    }
}
