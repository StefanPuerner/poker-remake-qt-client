// Temporadas.qml (móvil) — lo que la interfaz sabe de cada tema de temporada: colores,
// materiales, cómo se lee el código de un objeto y cómo se llama en cada idioma. Los datos
// de la partida (puestos, puntos, fechas) vienen del servidor; aquí solo está el aspecto.
//
// Códigos: "t_<tema>_<pieza>[_<puesto>]" (t_hielo_marco_1), los pone Temporadas.cpp. Las
// decoraciones usan el nombre de su dibujo (ver DecoracionPoker.qml).
pragma Singleton
import QtQuick

QtObject {
    id: temporadas
    readonly property string _t: "qrc:/qt/qml/PokerQuickMobile/assets/temporadas/texturas/"
    readonly property var temas: ({
        "origen": { color: "#E3B04B", palo: "C", textura: "", centro: "#000000", borde: "#ffffff", brillo: 0, saturacion: 0, modo: "" },
        "fuego": { color: "#FF8A3C", palo: "S", textura: _t + "oxido_variante_b.jpg", centro: "#140600", borde: "#ff5a1f", brillo: -0.3, saturacion: -0.5, modo: "" },
        "hielo": { color: "#9FDCFF", palo: "D", textura: _t + "hielo_ice001.jpg", centro: "#06203a", borde: "#9fdcff", brillo: 0, saturacion: 0, modo: "" },
        "rayo": { color: "#A9B6FF", palo: "C", textura: _t + "placa_diamante.jpg", centro: "#0e0220", borde: "#8a5cff", brillo: 0, saturacion: 0, modo: "electrico" }
    })
    /// Oro, plata y bronce de los tres puestos.
    readonly property var metales: ["#E3B04B", "#B9C1C9", "#C27C4A"]
    readonly property var decoraciones: ({
        "hielo": ["ficha_congelada", "ficha_carambanos", "diamante_hielo", "carta_bloque_hielo", "reina_escarcha", "escalera_hielo"],
        "rayo": ["ficha_electrica", "pila_chispa", "trebol_tormenta", "as_cargado", "trio_sietes_arco", "poker_reyes"],
        "fuego": ["ficha_brasa", "pila_fundida", "picas_lava", "rey_brasas", "as_llamas", "trio_ases_fuego"]
    })
    readonly property var _temaDeDecoracion: {
        var m = {};
        for (var t in decoraciones) for (var i = 0; i < 6; i++) m[decoraciones[t][i]] = t;
        return m;
    }

    function datos(tema) { return temas[tema] || temas["origen"]; }
    function esDecoracion(codigo) { return _temaDeDecoracion[codigo] !== undefined; }
    /// Parte de un código de temporada: {tema, pieza, puesto}, o null si no lo es.
    function leer(codigo) {
        if (!codigo) return null;
        if (_temaDeDecoracion[codigo]) return { tema: _temaDeDecoracion[codigo], pieza: "decoracion", puesto: 0 };
        var p = codigo.split("_");
        if (p[0] !== "t" || p.length < 3 || !temas[p[1]]) return null;
        return { tema: p[1], pieza: p[2], puesto: p.length > 3 ? parseInt(p[3]) : 0 };
    }
    /// El tema si @p codigo es esa pieza; "" si no.
    function temaSi(codigo, pieza) {
        var c = leer(codigo);
        return c && c.pieza === pieza ? c.tema : "";
    }
    function nombre(tema) { return Idioma.t("temporada_" + tema); }
    function nombreCorto(tema) { return Idioma.t("tema_" + tema); }
    function nombreTitulo(tema, puesto) {
        return tema === "origen" ? Idioma.t("tema_origen") : Idioma.tf("titulo_temporada_" + Math.max(1, Math.min(3, puesto)), [nombreCorto(tema)]);
    }
    /// Cómo se llama un objeto de temporada en el idioma activo; "" si @p codigo no lo es.
    function nombreObjeto(codigo) {
        var c = leer(codigo);
        if (!c) return "";
        if (c.pieza === "decoracion") return Idioma.t("deco_" + codigo);
        if (c.pieza === "titulo") return nombreTitulo(c.tema, c.puesto);
        return Idioma.tf("pieza_" + c.pieza, [nombreCorto(c.tema)]);
    }

    /// Días que quedan (hacia arriba: con 3 horas por delante, "1 día").
    function dias(termina, ahora) { return Math.max(0, Math.ceil((termina - ahora) / 86400)); }
    function queda(termina, ahora) {
        var s = Math.max(0, termina - ahora);
        if (s <= 0) return Idioma.t("temporada_cerrando");
        if (s < 3600) return Idioma.tf("temporada_quedan_min", [Math.ceil(s / 60)]);
        if (s < 86400) return Idioma.tf("temporada_quedan_horas", [Math.ceil(s / 3600)]);
        var d = dias(termina, ahora);
        return d === 1 ? Idioma.t("temporada_queda_1") : Idioma.tf("temporada_quedan", [d]);
    }

    /// Lo que le falta a @p t (redcliente.temporada) para el podio, o cómo va si ya opta.
    function comoVoy(t) {
        var p = Math.max(0, (t.min_partidas || 0) - (t.partidas || 0)), r = Math.max(0, (t.min_rivales || 0) - (t.rivales || 0));
        if (p > 0 && r > 0) return Idioma.tf("temporada_faltan_dos", [p, r]);
        if (p > 0) return p === 1 ? Idioma.t("temporada_falta_partida") : Idioma.tf("temporada_faltan_partidas", [p]);
        if (r > 0) return r === 1 ? Idioma.t("temporada_falta_persona") : Idioma.tf("temporada_faltan_personas", [r]);
        return t.puesto > 0 ? Idioma.tf("temporada_vas", [t.puesto]) : "";
    }

    /// Traza el contorno de un palo ("S", "H", "D", "C") centrado en (cx, cy) y con @p tam de
    /// lado. Mismas formas que DibujosQml.hpp: como texto dependían de la fuente del sistema
    /// (en Android salían como emoji). Quien llama rellena o repasa.
    function trazarPalo(ctx, palo, cx, cy, tam) {
        var X = function (x) { return cx + (x - 0.5) * tam; }, Y = function (y) { return cy + (y - 0.5) * tam; };
        var C = function (a, b, c, d, e, f) { ctx.bezierCurveTo(X(a), Y(b), X(c), Y(d), X(e), Y(f)); };
        ctx.beginPath();
        if (palo === "D") {
            ctx.moveTo(X(0.5), Y(0));
            ctx.quadraticCurveTo(X(0.62), Y(0.32), X(0.86), Y(0.5));
            ctx.quadraticCurveTo(X(0.62), Y(0.68), X(0.5), Y(1));
            ctx.quadraticCurveTo(X(0.38), Y(0.68), X(0.14), Y(0.5));
            ctx.quadraticCurveTo(X(0.38), Y(0.32), X(0.5), Y(0));
        } else if (palo === "H") {
            ctx.moveTo(X(0.5), Y(1));
            C(0.15, 0.75, 0, 0.5, 0, 0.3); C(0, 0.05, 0.3, -0.05, 0.5, 0.2);
            C(0.7, -0.05, 1, 0.05, 1, 0.3); C(1, 0.5, 0.85, 0.75, 0.5, 1);
        } else if (palo === "S") {
            ctx.moveTo(X(0.5), Y(0));
            C(0.85, 0.35, 1, 0.5, 1, 0.68); C(1, 0.9, 0.75, 0.95, 0.58, 0.8);
            C(0.62, 0.92, 0.68, 1, 0.78, 1); ctx.lineTo(X(0.22), Y(1));
            C(0.32, 1, 0.38, 0.92, 0.42, 0.8); C(0.25, 0.95, 0, 0.9, 0, 0.68);
            C(0, 0.5, 0.15, 0.35, 0.5, 0);
        } else {
            // Trébol: un solo contorno (los tres lóbulos y el tallo), para que también se
            // pueda repasar con una línea sin que se crucen por dentro.
            var r = 0.225 * tam;
            ctx.arc(X(0.5), Y(0.25), r, Math.PI * 0.78, Math.PI * 2.22);
            ctx.arc(X(0.76), Y(0.56), r, Math.PI * 1.28, Math.PI * 2.86);
            C(0.60, 0.86, 0.68, 0.98, 0.78, 1); ctx.lineTo(X(0.22), Y(1));
            C(0.32, 0.98, 0.40, 0.86, 0.45, 0.70);
            ctx.arc(X(0.24), Y(0.56), r, Math.PI * 0.14, Math.PI * 1.72);
        }
        ctx.closePath();
    }
}
