// Asiento.qml — un jugador en la mesa.
//
// Dos formas con las mismas piezas:
//   - rival: avatar arriba, placa de nombre y fichas debajo, y sus dos cartas boca
//     abajo asomando por detrás. En el showdown las cartas pasan delante, crecen y
//     se voltean, y el avatar se encoge a la esquina de la placa.
//   - tú (esPropio): avatar y placa en horizontal, abajo a la izquierda. Tus cartas
//     NO van aquí: son grandes y están en el centro (ver Mesa.qml).
//
// Todo se mide en "u" (unidad que da Mesa.qml), no en Tema.escala: la mesa tiene
// que caber entera en cualquier proporción de pantalla.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: asiento
    property real u: Tema.escala
    property string saldo
    property string nombre
    property int partidasGanadas: 0
    property int accountId: 0
    // Loadout del jugador (viene en GAME_STATE; "" = nada en ese hueco).
    property bool tieneMarcoBasico: false
    property string textura: ""
    property string efecto: ""
    property string decoracionLateral1: ""
    property string decoracionLateral2: ""
    property string decoracionSuperior: ""
    property string acabadoLateral1: ""
    property string acabadoLateral2: ""
    property string acabadoSuperior: ""
    // Turno: lo sabe cualquiera, el servidor difunde el plazo real.
    property bool activo: false
    property real fraccionTiempo: 1.0
    property bool retirado: false
    // Independientes a propósito: en un mano a mano el dealer también es la ciega.
    property bool esDealer: false
    property bool esSb: false
    property bool esBb: false
    property string reversoActivo: ""
    property bool esPropio: false
    /// Asiento pegado al borde derecho: sus cartas asoman hacia dentro de la mesa.
    property bool espejo: false
    /// Primera línea de TU placa ("Te toca, 18 s", "Juega Vera"...).
    property string estado: ""
    // Cuántas cartas boca abajo se ven (0-2): Mesa.qml las destapa según aterrizan.
    property int cartasVisibles: 2
    // Showdown: null, o {cartas, combo, ganador, revelada}. Primero se preparan todos
    // a la vez y luego se revelan de uno en uno (lo lleva Mesa.qml).
    property var muestra: null
    property bool allIn: false
    /// Aura de temporada (si la lleva puesta): "" | "lidera" | "gana".
    property string aura: ""
    property bool eliminado: false
    property bool animando: false
    property real velocidad: 1.0
    property var resaltadas: []

    readonly property bool modoMuestra: !esPropio && muestra !== null && muestra !== undefined
    readonly property bool reveladaMuestra: modoMuestra && muestra.revelada === true
    readonly property bool ganador: muestra !== null && muestra !== undefined && muestra.ganador === true
    readonly property bool apagado: (retirado && !modoMuestra) || eliminado
    function _ms(base) { return base / Math.max(0.05, velocidad); }

    width: (esPropio ? 178 : 104) * u
    height: (esPropio ? 58 : 88) * u

    // ── Puntos que usa Mesa.qml para las animaciones ─────────────────────
    function centroAvatar(destino) {
        return bloqueAvatar.mapToItem(destino, bloqueAvatar.width / 2, bloqueAvatar.height / 2);
    }
    function centroMarcador(tipo, destino) {
        var m = tipo === "D" ? huecoDealer : huecoCiega;
        return m.mapToItem(destino, m.width / 2, m.height / 2);
    }
    function centroMiniCarta(i, destino) {
        return abanico.mapToItem(destino, abanico.xDe(i) + abanico.ancho / 2, abanico.alto / 2);
    }
    readonly property real anchoMiniCarta: abanico.ancho
    readonly property real altoMiniCarta: abanico.alto
    readonly property real giroMiniCarta: abanico.paso

    // ── Cartas del rival ─────────────────────────────────────────────────
    Item {
        id: abanico
        visible: !asiento.esPropio && (asiento.modoMuestra || (!asiento.retirado && !asiento.eliminado))
        z: asiento.modoMuestra ? 4 : 0
        property real ancho: (asiento.modoMuestra ? 41 : 25) * asiento.u
        property real alto: (asiento.modoMuestra ? 57 : 34) * asiento.u
        property real paso: asiento.modoMuestra ? 0 : 20
        property real solape: (asiento.modoMuestra ? 44 : 10) * asiento.u
        Behavior on ancho { NumberAnimation { duration: asiento._ms(420); easing.type: Easing.InOutCubic } }
        Behavior on alto { NumberAnimation { duration: asiento._ms(420); easing.type: Easing.InOutCubic } }
        Behavior on paso { NumberAnimation { duration: asiento._ms(420) } }
        Behavior on solape { NumberAnimation { duration: asiento._ms(420); easing.type: Easing.InOutCubic } }
        Behavior on x { NumberAnimation { duration: asiento._ms(420); easing.type: Easing.InOutCubic } }
        Behavior on y { NumberAnimation { duration: asiento._ms(420); easing.type: Easing.InOutCubic } }
        width: ancho + solape
        height: alto
        x: asiento.modoMuestra ? asiento.width / 2 - 42.5 * asiento.u : asiento.espejo ? asiento.width - 71 * asiento.u - width : 71 * asiento.u
        y: (asiento.modoMuestra ? -9 : 5) * asiento.u
        function xDe(i) { return i * solape; }

        Repeater {
            model: 2
            delegate: Carta {
                id: cartaAbanico
                required property int index
                property string mostrado: ""
                readonly property string objetivo: asiento.reveladaMuestra ? (asiento.muestra.cartas[index] || "") : ""
                // Los valores iniciales de los bindings también disparan
                // onObjetivoChanged: sin "listo", un asiento que nace con la mano ya
                // enseñada la volteaba otra vez.
                property bool listo: false
                Component.onCompleted: { mostrado = objetivo; listo = true; }
                onObjetivoChanged: {
                    if (!listo) return;
                    if (objetivo !== "" && objetivo === mostrado) return;
                    if (objetivo !== "") volteoMuestra.restart();
                    else { volteoMuestra.stop(); giroMuestra.angle = 0; mostrado = ""; }
                }
                codigo: mostrado
                readonly property bool resaltada: asiento.modoMuestra && asiento.resaltadas.indexOf(mostrado) >= 0
                apagada: asiento.reveladaMuestra && asiento.resaltadas.length > 0 && !resaltada && mostrado !== ""
                width: abanico.ancho
                height: abanico.alto
                reversoSkin: asiento.reversoActivo
                visible: index < asiento.cartasVisibles
                transformOrigin: Item.Bottom
                rotation: (asiento.modoMuestra ? 0 : asiento.espejo ? -8 : 8) + (index - 0.5) * abanico.paso
                x: abanico.xDe(index)
                z: resaltada ? 2 + index : index
                transform: Rotation {
                    id: giroMuestra
                    origin.x: cartaAbanico.width / 2
                    origin.y: cartaAbanico.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: 0
                }
                SequentialAnimation {
                    id: volteoMuestra
                    PauseAnimation { duration: asiento._ms(cartaAbanico.index * 140) }
                    NumberAnimation { target: giroMuestra; property: "angle"; to: 90; duration: asiento._ms(130); easing.type: Easing.InQuad }
                    ScriptAction { script: cartaAbanico.mostrado = cartaAbanico.objetivo }
                    NumberAnimation { target: giroMuestra; property: "angle"; to: 0; duration: asiento._ms(130); easing.type: Easing.OutQuad }
                }
                BrilloCarta {
                    anchors.fill: parent
                    radio: cartaAbanico.radius
                    escalaHalo: 0.55
                    filo: 2
                    animando: asiento.animando
                    velocidad: asiento.velocidad
                    visible: cartaAbanico.resaltada
                }
            }
        }
    }

    // ── Avatar ───────────────────────────────────────────────────────────
    Item {
        id: bloqueAvatar
        readonly property real lado: (asiento.esPropio ? 50 : 46) * asiento.u
        width: lado
        height: lado
        z: encogido ? 5 : 2
        opacity: asiento.apagado ? 0.5 : 1
        Behavior on opacity { NumberAnimation { duration: 250 } }
        // En el showdown, encogido, a caballo de la esquina de la placa: solo hace
        // falta para saber de quién son las cartas.
        readonly property bool encogido: asiento.modoMuestra
        // Solo se anima este factor (0 = normal, 1 = showdown). Animando la x y la y, el
        // avatar se deslizaba también al entrar en la mesa, mientras se colocaba todo.
        property real paso: encogido ? 1 : 0
        Behavior on paso { NumberAnimation { duration: asiento._ms(420); easing.type: Easing.InOutCubic } }
        readonly property real _x0: (asiento.width - lado) / 2
        readonly property real _y0: 4 * asiento.u
        x: asiento.esPropio ? 0 : _x0 + (placa.x - lado * 0.62 - _x0) * paso
        y: asiento.esPropio ? (asiento.height - lado) / 2 : _y0 + (placa.y - lado * 0.10 - _y0) * paso
        scale: 1 - 0.48 * paso

        // Resplandor de turno: tres anillos que respiran detrás del avatar.
        Item {
            anchors.fill: parent
            z: -1
            opacity: asiento.activo ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Repeater {
                model: [{ g: 15, a: 0.10 }, { g: 10, a: 0.18 }, { g: 6, a: 0.32 }]
                delegate: Rectangle {
                    required property var modelData
                    anchors.centerIn: parent
                    width: bloqueAvatar.lado * 1.18 + 2 * modelData.g * asiento.u
                    height: width
                    radius: width / 2
                    color: Tema.conAlfa(Qt.lighter(Tema.colorAccent, 1.2), modelData.a)
                }
            }
        }
        Avatar {
            anchors.centerIn: parent
            letra: asiento.nombre.charAt(0)
            tamano: bloqueAvatar.lado
            accountId: asiento.accountId
            marco: Tema.marcoPorPartidasGanadas(asiento.partidasGanadas, asiento.tieneMarcoBasico)
            textura: asiento.textura
            efecto: asiento.efecto
            decoracionLateral1: asiento.decoracionLateral1
            decoracionLateral2: asiento.decoracionLateral2
            decoracionSuperior: asiento.decoracionSuperior
            acabadoLateral1: asiento.acabadoLateral1
            acabadoLateral2: asiento.acabadoLateral2
            acabadoSuperior: asiento.acabadoSuperior
            aura: asiento.apagado ? "" : asiento.aura
            colorBorde: asiento.activo ? Tema.colorAccent : Tema.colorBorde
        }
        // Tiempo que le queda (por encima del marco y las decoraciones).
        Canvas {
            id: anillo
            anchors.centerIn: parent
            width: parent.width + 18 * asiento.u
            height: width
            visible: asiento.activo
            z: 20
            property real fraccion: asiento.fraccionTiempo
            onFraccionChanged: if (visible) requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var c = width / 2, r = c - 3.4 * asiento.u;
                ctx.lineCap = "round";
                ctx.lineWidth = 3.6 * asiento.u;
                ctx.strokeStyle = Qt.rgba(0, 0, 0, 0.45);
                ctx.beginPath(); ctx.arc(c, c, r, 0, 2 * Math.PI); ctx.stroke();
                ctx.lineWidth = 2.6 * asiento.u;
                ctx.strokeStyle = fraccion < 0.2 ? "#F0654F" : Qt.lighter(Tema.colorAccent, 1.25);
                ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + Math.max(0.001, fraccion) * 2 * Math.PI); ctx.stroke();
            }
        }
        // All-in: aro que late hasta el fin de la mano.
        Rectangle {
            visible: asiento.allIn
            anchors.centerIn: parent
            width: parent.width * 1.18 + 8 * asiento.u
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 3 * asiento.u
            border.color: Tema.colorPeligro
            z: 5
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: asiento.allIn && asiento.animando
                NumberAnimation { to: 0.35; duration: asiento._ms(650); easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: asiento._ms(650); easing.type: Easing.InOutSine }
            }
        }
        // Eliminado.
        Rectangle {
            visible: opacity > 0
            opacity: asiento.eliminado ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 450 } }
            anchors.centerIn: parent
            width: parent.width
            height: width
            radius: width / 2
            color: Qt.rgba(0, 0, 0, 0.62)
            z: 6
            scale: asiento.eliminado ? 1 : 1.25
            Behavior on scale { NumberAnimation { duration: 450; easing.type: Easing.OutBounce } }
            IconoLinea {
                anchors.centerIn: parent
                width: parent.width * 0.52
                height: width
                nombre: "cerrar"
                color: Qt.rgba(1, 1, 1, 0.8)
            }
        }
    }

    // ── Botón de dealer y ciega ──────────────────────────────────────────
    // Abajo a la izquierda del avatar: a la derecha están las cartas y arriba la corona.
    Item {
        id: huecoDealer
        z: 7
        width: 20 * asiento.u
        height: width
        x: asiento.esPropio ? -9 * asiento.u : asiento.espejo ? asiento.width - 20 * asiento.u - width : 20 * asiento.u
        y: (asiento.esPropio ? 36 : 29) * asiento.u
        visible: opacity > 0
        opacity: asiento.esDealer && !asiento.modoMuestra ? 1 : 0
        MarcadorMesa { anchors.centerIn: parent; tipo: "D"; u: asiento.u }
    }
    Item {
        id: huecoCiega
        z: 7
        width: 24 * asiento.u
        height: 17 * asiento.u
        // Junto al dealer si coinciden (mano a mano); si no, en su sitio.
        x: huecoDealer.x + (asiento.espejo ? (asiento.esDealer ? huecoDealer.width + 1 * asiento.u : 0) : asiento.esDealer ? -width - 1 * asiento.u : -4 * asiento.u)
        y: huecoDealer.y + 2 * asiento.u
        visible: opacity > 0
        opacity: (asiento.esSb || asiento.esBb) && !asiento.modoMuestra ? 1 : 0
        MarcadorMesa { anchors.centerIn: parent; tipo: asiento.esBb ? "BB" : "SB"; u: asiento.u }
    }

    // ── Placa ────────────────────────────────────────────────────────────
    Superficie {
        id: placa
        z: 3
        readonly property real maximo: (asiento.esPropio ? 116 : 104) * asiento.u
        width: asiento.esPropio ? maximo
               : Math.min(maximo, Math.max(74 * asiento.u, Math.max(textoNombre.implicitWidth, filaSaldo.width) + 18 * asiento.u))
        height: (asiento.esPropio ? 50 : 38) * asiento.u
        x: asiento.esPropio ? 62 * asiento.u : (asiento.width - width) / 2
        y: asiento.esPropio ? (asiento.height - height) / 2 : 48 * asiento.u
        radio: 9 * asiento.u
        separacion: 2 * asiento.u
        fuerzaHilo: asiento.activo || asiento.ganador ? 1.0 : 0.42
        opacity: asiento.apagado && !asiento.esPropio ? 0.62 : 1
        Behavior on opacity { NumberAnimation { duration: 250 } }
        Behavior on width { enabled: asiento.animando; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -0.5 * asiento.u
            x: asiento.esPropio ? 11 * asiento.u : 5 * asiento.u
            width: parent.width - 2 * x
            spacing: (asiento.esPropio ? 0 : -1.5) * asiento.u
            Text {
                id: textoNombre
                width: parent.width
                horizontalAlignment: asiento.esPropio ? Text.AlignLeft : Text.AlignHCenter
                elide: Text.ElideRight
                text: asiento.esPropio ? asiento.estado : asiento.nombre
                color: asiento.esPropio && asiento.activo ? Tema.colorOroTexto : Tema.colorTexto
                font.pixelSize: (asiento.esPropio ? 12.5 : 13.5) * asiento.u
                // Tu estado lleva los segundos al final: se encoge antes que cortarlos.
                fontSizeMode: asiento.esPropio ? Text.HorizontalFit : Text.FixedSize
                minimumPixelSize: Math.max(1, 9 * asiento.u)
                font.family: Tema.fuenteElegante
                font.bold: asiento.esPropio
            }
            Row {
                id: filaSaldo
                x: asiento.esPropio ? 0 : (parent.width - width) / 2
                spacing: 4 * asiento.u
                Text {
                    id: textoSaldo
                    anchors.verticalCenter: parent.verticalCenter
                    // El saldo corre hasta el valor nuevo (al apostar y al cobrar).
                    property real mostrado: parseInt(asiento.saldo) || 0
                    property bool listo: false
                    Component.onCompleted: listo = true
                    Behavior on mostrado { enabled: textoSaldo.listo; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                    readonly property bool enPalabras: !asiento.esPropio && (asiento.modoMuestra ? asiento.muestra.combo !== "" : asiento.apagado)
                    width: Math.min(implicitWidth, placa.maximo - 14 * asiento.u - (iconoSaldo.visible ? iconoSaldo.width + 4 * asiento.u : 0))
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 7 * asiento.u
                    text: !enPalabras ? Idioma.num(mostrado)
                          : asiento.modoMuestra ? asiento.muestra.combo
                          : asiento.eliminado ? Idioma.t("mesa_eliminado") : Idioma.t("mesa_retirado")
                    color: Tema.colorOroTexto
                    font.bold: true
                    font.pixelSize: (asiento.esPropio ? 22 : 13.5) * asiento.u
                    font.family: Tema.fuenteElegante
                }
                IconoFicha {
                    id: iconoSaldo
                    visible: !textoSaldo.enPalabras
                    width: textoSaldo.font.pixelSize * 0.82
                    height: width
                    anchors.verticalCenter: parent.verticalCenter
                    colorFicha: Tema.colorOroTexto
                }
            }
        }
    }
}
