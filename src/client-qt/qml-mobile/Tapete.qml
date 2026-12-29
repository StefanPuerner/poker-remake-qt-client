// Tapete.qml — el paño de la mesa: la "pastilla" sobre la que se juega.
// Extraído de Mesa.qml para poder revisar cada tapete aislado en AvatarTest
// (--solo-tapetes) y para que Mesa.qml solo decida CUÁL toca, igual que con
// Carta.reversoSkin.
//
// "preset" = código del tapete equipado ("" = el de siempre, que sale del
// tema activo). Son presets curados, no un selector libre de color: un
// color a gusto casi garantiza mesas feas (decisión ya tomada, ver
// docs/plan-tienda-v2.md §1.2).
//
// QUIÉN PINTA QUÉ (desde el rediseño de 2026-12): este fichero decide los
// colores y las densidades; el dibujo es assets/shaders/mesa.frag, una sola
// pasada para todas las combinaciones (paño del tema, los 8 colores, los 5
// dibujos, madera, foto; con canto básico o de madera). Regla: cualquier
// combinación comprada O básica tiene que verse terminada. Por eso, sin borde
// equipado, la mesa lleva un canto de cuero del MISMO color que el paño.
//
// ESCALA: ni la madera ni los dibujos se estiran para llenar la mesa (se veía
// "creado a escala pequeña" en una mesa grande). La madera se pinta a tamaño
// casi real y se recorta a la pastilla; los dibujos son teselas que se
// repiten con un tamaño de celda acotado. Resultado: una mesa más grande
// tiene MÁS veta y MÁS dibujo, con la misma densidad por píxel.
pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: tapete

    property string preset: ""
    // Borde de tapete (capas de tapete, 2026-09-30) -- "" o "codigo" o
    // "codigo:variante", MISMO formato que "preset". Independiente de la
    // base: se combina con CUALQUIERA de los tipos de abajo, no solo con
    // los que antes traían el anillo integrado. Por ahora solo existe un
    // borde ("borde_madera"), con las mismas 3 maderas que ya usaba
    // tapete_madera -- ver bordeTipoId/conBorde más abajo.
    property string bordePreset: ""
    // Miniatura (rejilla de Tienda/Personalizar): sin dibujo ni pespunte --
    // a 40px no se distinguirían, y cada capa de más es un efecto por tarjeta.
    property bool miniatura: false
    // Foto propia como tapete (2026-10-03, docs/plan-mesa-con-foto.md): el
    // preset "tapete_foto" pinta la imagen en vez del paño. fotoBase64 lo
    // pone Mesa.qml (la foto del anfitrión, o la propia en Personalizar) y
    // queda "" mientras no esté descargada: entonces se ve el paño de base.
    property string fotoBase64: ""

    // ── Temporada ────────────────────────────────────────────────────────
    // "t_<tema>_pano" (solo el paño), "t_<tema>_campeon_<puesto>" (paño con el puesto
    // bordado y, si no hay otro borde puesto, también el canto) y "t_<tema>_borde". Los
    // pinta TapeteTemporada.qml encima de la mesa de siempre.
    /// En la partida: brasas, relámpagos y chispas. Apagado, la mesa se pinta una vez.
    property bool animado: false
    property point centroEmblema: Qt.point(width / 2, height / 2)
    property real altoEmblema: height * 0.42
    readonly property var _temporadaPano: Temporadas.leer(preset)
    readonly property bool esCampeon: _temporadaPano !== null && _temporadaPano.pieza === "campeon"
    readonly property string temaPano: _temporadaPano !== null && (esCampeon || _temporadaPano.pieza === "pano") ? _temporadaPano.tema : ""
    readonly property string temaCanto: bordePreset !== "" ? Temporadas.temaSi(bordePreset, "borde") : esCampeon ? temaPano : ""

    // ── Forma ────────────────────────────────────────────────────────────
    // false: la píldora de siempre, que llena el Item. true: una elipse con
    // centro y radios propios, normalmente mayor que el Item (la mesa del
    // móvil, que se sale por arriba y por los lados); el canto llena el resto.
    property bool elipse: false
    property point centro: Qt.point(width / 2, height / 2)
    property size radios: Qt.size(width / 2, height / 2)

    // "preset" = "tipo" o "tipo:variante" (p. ej. "tapete_rombos:granate",
    // "tapete_madera:nogal"). El TIPO es lo que se compra (la textura); el color
    // del paño o la madera se elige al equiparlo. Sin variante, la de por defecto
    // (verde / roble). ⚠️ Los colores y maderas tienen que coincidir con
    // varianteTapeteValida() de AccountManager.cpp.
    readonly property var tipos: ({
        "tapete_rombos": { patron: "rombos", patronOpacidad: 0.16 },
        "tapete_palos":  { patron: "palos",  patronOpacidad: 0.11 },
        "tapete_puntos": { patron: "puntos", patronOpacidad: 0.15 },
        "tapete_lino":   { patron: "lino",   patronOpacidad: 0.10 },
        "tapete_rayas":  { patron: "rayas",  patronOpacidad: 0.09 },
        // El paño de "casino" es el del tema activo, SIN variante propia
        // -- combina con cualquier paleta. Antes traía el anillo de
        // madera integrado (flag "riel"); desde las capas de tapete
        // (2026-09-30) el anillo es el borde independiente "borde_madera"
        // (ver bordePreset/conBorde más abajo), así que esta entrada ya
        // no necesita marcarlo -- solo "temaActivo" para que "estilo" no
        // intente buscarle un color de paño (más abajo).
        "tapete_madera": { madera: true }
    })
    readonly property var colores: ({
        "verde":     { claro: "#2F6B51", oscuro: "#1B4332", borde: "#2A5A44", pespunte: "#D4A24E" },
        "granate":   { claro: "#7A2C3D", oscuro: "#4D1B26", borde: "#632A38", pespunte: "#D4A24E" },
        "azul":      { claro: "#2B5582", oscuro: "#173250", borde: "#2A4A63", pespunte: "#D4A24E" },
        "grafito":   { claro: "#454A52", oscuro: "#2B2E33", borde: "#44484E", pespunte: "#C9CED6" },
        "taberna":   { claro: "#8A5A34", oscuro: "#5A3520", borde: "#8F5A30", pespunte: "#D9A566" },
        // Crema y oro (el único claro): su dibujo va oscurecido y más marcado.
        "porcelana": { claro: "#EBD8AA", oscuro: "#CFAE6C", borde: "#A67C2E", pespunte: "#8A6423",
                       patronColor: "#6E4E1A", opacidadMult: 1.8 },
        "violeta":   { claro: "#6A4C93", oscuro: "#3E2A5C", borde: "#4F3A75", pespunte: "#D4A24E" },
        "petroleo":  { claro: "#2A7F86", oscuro: "#154B50", borde: "#1F6167", pespunte: "#D4A24E" }
    })
    // La madera se tiñe desde una sola imagen (brillo/saturación/tinte encima).
    readonly property var maderas: ({
        "roble":         { brillo: 0.0,   saturacion: 0.0,   tinte: "",        tinteFuerza: 0.0 },
        "roble_oscuro":  { brillo: -0.36, saturacion: 0.05,  tinte: "",        tinteFuerza: 0.0 },
        "nogal":         { brillo: -0.46, saturacion: -0.05, tinte: "#5B3A4A", tinteFuerza: 0.30 }
    })
    // Códigos de antes de que hubiera tipo + color (un servidor o un anfitrión
    // anteriores los siguen mandando): se traducen al equivalente.
    readonly property var codigosAntiguos: ({
        "tapete_clasico": "tapete_rombos:verde", "tapete_granate": "tapete_palos:granate",
        "tapete_azul": "tapete_puntos:azul", "tapete_grafito": "tapete_rombos:grafito",
        "tapete_taberna": "tapete_rombos:taberna", "tapete_porcelana": "tapete_palos:porcelana"
    })
    // La mesa de campeón de la temporada 0 va sobre el paño verde de rombos del juego.
    readonly property string presetEfectivo: temaPano === "origen" ? "tapete_rombos:verde" : codigosAntiguos[preset] || preset
    readonly property string tipoId: presetEfectivo.indexOf(":") >= 0 ? presetEfectivo.split(":")[0] : presetEfectivo
    readonly property string variante: presetEfectivo.indexOf(":") >= 0 ? presetEfectivo.split(":")[1] : ""
    readonly property var estilo: {
        var t = tipos[tipoId];
        if (!t) return null;
        var e = {};
        for (var k in t) e[k] = t[k];
        if (t.madera) {
            var m = maderas[variante] || maderas["roble"];
            for (var km in m) e[km] = m[km];
        } else if (!t.temaActivo) {
            var c = colores[variante] || colores["verde"];
            for (var kc in c) e[kc] = c[kc];
            e.patronOpacidad = t.patronOpacidad * (c.opacidadMult || 1.0);
        }
        return e;
    }

    // Borde -- mismo formato "codigo:variante" que la base, mismas 3
    // maderas (borde_madera no tiene tipos propios: solo existe uno).
    readonly property string bordeTipoId: bordePreset.indexOf(":") >= 0 ? bordePreset.split(":")[0] : bordePreset
    readonly property string bordeVariante: temaCanto === "origen" ? "roble_oscuro" : bordePreset.indexOf(":") >= 0 ? bordePreset.split(":")[1] : ""
    readonly property bool conBorde: bordeTipoId === "borde_madera" || temaCanto !== ""
    readonly property bool esFoto: preset === "tapete_foto"
    readonly property bool mostrandoFoto: esFoto && fotoBase64 !== "" && !miniatura
    readonly property var estiloBorde: conBorde ? (maderas[bordeVariante] || maderas["roble"]) : null

    readonly property bool esMadera: estilo !== null && estilo.madera === true
    readonly property bool usaMadera: esMadera || conBorde
    // Con qué variante de madera se pinta el anillo/pastilla de madera --
    // la propia si la base entera es de madera (tapete_madera), si no la
    // del borde independiente (o ninguna, si no hay borde).
    readonly property var estiloMaderaActivo: esMadera ? estilo : estiloBorde
    readonly property string patron: !miniatura && estilo && estilo.patron ? estilo.patron : ""
    readonly property color colorPespunte: estilo && estilo.pespunte ? estilo.pespunte : Tema.colorAccent

    readonly property color colorClaro: estilo && estilo.claro ? estilo.claro
                                        : Qt.lighter(Tema.colorTapete, 1.22)
    readonly property color colorOscuro: estilo && estilo.oscuro ? estilo.oscuro
                                         : Tema.colorTapete
    readonly property color colorBorde: estilo && estilo.borde ? estilo.borde : Tema.colorBorde

    // Canto: de madera si hay borde equipado (más ancho: que comprarlo se note) o
    // el básico, de cuero. "grosorRiel" lo usa Mesa.qml para saber dónde acaba el paño.
    readonly property real grosorRiel: elipse ? 0
        : conBorde ? Math.min(height * 0.11, 60 * Tema.escala) : Math.max(3, Math.min(height * 0.055, 24 * Tema.escala))
    // Cuero a juego: el tono del paño muy oscurecido. Con un paño claro
    // (porcelana, tema claro) sale un cuero tostado, no un negro que corte.
    readonly property color colorCuero: {
        var base = esMadera ? Qt.rgba(0.20, 0.10, 0.045, 1) : esFoto ? Tema.colorPanel : colorOscuro;
        var l = base.hslLightness;
        return Qt.hsla(base.hslHue, Math.min(base.hslSaturation, 0.55), Math.min(0.30, l * (l > 0.5 ? 0.42 : 0.50)), 1);
    }

    // Densidad: la madera (2600x1300) se muestra entre 0.12x y 0.75x: una mesa
    // mayor enseña MÁS veta, no la veta más grande. Las celdas de los dibujos
    // solo se achican en mesas pequeñas, nunca crecen.
    readonly property real escalaMadera: Math.max(0.12, Math.min(0.75, width / 1500))
    readonly property real factorDensidad: Math.max(0.35, Math.min(1, width / 1400))
    readonly property var periodoBase: ({ rombos: 44, palos: 84, puntos: 18, lino: 18, rayas: 16 })
    readonly property real periodoPatron: patron === "" ? 1
                                          : Math.max(6, Math.round(periodoBase[patron] * factorDensidad))

    function ajusteDe(m) {
        return m ? Qt.vector4d(m.brillo || 0, m.saturacion || 0, m.tinteFuerza || 0, 0) : Qt.vector4d(0, 0, 0, 0);
    }
    function tinteDe(m) { return m && m.tinte ? m.tinte : "white"; }

    Image {
        id: imagenMadera
        visible: false
        // Se carga aunque no haga falta madera solo si la hay: con un paño normal
        // el shader no llega a leerla y se le da la tesela en su lugar.
        source: tapete.usaMadera ? "qrc:/qt/qml/PokerQuickMobile/assets/tapetes/madera.png" : ""
        mipmap: true
    }
    Image {
        id: imagenTesela
        visible: false
        width: 128
        height: 128
        source: "qrc:/qt/qml/PokerQuickMobile/assets/tapetes/tesela_" + (tapete.patron || "lino") + ".png"
        mipmap: true
    }
    // Repetición por hardware; a potencia de dos para que valga en cualquier GPU.
    ShaderEffectSource {
        id: teselaRepetida
        sourceItem: imagenTesela
        wrapMode: ShaderEffectSource.Repeat
        textureSize: Qt.size(128, 128)
        mipmap: true
        visible: false
        width: 0
        height: 0
    }
    Image {
        id: imagenFoto
        visible: false
        source: tapete.mostrandoFoto ? ("data:image/jpeg;base64," + tapete.fotoBase64) : ""
        asynchronous: true
        mipmap: true
        // Decodificar a un ancho de mesa, no a los 1536 px del original.
        sourceSize.width: 1024
    }
    readonly property bool fotoLista: mostrandoFoto && imagenFoto.status === Image.Ready

    ShaderEffect {
        id: pintura
        anchors.fill: parent
        // La mesa solo cambia al cambiar de tapete o de tamaño: se pinta una vez
        // y el resto de fotogramas reutiliza la textura.
        layer.enabled: !tapete.miniatura
        layer.smooth: true
        fragmentShader: "qrc:/qt/qml/PokerQuickMobile/assets/shaders/mesa_movil.frag.qsb"

        property real u: Tema.escala
        property real elipse: tapete.elipse ? 1 : 0
        property real riel: tapete.grosorRiel
        property vector2d tam: Qt.vector2d(width, height)
        property vector2d centro: Qt.vector2d(tapete.centro.x, tapete.centro.y)
        property vector2d radios: Qt.vector2d(Math.max(1, tapete.radios.width), Math.max(1, tapete.radios.height))
        property color claro: tapete.colorClaro
        property color oscuro: tapete.colorOscuro
        property vector4d pespunte: Qt.vector4d(tapete.colorPespunte.r, tapete.colorPespunte.g, tapete.colorPespunte.b,
                                                tapete.esMadera ? 0.35 : 0.6)
        property color oro: Tema.colorAccent
        readonly property color tintaBase: tapete.estilo && tapete.estilo.patronColor ? tapete.estilo.patronColor : "white"
        property vector4d tintaDibujo: Qt.vector4d(tintaBase.r, tintaBase.g, tintaBase.b,
                                                   tapete.patron !== "" ? (tapete.estilo.patronOpacidad || 0) : 0)
        property color cuero: tapete.colorCuero
        property vector4d ajustePano: tapete.ajusteDe(tapete.esMadera ? tapete.estilo : null)
        property color tintePano: tapete.tinteDe(tapete.esMadera ? tapete.estilo : null)
        property vector4d ajusteRiel: tapete.ajusteDe(tapete.estiloBorde)
        property color tinteRiel: tapete.tinteDe(tapete.estiloBorde)
        property vector2d repeticion: Qt.vector2d(width / tapete.periodoPatron, height / tapete.periodoPatron)
        readonly property real factorMadera: Math.max(tapete.escalaMadera, width / 2600, height / 1300)
        property vector2d escalaMadera: Qt.vector2d(width / (2600 * factorMadera), height / (1300 * factorMadera))
        readonly property real aspectoPano: tapete.elipse ? tapete.radios.width / Math.max(1, tapete.radios.height)
            : (width - 2 * riel) / Math.max(1, height - 2 * riel)
        readonly property real aspectoFoto: imagenFoto.implicitHeight > 0 ? imagenFoto.implicitWidth / imagenFoto.implicitHeight : 1
        property vector2d escalaFoto: aspectoPano > aspectoFoto ? Qt.vector2d(1, aspectoFoto / aspectoPano)
                                                                : Qt.vector2d(aspectoPano / aspectoFoto, 1)
        property real conMadera: tapete.esMadera ? 1 : 0
        property real conFoto: tapete.fotoLista ? 1 : 0
        property real rielMadera: tapete.conBorde ? 1 : 0
        property real detalle: tapete.miniatura ? 0 : 1
        property variant madera: tapete.usaMadera ? imagenMadera : teselaRepetida
        property variant tesela: teselaRepetida
        property variant foto: tapete.fotoLista ? imagenFoto : teselaRepetida
    }
    Loader {
        anchors.fill: parent
        active: tapete.temaPano !== "" || tapete.temaCanto !== ""
        sourceComponent: TapeteTemporada {
            temaPano: tapete.temaPano
            temaCanto: tapete.temaCanto
            puesto: tapete.esCampeon ? tapete._temporadaPano.puesto : 0
            animado: tapete.animado && !tapete.miniatura
            miniatura: tapete.miniatura
            elipse: tapete.elipse
            centro: tapete.centro
            radios: tapete.radios
            grosorRiel: tapete.grosorRiel
            centroEmblema: tapete.centroEmblema
            altoEmblema: tapete.altoEmblema
        }
    }
}
