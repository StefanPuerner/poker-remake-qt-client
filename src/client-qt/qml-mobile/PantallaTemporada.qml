// PantallaTemporada.qml (móvil) — la vitrina de la temporada: a la izquierda el premio elegido,
// en grande y puesto; a la derecha todos los premios, según cómo se consiguen (podio, escalera
// y tienda), y arriba lo que hace falta para el podio. Aquí ni se juega ni se compra: cada
// premio lleva a la pantalla donde se consigue.
//
// Con una temporada ya cerrada (las flechas, o sola la primera vez tras el cierre) enseña el
// final: tu puesto, lo que te llevaste y quién quedó en el podio. No conoce la red.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: vitrina
    property var temporada: ({})        ///< redcliente.temporada
    property real ahora: 0
    property bool conCuenta: false
    property var catalogo: []           ///< la tienda, para precios y lo que ya es tuyo
    property var retos: []              ///< Main.retosTemporada
    property string nombreJugador: ""
    property int accountId: 0
    property string marco: ""
    property var loadout: ({})
    property int treboles: -1

    signal vista(int id)
    signal ponerseTodo(string tema, int puesto)
    signal seccion(string nombre, int pestana)
    signal atras()
    signal abrirAjustes()

    readonly property var cerradas: temporada.cerradas || []
    /// -1 = la que está en curso; si no, posición en "cerradas" (0 = la última).
    property int indice: -1
    readonly property var cerrada: indice >= 0 && indice < cerradas.length ? cerradas[indice] : null
    readonly property string tema: cerrada ? cerrada.tema : temporada.tema || "origen"
    readonly property var aspecto: Temporadas.datos(tema)
    readonly property bool conCatalogo: cerrada === null && Temporadas.decoraciones[tema] !== undefined
    readonly property real k: Tema.escala

    function verActual() { indice = -1; elegida = 0; puesto = 1; }
    function verCerrada(id) {
        for (var i = 0; i < cerradas.length; i++) if (cerradas[i].id === id) indice = i;
        vitrina.vista(id);
    }

    // ── Los premios ──────────────────────────────────────────────────────
    property int elegida: 0
    property int puesto: 1
    function enCatalogo(codigo) {
        for (var i = 0; i < catalogo.length; i++) if (catalogo[i].codigo === codigo) return catalogo[i];
        return null;
    }
    readonly property var piezas: {
        var base = "t_" + tema + "_", lista = [];
        var mia = function(codigo) { var o = enCatalogo(codigo); return o !== null && o.poseido === 1; };
        var podio = function(codigo, nombre) { lista.push({ grupo: "podio", codigo: codigo, nombre: nombre, hecho: mia(codigo), estado: "" }); };
        podio(base + "marco_" + puesto, Idioma.t("premio_marco"));
        podio(base + "titulo_" + puesto, Idioma.t("premio_titulo"));
        podio(base + "campeon_" + puesto, Idioma.t("premio_mesa"));
        podio(base + "aura", Idioma.t("premio_aura"));
        lista[3].estado = Idioma.t("premio_solo_primero");
        lista[3].fuera = puesto !== 1;   // con ese puesto no se gana: apagado y sin marcar
        if (!conCatalogo) return lista;
        for (var i = 0; i < retos.length; i++) {
            var r = retos[i];
            lista.push({ grupo: "escalera", codigo: r.premio || "treboles", hecho: r.completado,
                         nombre: r.premio ? Temporadas.nombreObjeto(r.premio) : Idioma.tf("premio_treboles", [r.treboles]),
                         estado: Idioma.tf("premio_reto", [i + 1]) });
        }
        var venta = Temporadas.decoraciones[tema].slice(0, 4).concat([base + "pano", base + "allin"]);
        for (var j = 0; j < venta.length; j++) {
            var o = enCatalogo(venta[j]);
            lista.push({ grupo: "tienda", codigo: venta[j], nombre: Temporadas.nombreObjeto(venta[j]), hecho: mia(venta[j]),
                         estado: "", precio: o ? o.precioTreboles : 0, categoria: o ? o.categoria : "" });
        }
        return lista;
    }
    readonly property var pieza: piezas[Math.min(elegida, piezas.length - 1)]
    readonly property var leida: Temporadas.leer(pieza.codigo)
    readonly property string tipo: leida ? leida.pieza : "treboles"
    readonly property bool esMesa: ["campeon", "pano", "borde", "allin", "reverso"].indexOf(tipo) >= 0
    // Manda el puesto: si lo elegido ya no se gana con él, se vuelve al marco.
    onPuestoChanged: if (puesto !== 1 && tipo === "aura") elegida = 0
    onTemaChanged: elegida = 0

    component Texto: Text {
        property real tam: 15
        color: Tema.colorTexto
        font.pixelSize: tam * vitrina.k
        font.family: Tema.fuenteElegante
    }

    // ── Tu mesa, con la temporada puesta ─────────────────────────────────
    Tapete {
        id: mesa
        anchors.fill: parent
        readonly property string base: "t_" + vitrina.tema + "_"
        /// La mesa de campeón lleva la palabra debajo del laurel: hay que dejarle sitio.
        readonly property bool conRotulo: preset.indexOf("_campeon_") > 0
        preset: vitrina.cerrada ? (vitrina.cerrada.puesto >= 1 && vitrina.cerrada.puesto <= 3 ? base + "campeon_" + vitrina.cerrada.puesto
                                                                                              : vitrina.tema === "origen" ? "" : base + "pano")
              : vitrina.tipo === "campeon" ? vitrina.pieza.codigo
              : vitrina.tema === "origen" ? base + "campeon_" + vitrina.puesto : base + "pano"
        bordePreset: vitrina.tema === "origen" ? "" : base + "borde"
        animado: vitrina.visible
        elipse: true
        centro: Qt.point(escena.width * 0.30, height * 0.5)
        radios: Qt.size(escena.width * 0.64, height * 0.62)
        centroEmblema: Qt.point(escena.width * 0.5, escena.y + muestra.height * (conRotulo ? 0.44 : 0.5))
        altoEmblema: Math.min(escena.width * 0.62, muestra.height * (conRotulo ? 0.74 : 0.9))
        EfectoAllIn {
            id: efecto
            anchors.fill: parent
            elipse: true
            centro: mesa.centro
            radios: mesa.radios
            Timer {
                interval: 3200
                running: vitrina.visible && vitrina.cerrada === null && vitrina.tipo === "allin"
                repeat: true
                triggeredOnStart: true
                onTriggered: efecto.disparar(vitrina.tema, escena.width * 0.32, efecto.height * 0.94, "allin")
            }
        }
    }

    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * vitrina.k
        colorHilo: vitrina.aspecto.color
        textoCentro: Temporadas.nombre(vitrina.tema) + "  ·  " + (vitrina.cerrada ? Idioma.t("temporada_terminada")
                                                                : Temporadas.queda(vitrina.temporada.termina || 0, vitrina.ahora))
        treboles: vitrina.treboles
        onAtras: vitrina.atras()
        onAbrirAjustes: vitrina.abrirAjustes()
        BotonIcono {
            visible: vitrina.cerradas.length > 0
            width: 42 * vitrina.k
            icono: "atras"
            descripcion: Idioma.t("temporada_anterior")
            enabled: vitrina.indice < vitrina.cerradas.length - 1
            opacity: enabled ? 1 : 0.35
            onClicked: vitrina.indice++
        }
        BotonIcono {
            visible: vitrina.cerradas.length > 0
            width: 42 * vitrina.k
            icono: "atras"
            rotation: 180
            descripcion: Idioma.t("temporada_siguiente")
            enabled: vitrina.indice >= 0
            opacity: enabled ? 1 : 0.35
            onClicked: vitrina.indice--
        }
        BotonContorno {
            visible: vitrina.cerrada === null
            implicitHeight: 40 * vitrina.k
            sinSombra: true
            text: Idioma.t("temporada_como_se_gana")
            onClicked: reglas.open()
        }
    }

    // ── Izquierda: el elegido, en grande ─────────────────────────────────
    Item {
        id: escena
        anchors.left: parent.left
        anchors.top: barra.bottom
        anchors.bottom: parent.bottom
        width: Math.min(vitrina.width * 0.42, 620 * vitrina.k)

        Item {
            id: muestra
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.bottom: placa.top
            width: parent.width - 30 * vitrina.k
            readonly property real lado: Math.min(width * 0.62, height * (mesa.conRotulo ? 0.70 : 0.86), 280 * vitrina.k)
            NumberAnimation { id: salto; target: muestra; property: "scale"; from: 0.94; to: 1; duration: 240; easing.type: Easing.OutBack }
            Connections { target: vitrina; function onPiezaChanged() { salto.restart(); } }
            Row {
                visible: vitrina.cerrada === null && vitrina.esMesa && vitrina.tipo !== "campeon"
                anchors.centerIn: parent
                spacing: 14 * vitrina.k
                Carta {
                    width: muestra.lado * 0.46
                    height: width * 1.4
                    rotation: -5
                    reversoSkin: vitrina.tipo === "reverso" ? vitrina.pieza.codigo : vitrina.loadout.reversoCarta || ""
                }
                Carta {
                    width: muestra.lado * 0.46
                    height: width * 1.4
                    rotation: 3
                    codigo: "AS"
                }
            }
            Avatar {
                readonly property int suPuesto: vitrina.cerrada ? vitrina.cerrada.puesto : 0
                readonly property bool enPodio: suPuesto >= 1 && suPuesto <= 3
                readonly property bool enDeco: vitrina.cerrada === null && vitrina.tipo === "decoracion"
                /// Las dos últimas del tema son una mano entera: van encima del marco.
                readonly property bool arriba: enDeco && Temporadas.decoraciones[vitrina.tema].indexOf(vitrina.pieza.codigo) >= 4
                visible: vitrina.cerrada !== null || !vitrina.esMesa && vitrina.tipo !== "treboles"
                anchors.centerIn: parent
                anchors.verticalCenterOffset: arriba ? tamano * 0.2 : mesa.conRotulo ? -muestra.height * 0.06 : 0
                tamano: muestra.lado * (vitrina.tipo === "aura" && vitrina.cerrada === null ? 0.52 : enDeco ? 0.6 : 0.66)
                letra: (vitrina.nombreJugador || "?").charAt(0).toUpperCase()
                accountId: vitrina.accountId
                marco: vitrina.marco === "" ? "hierro" : vitrina.marco
                textura: vitrina.cerrada !== null ? (enPodio ? "t_" + vitrina.tema + "_marco_" + suPuesto : vitrina.loadout.textura || "")
                       : vitrina.tipo === "marco" ? vitrina.pieza.codigo : enDeco ? "" : vitrina.loadout.textura || ""
                efecto: "t_" + vitrina.tema + "_aura"
                aura: (vitrina.cerrada === null ? vitrina.tipo === "aura" : suPuesto === 1) ? "gana" : ""
                decoracionLateral1: enDeco && !arriba ? vitrina.pieza.codigo : ""
                decoracionLateral2: decoracionLateral1
                decoracionSuperior: arriba ? vitrina.pieza.codigo : ""
            }
            PiezaTemporada {
                visible: vitrina.cerrada === null && vitrina.tipo === "treboles"
                anchors.centerIn: parent
                width: muestra.lado * 0.7
                codigo: "treboles"
            }
        }

        Superficie {
            id: placa
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14 * vitrina.k
            width: escena.width - 44 * vitrina.k
            height: rotulos.height + 18 * vitrina.k
            tipo: "panel"
            radio: 12 * vitrina.k
            colorHilo: vitrina.aspecto.color
            fuerzaHilo: 0.6
            Column {
                id: rotulos
                anchors.centerIn: parent
                width: parent.width - 26 * vitrina.k
                spacing: 3 * vitrina.k
                TituloTemporada {
                    readonly property int suPuesto: vitrina.cerrada ? vitrina.cerrada.puesto : vitrina.puesto
                    visible: vitrina.cerrada ? suPuesto >= 1 && suPuesto <= 3 : vitrina.tipo === "titulo"
                    width: parent.width
                    height: 42 * vitrina.k
                    tema: vitrina.tema
                    puesto: Math.max(1, suPuesto)
                }
                Texto {
                    visible: vitrina.cerrada !== null || vitrina.tipo !== "titulo"
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    tam: 21
                    font.bold: true
                    text: vitrina.cerrada ? vitrina.nombreJugador
                        : vitrina.leida ? Temporadas.nombreObjeto(vitrina.pieza.codigo) : vitrina.pieza.nombre
                }
                Texto {
                    visible: vitrina.cerrada === null
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    tam: 14
                    color: Tema.colorTextoTenue
                    text: vitrina.pieza.grupo === "podio" ? Idioma.tf("premio_como_podio_" + vitrina.puesto, [])
                        : vitrina.pieza.grupo === "escalera" ? Idioma.tf("premio_como_escalera", [vitrina.elegida - 3])
                        : Idioma.tf("premio_como_tienda", [vitrina.pieza.precio])
                }
                // Podio: con qué puesto se ve. Escalera y tienda: adónde ir.
                Row {
                    visible: vitrina.cerrada === null && vitrina.pieza.grupo === "podio"
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6 * vitrina.k
                    Repeater {
                        model: 3
                        delegate: Item {
                            id: medalla
                            required property int index
                            readonly property bool puesta: vitrina.puesto === index + 1
                            width: 50 * vitrina.k
                            height: 46 * vitrina.k
                            opacity: puesta ? 1 : 0.55
                            scale: zonaMedalla.pressed ? 0.92 : puesta ? 1.08 : 0.9
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                            Accessible.role: Accessible.Button
                            Accessible.name: Idioma.tf("temporada_ordinal", [index + 1])
                            Image {
                                anchors.centerIn: parent
                                width: 58 * vitrina.k
                                height: width
                                mipmap: true
                                source: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/piezas/placa_" + vitrina.tema + "_" + (medalla.index + 1) + ".png"
                            }
                            MouseArea {
                                id: zonaMedalla
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: vitrina.puesto = medalla.index + 1
                            }
                        }
                    }
                }
                Item {
                    visible: botonIr.visible
                    width: parent.width
                    height: botonIr.height + 5 * vitrina.k
                    BotonContorno {
                        id: botonIr
                        visible: vitrina.cerrada === null && vitrina.pieza.grupo !== "podio" && vitrina.conCuenta
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, 230 * vitrina.k)
                        implicitHeight: 42 * vitrina.k
                        text: Idioma.t(vitrina.pieza.grupo === "escalera" ? "premio_ir_retos" : "premio_ir_tienda")
                        // Marco y adornos son la primera pestaña de la tienda; el resto, la de la mesa.
                        onClicked: vitrina.pieza.grupo === "escalera" ? vitrina.seccion("Torneos", 0)
                                                                      : vitrina.seccion("Tienda", vitrina.esMesa ? 1 : 0)
                    }
                }
            }
        }
    }

    // ── Derecha, en curso: condiciones y premios ─────────────────────────
    component Condicion: Item {
        id: cond
        property bool cumplida: false
        property string valor: ""
        property string rotulo: ""
        width: (parent ? parent.width : 300) / 3
        height: 50 * vitrina.k
        Rectangle {
            id: marca
            anchors.verticalCenter: parent.verticalCenter
            width: 28 * vitrina.k
            height: width
            radius: width / 2
            color: cond.cumplida ? vitrina.aspecto.color : "transparent"
            border.width: 1.6 * vitrina.k
            border.color: cond.cumplida ? vitrina.aspecto.color : Tema.colorTextoMuyTenue
            IconoLinea {
                visible: cond.cumplida
                anchors.centerIn: parent
                width: parent.width * 0.7
                height: width
                nombre: "hecho"
                color: "#101418"
            }
        }
        Column {
            anchors.left: marca.right
            anchors.leftMargin: 9 * vitrina.k
            anchors.right: parent.right
            anchors.rightMargin: 4 * vitrina.k
            anchors.verticalCenter: parent.verticalCenter
            Texto { width: parent.width; elide: Text.ElideRight; text: cond.valor; tam: 19; font.bold: true; color: cond.cumplida ? Tema.colorTexto : Tema.colorOroTexto }
            Texto { width: parent.width; elide: Text.ElideRight; text: cond.rotulo; tam: 13; color: Tema.colorTextoTenue; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 10 * vitrina.k }
        }
    }
    component Grupo: Column {
        id: grupo
        property string clave: ""
        property string titulo: ""
        property string nota: ""
        width: parent ? parent.width : 0
        spacing: 7 * vitrina.k
        Item {
            width: parent.width
            height: rotuloGrupo.height
            Texto { id: rotuloGrupo; text: grupo.titulo; tam: 18; font.bold: true; color: Tema.colorOroTexto }
            Texto {
                anchors.left: rotuloGrupo.right
                anchors.leftMargin: 10 * vitrina.k
                anchors.right: parent.right
                anchors.baseline: rotuloGrupo.baseline
                elide: Text.ElideRight
                text: grupo.nota
                tam: 13.5
                color: Tema.colorTextoTenue
            }
        }
        Grid {
            id: nichos
            width: parent.width
            // El podio son cuatro y se ven mejor en una fila entera.
            columns: grupo.clave === "podio" ? 4 : Math.max(3, Math.min(6, Math.floor(width / (104 * vitrina.k))))
            spacing: 7 * vitrina.k
            Repeater {
                model: vitrina.piezas.length
                delegate: MarcoHueco {
                    id: nicho
                    required property int index
                    readonly property var datos: vitrina.piezas[Math.min(index, vitrina.piezas.length - 1)]
                    readonly property bool puesta: vitrina.elegida === index
                    readonly property bool fuera: datos.fuera === true
                    opacity: fuera ? 0.32 : 1
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                    visible: datos.grupo === grupo.clave
                    width: (nichos.width - (nichos.columns - 1) * nichos.spacing) / nichos.columns
                    height: 112 * vitrina.k
                    radius: 11 * vitrina.k
                    activo: puesta
                    scale: zona.pressed ? 0.96 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                    Accessible.role: Accessible.Button
                    Accessible.name: datos.nombre
                    // Foco desde arriba, como en una vitrina.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: parent.radius - 2
                        opacity: nicho.puesta ? 0.42 : zona.containsMouse ? 0.3 : 0.18
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                        gradient: Gradient {
                            GradientStop { position: 0; color: vitrina.aspecto.color }
                            GradientStop { position: 0.8; color: "transparent" }
                        }
                    }
                    PiezaTemporada {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 8 * vitrina.k
                        width: parent.width - 14 * vitrina.k
                        height: 62 * vitrina.k
                        codigo: nicho.datos.codigo
                        letra: (vitrina.nombreJugador || "?").charAt(0).toUpperCase()
                        marco: vitrina.marco
                    }
                    Texto {
                        id: nombreNicho
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 72 * vitrina.k
                        width: parent.width - 10 * vitrina.k
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 10.5 * vitrina.k
                        text: nicho.datos.nombre
                        tam: 14
                        font.bold: true
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: nombreNicho.bottom
                        spacing: 4 * vitrina.k
                        Texto {
                            text: nicho.datos.hecho ? Idioma.t("tienda_tuyo") : nicho.datos.grupo === "tienda" ? Idioma.num(nicho.datos.precio) : nicho.datos.estado
                            tam: 12.5
                            color: nicho.datos.hecho ? Qt.lighter(vitrina.aspecto.color, 1.15) : Tema.colorTextoTenue
                        }
                        IconoTrebol {
                            visible: nicho.datos.grupo === "tienda" && !nicho.datos.hecho
                            anchors.verticalCenter: parent.verticalCenter
                            width: 11 * vitrina.k
                            height: width
                            colorTrebol: Tema.colorOroTexto
                        }
                    }
                    MouseArea {
                        id: zona
                        anchors.fill: parent
                        enabled: !nicho.fuera
                        hoverEnabled: Tema.conRaton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: vitrina.elegida = nicho.index
                    }
                }
            }
        }
    }
    Superficie {
        id: panel
        visible: vitrina.cerrada === null
        anchors.left: escena.right
        anchors.right: parent.right
        anchors.top: barra.bottom
        anchors.bottom: parent.bottom
        anchors.margins: 12 * vitrina.k
        anchors.topMargin: 10 * vitrina.k
        anchors.leftMargin: 0
        tipo: "panel"
        radio: 14 * vitrina.k
        Flickable {
            id: derecha
            anchors.fill: parent
            anchors.margins: 14 * vitrina.k
            anchors.topMargin: 6 * vitrina.k
            anchors.bottomMargin: 6 * vitrina.k
            contentHeight: columna.height + 14 * vitrina.k
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: IndicadorFino {}
            Column {
                id: columna
                y: 7 * vitrina.k
                width: derecha.width - 4 * vitrina.k
                spacing: 13 * vitrina.k
                Column {
                    width: parent.width
                    spacing: 5 * vitrina.k
                    Texto { width: parent.width; wrapMode: Text.WordWrap; text: Idioma.t("temporada_para_el_podio"); tam: 18; font.bold: true }
                    Texto {
                        visible: !vitrina.conCuenta
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Idioma.t("temporada_sin_cuenta")
                        color: Tema.colorTextoTenue
                    }
                    Row {
                        width: parent.width
                        Condicion {
                            readonly property int hechas: vitrina.temporada.partidas || 0
                            readonly property int minimo: vitrina.temporada.min_partidas || 0
                            cumplida: hechas >= minimo
                            valor: Math.min(hechas, minimo) + " / " + minimo
                            rotulo: Idioma.t("temporada_partidas")
                        }
                        Condicion {
                            readonly property int minimo: vitrina.temporada.min_rivales || 0
                            visible: minimo > 0
                            cumplida: (vitrina.temporada.rivales || 0) >= minimo
                            valor: Math.min(vitrina.temporada.rivales || 0, minimo) + " / " + minimo
                            rotulo: Idioma.t("temporada_personas")
                        }
                        Condicion {
                            readonly property int suyo: vitrina.temporada.puesto || 0
                            cumplida: suyo >= 1 && suyo <= 3
                            valor: suyo > 0 ? Idioma.tf("temporada_ordinal", [suyo]) : "—"
                            rotulo: Idioma.t("temporada_entre_tres")
                        }
                    }
                }
                Grupo { clave: "podio"; titulo: Idioma.t("grupo_podio"); nota: Idioma.t("grupo_podio_nota") }
                Grupo { visible: vitrina.conCatalogo; clave: "escalera"; titulo: Idioma.t("tab_retos_escalera"); nota: Idioma.t("grupo_escalera_nota") }
                Grupo { visible: vitrina.conCatalogo; clave: "tienda"; titulo: Idioma.t("portada_tienda"); nota: Idioma.t("grupo_tienda_nota") }
                // La temporada 0 solo tiene podio: en el hueco, las reglas.
                Reglas { visible: !vitrina.conCatalogo; width: parent.width }
            }
        }
    }

    // ── Derecha, terminada: cómo quedó ───────────────────────────────────
    Superficie {
        visible: vitrina.cerrada !== null
        anchors.left: escena.right
        anchors.leftMargin: 6 * vitrina.k
        anchors.right: parent.right
        anchors.rightMargin: 14 * vitrina.k
        y: barra.y + barra.height + Math.max(10 * vitrina.k, (vitrina.height - barra.y - barra.height - height) / 2)
        height: Math.min(final_.height + 28 * vitrina.k, vitrina.height - barra.y - barra.height - 18 * vitrina.k)
        tipo: "panel"
        radio: 16 * vitrina.k
        colorHilo: vitrina.aspecto.color
        fuerzaHilo: 0.75
        Flickable {
            anchors.fill: parent
            anchors.margins: 14 * vitrina.k
            contentHeight: final_.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: final_
                readonly property var c: vitrina.cerrada || ({ puesto: 0, partidas: 0, elo: 0, jugadores: 0, treboles: 0, podio: [], tema: "origen" })
                readonly property bool podio: c.puesto >= 1 && c.puesto <= 3
                width: parent.width
                spacing: 8 * vitrina.k
                Column {
                    width: parent.width
                    Texto {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        tam: 24
                        font.bold: true
                        text: final_.podio ? Idioma.t("final_puesto_" + final_.c.puesto)
                            : final_.c.puesto > 3 ? Idioma.tf("final_puesto_n", [final_.c.puesto])
                            : Idioma.t(final_.c.partidas > 0 ? "final_sin_puesto" : "final_sin_jugar")
                    }
                    Texto {
                        visible: final_.c.partidas > 0
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: Tema.colorTextoTenue
                        text: Idioma.tf("final_detalle", [Idioma.num(final_.c.elo), final_.c.partidas, final_.c.jugadores])
                    }
                }
                // El podio de aquella temporada.
                MarcoHueco {
                    visible: final_.c.podio.length > 0
                    width: parent.width
                    height: filasPodio.height + 10 * vitrina.k
                    radius: 11 * vitrina.k
                    Column {
                        id: filasPodio
                        anchors.centerIn: parent
                        width: parent.width - 24 * vitrina.k
                        Repeater {
                            model: final_.c.podio
                            delegate: Item {
                                id: quien
                                required property var modelData
                                required property int index
                                width: filasPodio.width
                                height: 33 * vitrina.k
                                Image {
                                    id: placaPuesto
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 40 * vitrina.k
                                    height: width
                                    mipmap: true
                                    source: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/piezas/placa_" + vitrina.tema + "_" + (quien.index + 1) + ".png"
                                }
                                Texto {
                                    anchors.left: placaPuesto.right
                                    anchors.leftMargin: 6 * vitrina.k
                                    anchors.right: puntosPodio.left
                                    anchors.rightMargin: 8 * vitrina.k
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    text: quien.modelData.nombre
                                    tam: 18
                                    font.bold: true
                                    color: quien.modelData.nombre === vitrina.nombreJugador ? Tema.colorOroTexto : Tema.colorTexto
                                }
                                Texto {
                                    id: puntosPodio
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Idioma.tf("podio_stat_elo", [Idioma.num(quien.modelData.elo)])
                                    color: Tema.colorTextoTenue
                                }
                            }
                        }
                    }
                }
                Texto {
                    visible: final_.podio || final_.c.treboles > 0
                    width: parent.width
                    wrapMode: Text.WordWrap
                    tam: 16
                    text: final_.podio ? Idioma.t(final_.c.puesto === 1 ? "final_te_llevas_1" : "final_te_llevas")
                                       : Idioma.tf("final_participar", [final_.c.treboles])
                }
                Row {
                    width: parent.width
                    spacing: 10 * vitrina.k
                    BotonRelleno {
                        visible: final_.podio && vitrina.conCuenta
                        width: (final_.width - parent.spacing) * 0.55
                        implicitHeight: 44 * vitrina.k
                        tamanoTexto: 17 * vitrina.k
                        text: Idioma.t("final_ponermelo")
                        onClicked: { vitrina.ponerseTodo(final_.c.tema, final_.c.puesto); enabled = false; text = Idioma.t("tienda_puesto"); }
                    }
                    BotonContorno {
                        width: final_.podio && vitrina.conCuenta ? (final_.width - parent.spacing) * 0.45 : final_.width
                        implicitHeight: 44 * vitrina.k
                        text: Idioma.tf("final_ver_actual", [Temporadas.nombreCorto(vitrina.temporada.tema || "origen")])
                        onClicked: vitrina.verActual()
                    }
                }
            }
        }
    }

    // ── Cómo se gana ─────────────────────────────────────────────────────
    component Reglas: Column {
        id: listaReglas
        spacing: 9 * vitrina.k
        Repeater {
            model: {
                var partidas = vitrina.temporada.min_partidas || 0, rivales = vitrina.temporada.min_rivales || 0;
                return [["podio", rivales > 0 ? Idioma.tf("regla_podio", [partidas, rivales]) : Idioma.tf("regla_podio_origen", [partidas])],
                        ["oficial"], ["puntos"], ["repetir"], ["abandono"], ["empate"],
                        ["premios", Idioma.tf("regla_premios", [partidas])]];
            }
            delegate: Column {
                id: regla
                required property var modelData
                width: listaReglas.width
                Texto { width: parent.width; wrapMode: Text.WordWrap; tam: 16; font.bold: true; color: Tema.colorOroTexto; text: Idioma.t("regla_" + regla.modelData[0] + "_titulo") }
                Texto { width: parent.width; wrapMode: Text.WordWrap; color: Tema.colorTexto; text: regla.modelData[1] || Idioma.t("regla_" + regla.modelData[0]) }
            }
        }
    }
    PopupRoyal {
        id: reglas
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        width: Math.min(620 * vitrina.k, (parent ? parent.width : 620) - 32 * vitrina.k)
        height: Math.min(cuerpoReglas.height + cabeceraReglas.height + 12 * vitrina.k + 2 * padding, (parent ? parent.height : 400) - 24 * vitrina.k)
        padding: 20 * vitrina.k
        colorHilo: vitrina.aspecto.color
        contentItem: Item {
            Item {
                id: cabeceraReglas
                width: parent.width
                height: cerrarReglas.height
                Texto { anchors.verticalCenter: parent.verticalCenter; text: Idioma.t("temporada_como_se_gana"); tam: 22; font.bold: true }
                BotonIcono {
                    id: cerrarReglas
                    anchors.right: parent.right
                    width: 42 * vitrina.k
                    icono: "cerrar"
                    descripcion: Idioma.t("boton_cerrar")
                    onClicked: reglas.close()
                }
            }
            Flickable {
                anchors.top: cabeceraReglas.bottom
                anchors.topMargin: 10 * vitrina.k
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                contentHeight: cuerpoReglas.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollIndicator.vertical: IndicadorFino {}
                Reglas { id: cuerpoReglas; width: parent.width - 8 * vitrina.k }
            }
        }
    }
}
