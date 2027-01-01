// Mesa.qml — la mesa de juego entera: paño, rivales en arco, comunitarias, tus
// cartas, bote, apuestas y todas las animaciones de la partida.
//
// GEOMETRÍA. Todo sale de "u" (una unidad = 1/900 del ancho o 1/416 del alto, lo
// que mande) y de "alta" (cuánto alto sobra respecto a un móvil apaisado): la
// misma mesa vale para un móvil 20:9, una tableta y una ventana de escritorio. Los
// asientos NO van en elipse como hasta la 0.15: los rivales ocupan el arco de
// arriba y los lados, y tú tienes la franja de abajo entera.
//
// REGLA: sobre el paño nada de texto suelto, siempre sobre placa. El tapete lo
// elige quien juega y puede ser porcelana, madera clara o una foto.
//
// Quien use esta mesa le pasa datos y llama a sus funciones (lanzarFichas,
// repartirMano, prepararShowdown...); no conoce la red ni el motor.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: mesa
    property var jugadores
    property var cartasMesa: []
    property int bote: 0
    // Para resaltar el asiento activo , solo en el caso del propio
    // jugador (del resto no conocemos su tiempo real), animar la cuenta
    // atrás en su anillo.
    property string turnoNombre: ""
    property string miNombreJugador: ""
    property real fraccionTiempo: 1.0   ///< anillo del rival, a saltos de una décima
    property real inicioTurnoMs: 0      ///< para el arco de tu turno, que va fluido
    property real plazoTurnoMs: 0
    property var retirados: []
    // Dealer/ciegas de la mano actual (servidor, campos "dealer"/"sb"/"bb"
    // de GAME_STATE) -- ver Asiento.qml para el porqué de tres bool
    // independientes en vez de un enum (heads-up: dealer y SB coinciden).
    property string dealerNombre: ""
    property string sbNombre: ""
    property string bbNombre: ""
    // Reverso de cartas -- Fase 1 de "segunda ola de cosméticos"
    // (2026-09-17). "soloVsBots" viene de GAME_STATE (campo
    // "solo_vs_bots", ver NetworkObserver::emitirGameState()); a
    // diferencia de dealerNombre/sbNombre/bbNombre, el servidor NO manda
    // qué reverso mostrar directamente -- esa decisión ("el del dealer",
    // o "el propio si eres el único humano") es de este componente, ver
    // reversoActivo() más abajo.
    property bool soloVsBots: false
    property string miReversoSkin: ""
    // Tus cartas reales: se pintan en tu asiento (aquí no hay barra inferior).
    property string miCarta1: ""
    property string miCarta2: ""
    // Mostrar/ocultar tus propias cartas (2026-10-01) -- control puramente
    // local, ver el comentario gemelo en qml/Main.qml.
    property bool cartasOcultas: false
    // Pulsar tus cartas dentro del asiento pide alternar el interruptor de
    // arriba (2026-10-02) -- Mesa solo relaya la señal de Asiento hacia
    // quien de verdad posee el estado (Main.qml).
    signal alternarCartasOcultas()
    /// Se ha tocado a un rival con cuenta.
    signal verJugador(int accountId)
    // Tapete a pintar ("" = el del tema) -- lo resuelve Main.qml.
    property string tapete: ""
    // Borde de tapete (capas de tapete, 2026-09-30) -- mismo criterio.
    property string tapeteBorde: ""
    // Foto del tapete "tapete_foto" (2026-10-03) -- base64 JPEG, lo resuelve
    // Main.qml (la del anfitrión, o la propia al previsualizar). "" = paño.
    property string fotoTapete: ""

    // Índice del propio jugador dentro de "jugadores" — se usa para
    // rotar todos los asientos de forma que el propio siempre caiga
    // abajo (index 0 en la fórmula del ángulo), sin importar en qué
    // posición del modelo venga desde el servidor. Se recalcula solo
    // cuando cambia "count" (el modelo se reconstruye entero en cada
    // GAME_STATE, clear()+append(), así que basta con eso).
    property int miIndice: {
        for (var i = 0; i < jugadores.count; i++) {
            if (jugadores.get(i).nombre === miNombreJugador) return i;
        }
        return 0;
    }

    // Reverso de cartas activo -- el del dealer (a la vista de toda la
    // mesa), salvo cuando eres el único humano sentado, en cuyo caso
    // enseñas siempre el tuyo. Se usa tanto en el mazo comunitario (más
    // abajo) como en las mini-cartas de los rivales en Asiento.qml. NO
    // depende de "codigo" de ninguna carta -- es puramente "qué imagen de
    // dorso toca", así que funciona igual estén las cartas reveladas o no
    // (Carta.qml solo la pinta cuando además está boca abajo).
    function reversoActivo() {
        if (mesa.soloVsBots) return mesa.miReversoSkin;
        for (var i = 0; i < mesa.jugadores.count; i++) {
            var j = mesa.jugadores.get(i);
            if (j.nombre === mesa.dealerNombre) return j.reversoCarta || "";
        }
        return "";
    }


    // ── Geometría ────────────────────────────────────────────────────────
    readonly property real u: Math.max(0.35, Math.min(width / 900, height / 416))
    /// Alto disponible en unidades: 416 en un móvil 20:9, más en tableta o PC.
    readonly property real altoU: height / u
    /// Con alto de sobra, cartas y asientos crecen (hasta un 40 %).
    readonly property real holgura: Math.max(1, Math.min(1.4, altoU / 416))
    readonly property real uAsiento: u * Math.min(1.3, holgura)

    readonly property point centroPano: Qt.point(width / 2, height * 0.17)
    readonly property size radiosPano: Qt.size(width * 0.545, height * (0.8125 - 0.17))

    readonly property real anchoComun: 60 * u * holgura
    readonly property real altoComun: anchoComun * 1.4
    // Con alto de sobra bajan un poco: que el centro de la mesa no quede vacío.
    readonly property real yComunes: height * (0.352 + 0.1 * (holgura - 1))
    readonly property real yBote: yComunes - 21 * u * holgura
    readonly property real yJugada: yComunes + altoComun + 19 * u * holgura

    readonly property real anchoPropia: 82 * u * Math.min(1.06, holgura)
    readonly property real altoPropia: anchoPropia * 1.4
    readonly property real yPropias: height - altoPropia - 19 * u
    readonly property real separacionPropias: 9 * u

    /// ¿Estoy sentado? (un espectador no)
    readonly property bool sentado: {
        for (var i = 0; i < jugadores.count; i++)
            if (jugadores.get(i).nombre === miNombreJugador) return true;
        return false;
    }
    readonly property int rivales: Math.max(0, jugadores.count - (sentado ? 1 : 0))
    /// Sitio del rival @p i (0..n-1), en el sentido de las agujas desde tu
    /// izquierda: {x: centro, y: borde de arriba, lado: -1 | 0 | 1}.
    function sitioRival(i, n) {
        var xLado = 66 * u * Math.min(1.3, holgura);
        // Con pocos, todos arriba; desde 3, uno a cada lado; desde 7, dos a la
        // izquierda (a la derecha están tus botones).
        var bajos = n >= 7 ? 1 : 0;
        var lados = n >= 3 ? 1 : 0;
        if (i < bajos) return { x: xLado, y: height * 0.545, lado: -1 };
        i -= bajos;
        if (lados && i === 0) return { x: xLado, y: height * 0.295, lado: -1 };
        var arriba = n - bajos - 2 * lados;
        i -= lados;
        if (i >= arriba) return { x: width - xLado, y: height * 0.295, lado: 1 };
        var paso = arriba <= 1 ? 0 : arriba === 2 ? 0.40 : arriba === 3 ? 0.265 : arriba === 4 ? 0.20 : 0.532 / (arriba - 1);
        var f = (i - (arriba - 1) / 2) * paso;
        // En una mesa alta la fila de arriba se curva con el borde.
        return { x: width * (0.5 + f), y: 14 * u + (height - 416 * u) * (0.05 + 0.42 * f * f), lado: 0 };
    }
    /// Dónde se pinta la apuesta de un asiento (centro de la pastilla).
    function sitioApuesta(s) {
        var a = uAsiento;
        // A los lados, hacia el centro; en una mesa alta las comunitarias llegan hasta
        // ahí, así que va debajo de la placa.
        if (s.lado !== 0) return holgura > 1.08 ? { x: s.x, y: s.y + 101 * a } : { x: s.x - s.lado * 86 * a, y: s.y + 67 * a };
        var dx = s.x - width / 2;
        if (Math.abs(dx) < 40 * u) return { x: s.x + 84 * a, y: s.y + 67 * a };
        return { x: s.x + (Math.abs(dx) < 150 * u ? Math.sign(dx) * 30 * u : 0), y: s.y + 101 * a };
    }
    /// Tus dos cartas, para las que vuelan desde y hacia ellas.
    readonly property var slotsPropios: {
        var x0 = width / 2 - anchoPropia - separacionPropias / 2;
        return [{ x: x0, y: yPropias, w: anchoPropia, h: altoPropia },
                { x: x0 + anchoPropia + separacionPropias, y: yPropias, w: anchoPropia, h: altoPropia }];
    }
    // ── Apuestas de esta calle ───────────────────────────────────────────
    // El servidor manda lo apostado en TODA la mano; en la mesa se enseña lo de la
    // calle en curso, que es lo que hay que igualar. Al cambiar de calle se guarda
    // de dónde se parte.
    property var _baseApuestas: ({})
    property string _calle: ""
    /// Llamar tras actualizar "jugadores", con la ronda actual.
    function cerrarCalle(ronda) {
        if (ronda === _calle) return;
        _calle = ronda;
        var b = {};
        if (ronda !== "PREFLOP") {
            for (var i = 0; i < jugadores.count; i++) {
                var j = jugadores.get(i);
                b[j.nombre] = parseInt(j.apuesta) || 0;
            }
        }
        _baseApuestas = b;
    }
    function apuestaDeCalle(nombre, apuesta) { return Math.max(0, (parseInt(apuesta) || 0) - (_baseApuestas[nombre] || 0)); }

    /// Lo que se ve de tus cartas (0-2): durante el reparto, según aterrizan.
    readonly property int misCartasVisibles: !sentado ? 0
        : repartiendo ? (repartidas[miNombreJugador] || 0)
        : (sinCartas || eliminados.indexOf(miNombreJugador) >= 0) ? 0
        : (conCartas.length === 0 || conCartas.indexOf(miNombreJugador) >= 0) ? 2 : 0
    readonly property bool meRetire: retirados.indexOf(miNombreJugador) >= 0
    /// Nombre de tu jugada ("Trío de damas"), o vacío.
    property string miJugada: ""
    /// Primera línea de tu placa.
    property string miEstado: ""
    /// Es tu turno: se enciende el junquillo de la mesa.
    property bool tuTurno: false

    // ── Animaciones: fichas al bote, cobro y volteo de comunitarias ─────
    // Ver docs/plan-animaciones-mesa.md. "boteVisible" es lo que enseña el
    // texto: va con retraso respecto a "bote" para que el número no suba
    // antes de que las fichas lleguen (la ACCION llega antes que el
    // GAME_STATE que sube el bote). "cobrando": el bote se acaba de cobrar y
    // el texto se queda a 0 hasta que el servidor lo reinicie con la mano
    // nueva -- si no, al aterrizar las fichas volvería al número viejo.
    property int boteVisible: bote
    property bool cobrando: false
    onBoteChanged: {
        if (cobrando) {
            cobrando = false;
            boteVisible = bote;
        } else if (fichas.enVuelo > 0 && bote > boteVisible) {
            return;   // lo iguala aterrizaron()
        } else {
            boteVisible = bote;
        }
    }

    function indiceDe(nombre) {
        for (var i = 0; i < mesa.jugadores.count; i++) {
            if (mesa.jugadores.get(i).nombre === nombre) return i;
        }
        return -1;
    }

    // Centro del avatar de "nombre", en coordenadas de la mesa. null si no
    // está sentado (o el modelo se está reconstruyendo).
    function centroAsiento(nombre) {
        var i = indiceDe(nombre);
        var it = i < 0 ? null : asientos.itemAt(i);
        return it ? it.asiento.centroAvatar(mesa) : null;
    }

    function centroBote() { return { x: mesa.width / 2, y: mesa.yBote }; }

    // Nº de fichas para una cantidad: RELATIVO al tamaño de las pilas de la
    // mesa (media de saldo + apuesta de cada jugador), sin umbrales fijos --
    // 1000 de pila: 20 -> 1, 100 -> 3, 500 -> 5, todo -> 7. Entre 1 y 8.
    function fichasPara(cantidad) {
        var suma = 0;
        var n = mesa.jugadores.count;
        for (var i = 0; i < n; i++) {
            var j = mesa.jugadores.get(i);
            suma += (parseInt(j.saldo) || 0) + (parseInt(j.apuesta) || 0);
        }
        var referencia = n > 0 ? suma / n : 0;
        if (referencia <= 0 || cantidad <= 0) return 1;
        return Math.max(1, Math.min(8, Math.ceil(7 * Math.sqrt(cantidad / referencia))));
    }

    // Apuesta: fichas del avatar de "nombre" al bote.
    function lanzarFichas(nombre, cantidad) {
        var origen = centroAsiento(nombre);
        if (!origen) return;
        var destino = centroBote();
        var n = fichasPara(cantidad);
        if (fichas.lanzar(origen.x, origen.y, destino.x, destino.y, n, 0))
            fichasLanzadas(n, cantidad, fichas.duracionVuelo, fichas.escalonado * (n - 1));
    }

    // Cobro: del bote a cada ganador. ganadores = [{nombre, premio}].
    function cobrarBote(ganadores) {
        var origen = centroBote();
        var alguno = false;
        for (var i = 0; i < ganadores.length; i++) {
            var destino = centroAsiento(ganadores[i].nombre);
            if (!destino) continue;
            var nf = fichasPara(ganadores[i].premio);
            if (fichas.lanzar(origen.x, origen.y, destino.x, destino.y, nf, 0)) {
                alguno = true;
                cobroLanzado(nf, ganadores[i].premio, fichas.duracionVuelo, fichas.escalonado * (nf - 1));
            }
        }
        if (alguno) {
            cobrando = true;
            boteVisible = 0;
        }
    }

    // ── Reparto: mazo, cartas voladoras y comunitarias que salen del mazo ─────
    // Ver docs/plan-animaciones-partida.md (Fase A). Con "animar" a false (por
    // defecto) nada de esto se ve: todo es instantáneo como siempre. Main.qml lo
    // activa solo para eventos NUEVOS (no al entrar en una mano en curso ni al
    // reconectar). "velocidad" existe para el banco de pruebas (0.25 = cámara lenta).
    property bool animar: false
    property real velocidad: 1.0
    property bool repartiendo: false
    // Tras recoger la mano las mini-cartas de los asientos ya no están (hasta el próximo reparto).
    property bool sinCartas: false
    // Quiénes recibieron cartas en el último reparto (los eliminados no). Vacío = no se sabe
    // (entrada en una mano en curso): se ven las mini-cartas de todos los asientos con fichas.
    property var conCartas: []
    // Dealer y ciegas TAL COMO SE VEN: siguen a dealerNombre/sbNombre/bbNombre, pero cuando
    // cambian con "animar" el marcador viaja de un asiento al otro (moverMarcador) y solo al
    // aterrizar aparece en el asiento nuevo.
    property string dealerMostrado: ""
    property string sbMostrado: ""
    property string bbMostrado: ""
    Component.onCompleted: {
        dealerMostrado = dealerNombre;
        sbMostrado = sbNombre;
        bbMostrado = bbNombre;
    }
    onDealerNombreChanged: moverMarcador("D", dealerNombre)
    onSbNombreChanged: moverMarcador("SB", sbNombre)
    onBbNombreChanged: moverMarcador("BB", bbNombre)
    property var repartidas: ({})      // nombre -> cartas ya aterrizadas
    property int longitudPrevia: 0     // cartasMesa.length ANTES del último cambio

    // Duración base del reparto de una mano y de cada vuelo, en ms a velocidad 1.
    readonly property int duracionReparto: 900
    readonly property int vueloCartaReparto: 320
    readonly property int vueloComunitaria: 300
    readonly property int escalonComunitarias: 110

    // Para los sonidos (Main.qml / banco): qué va a pasar y cuándo.
    signal repartoIniciado(int cartas, int duracionMs)
    signal repartoTerminado()
    signal cartaPropiaAterrizada(int indice)
    signal comunitariasRepartidas(int cuantas, int inicioMs, int duracionMs)
    signal fichasLanzadas(int fichas, int cantidad, int inicioMs, int duracionMs)
    signal cartasRecogidas(int cartas, int duracionMs)
    signal cobroLanzado(int fichas, int cantidad, int inicioMs, int duracionMs)

    function ms(base) { return base / Math.max(0.05, mesa.velocidad); }

    onCartasMesaChanged: {
        var nuevas = cartasMesa.length - longitudPrevia;
        if (animar && nuevas > 0 && cartasMesa.length <= 5) {
            mostrarPilaDealer(ms(vueloComunitaria + escalonComunitarias * nuevas) + 200);
            comunitariasRepartidas(nuevas, Math.round(ms(vueloComunitaria)),
                                   Math.round(ms(escalonComunitarias) * (nuevas - 1)));
        }
        // Los huecos leen longitudPrevia al recibir su carta nueva (en este mismo
        // cambio), así que se actualiza DESPUÉS.
        Qt.callLater(function() { mesa.longitudPrevia = mesa.cartasMesa.length; });
    }

    // De dónde salen las cartas: false = del mazo (junto a las comunitarias, escritorio);
    // true = del dealer (móvil, donde no cabe el mazo: las 5 comunitarias llenan la mesa).
    // Con true, junto al avatar del dealer aparece un mini-mazo solo mientras reparte.
    property bool origenEnDealer: true
    /// Lo que ocupa a la derecha el panel acoplado (PC).
    property real extraDerecha: 0

    function centroMazo() { return { x: mesa.width / 2, y: mesa.yComunes + mesa.altoComun / 2 }; }
    function centroOrigen() {
        if (mesa.origenEnDealer) {
            var p = centroAsiento(mesa.dealerMostrado !== "" ? mesa.dealerMostrado : mesa.dealerNombre);
            // El propio lleva la placa del saldo a la derecha: el mazo va encima.
            if (p && (mesa.dealerMostrado !== "" ? mesa.dealerMostrado : mesa.dealerNombre) === mesa.miNombreJugador)
                return { x: p.x - 4 * mesa.u, y: p.y - 34 * mesa.u - pilaDealer.height / 2 };
            if (p) return { x: p.x + 30 * mesa.uAsiento, y: p.y + 4 * mesa.uAsiento };
        }
        return centroMazo();
    }
    function mostrarPilaDealer(msVisible) {
        if (!mesa.origenEnDealer) return;
        var o = centroOrigen();
        pilaDealer.x = o.x - pilaDealer.width / 2;
        pilaDealer.y = o.y - pilaDealer.height / 2;
        animPila.msVisible = msVisible;
        animPila.restart();
    }

    // ── Fase B (avisos): retirarse, all-in, ganar/perder, eliminado ───────────
    // Ver docs/plan-animaciones-partida.md. Las funciones dibujan y emiten la señal
    // para que quien las llame pida el sonido (mismo esquema que el reparto).
    property var allIns: []        // nombres marcados con el aro ALL-IN (esta mano)
    property var eliminados: []    // nombres apagados (sin fichas)
    signal foldLanzado(string nombre)
    signal allInAnunciado(string nombre, int cantidad, bool grande)
    signal ganadorAnunciado(string nombre, bool esPropio, int premio, bool participo)
    signal eliminadoAnunciado(string nombre, bool esPropio)

    function fijarMarcador(tipo, nombre) {
        if (tipo === "D") dealerMostrado = nombre;
        else if (tipo === "SB") sbMostrado = nombre;
        else bbMostrado = nombre;
    }
    // El marcador de dealer/ciega VIAJA del asiento viejo al nuevo (con un pequeño salto), en
    // vez de aparecer sin más. Mientras vuela, ningún asiento lo muestra.
    function moverMarcador(tipo, nuevo) {
        var viejo = tipo === "D" ? dealerMostrado : tipo === "SB" ? sbMostrado : bbMostrado;
        var iv = indiceDe(viejo), inu = indiceDe(nuevo);
        var itv = iv < 0 ? null : asientos.itemAt(iv);
        var itn = inu < 0 ? null : asientos.itemAt(inu);
        if (!animar || viejo === nuevo || !itv || !itn) {
            fijarMarcador(tipo, nuevo);
            return;
        }
        var o = itv.asiento.centroMarcador(tipo, mesa);
        var d = itn.asiento.centroMarcador(tipo, mesa);
        fijarMarcador(tipo, "");
        var m = moldeMarcador.createObject(mesa, { tipo: tipo, x0: o.x, y0: o.y, x1: d.x, y1: d.y,
                                                    duracion: ms(700) });
        m.aterrizo.connect(function() { mesa.fijarMarcador(tipo, nuevo); });
    }
    Component {
        id: moldeMarcador
        MarcadorMesa {
            id: mv
            u: mesa.uAsiento
            property real x0: 0
            property real y0: 0
            property real x1: 0
            property real y1: 0
            property real duracion: 700
            property real progreso: 0
            signal aterrizo()
            z: 14
            enabled: false
            readonly property real arco: Math.min(50 * mesa.u, Math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)) * 0.18)
            x: x0 + (x1 - x0) * progreso - width / 2
            y: y0 + (y1 - y0) * progreso - Math.sin(Math.PI * progreso) * arco - height / 2
            scale: 1 + 0.45 * Math.sin(Math.PI * progreso)
            NumberAnimation on progreso {
                from: 0
                to: 1
                duration: mv.duracion
                easing.type: Easing.InOutCubic
                running: true
                onFinished: { mv.aterrizo(); mv.destroy(); }
            }
        }
    }

    // Las dos cartas del asiento vuelan al mazo (o al dealer) y desaparecen.
    function retirarse(nombre) {
        var i = indiceDe(nombre);
        var it = i < 0 ? null : asientos.itemAt(i);
        if (!it) return;
        var destino = centroOrigen();
        var tam = cartaComunTam();
        var propio = nombre === miNombreJugador && slotsPropios;
        for (var k = 0; k < 2; k++) {
            var slot = propio ? slotsPropios[k] : null;
            var o = slot ? { x: slot.x + slot.w / 2, y: slot.y + slot.h / 2 }
                         : it.asiento.centroMiniCarta(k, mesa);
            var w0 = slot ? slot.w : it.asiento.anchoMiniCarta;
            var h0 = slot ? slot.h : it.asiento.altoMiniCarta;
            var g0 = slot ? 0 : (k - 0.5) * it.asiento.giroMiniCarta;
            cartasReparto.lanzar(o.x, o.y, destino.x, destino.y, w0, h0, tam.w * 0.7, tam.h * 0.7,
                                 -g0 + 90 * (k - 0.5), k * ms(60), ms(300), reversoActivo(),
                                 "fold:" + nombre, k);
        }
        foldLanzado(nombre);
    }

    function marcarAllIn(nombre) {
        if (mesa.allIns.indexOf(nombre) >= 0) return;
        mesa.allIns = mesa.allIns.concat([nombre]);
    }
    function temblar() { animTemblor.restart(); }

    // Cinta no bloqueante: entra deslizando, se queda un momento y se apaga. Dorada
    // al ganar, roja en el all-in, sobria al perder. tipo: "allin" | "ganar" |
    // "perder" | "eliminado".
    function mostrarBanda(texto, tipo) {
        banda.tipo = tipo;
        banda.texto = texto;
        // Quién gana (o pierde) se tiene que poder leer aunque te despistes.
        banda.retencionMs = (tipo === "ganar" || tipo === "perder") ? 4500 : tipo === "eliminado" ? 2600 : 1800;
        animBanda.restart();
    }

    // Un all-in: fichas al bote (todas las que da la escala), aro pulsante en el
    // asiento, banda y, si es grande (>= la mitad del bote o de la pila media), temblor.
    function anunciarAllIn(nombre, cantidad) {
        lanzarFichas(nombre, cantidad);
        avisarAllIn(nombre, cantidad, true);
    }
    // El aviso solo (aro, banda, temblor si es grande, señal para el sonido): en la partida real
    // las fichas ya salieron con la ACCION, y una ciega que deja a cero solo marca el aro
    // ("conBanda" false: no se anuncia un all-in que nadie ha elegido).
    function avisarAllIn(nombre, cantidad, conBanda) {
        var pila = fichasReferencia();
        var grande = cantidad >= 0.5 * Math.max(mesa.bote, pila);
        marcarAllIn(nombre);
        if (!conBanda) return;
        lanzarEfectoAllIn(nombre, "allin");
        mostrarBanda(Idioma.tf("banda_allin", [nombre]), "allin");
        if (grande) temblar();
        allInAnunciado(nombre, cantidad, grande);
    }
    // El efecto all-in de quien lo lleve puesto; sin él, nada. motivo: "allin" | "gana".
    function lanzarEfectoAllIn(nombre, motivo) {
        var i = indiceDe(nombre);
        var tema = i < 0 ? "" : Temporadas.temaSi(mesa.jugadores.get(i).efectoAllIn || "", "allin");
        var origen = centroAsiento(nombre);
        // En un empate gana el primero que llega: dos efectos a la vez no se leen.
        if (tema === "" || !origen || (efectoAllIn.activo && efectoAllIn.motivo === "gana")) return;
        efectoAllIn.disparar(tema, origen.x, origen.y, motivo);
    }
    // Aura de temporada: "lidera" quien tiene más fichas que nadie, "gana" quien cobra la mano.
    property var ganadoresMano: []
    readonly property string lider: {
        var mejor = -1, nombre = "";
        for (var i = 0; i < mesa.jugadores.count; i++) {
            var j = mesa.jugadores.get(i);
            var fichas = (parseInt(j.saldo) || 0) + (parseInt(j.apuesta) || 0);
            if (fichas > mejor) { mejor = fichas; nombre = j.nombre; }
            else if (fichas === mejor) nombre = "";
        }
        return nombre;
    }
    function fichasReferencia() {
        var suma = 0;
        var n = mesa.jugadores.count;
        for (var i = 0; i < n; i++) {
            var j = mesa.jugadores.get(i);
            suma += (parseInt(j.saldo) || 0) + (parseInt(j.apuesta) || 0);
        }
        return n > 0 ? suma / n : 0;
    }
    // Fin de mano: el ganador cobra. "participo" = el jugador propio seguía en la mano
    // (para decidir entre sonido de ganar y de perder).
    function anunciarGanador(nombre, premio, participo, combo) {
        anunciarGanadores([{ nombre: nombre, premio: premio }], 0, participo, combo);
    }
    // En el showdown llega un aviso POR GANADOR, y un empate son varios seguidos del mismo bote. Se
    // juntan un instante y se anuncian una vez: de uno en uno, cada cinta pisaba a la anterior y un
    // empate se leía «X gana». Si uno llega tarde, la cinta se corrige y solo cobra él.
    property var grupoBote: null   // { numBote, lista: [{nombre, premio}], anunciados, participo, combo }
    readonly property string textoCinta: banda.texto
    Timer { id: juntarGanadores; interval: 90; onTriggered: mesa.anunciarGrupo() }
    function anunciarGanadorBote(numBote, nombre, premio, participo, combo) {
        var g = mesa.grupoBote;
        if (g === null || g.numBote !== numBote || g.lista.some((x) => x.nombre === nombre)) {
            if (juntarGanadores.running) anunciarGrupo();
            g = { numBote: numBote, lista: [], anunciados: 0, participo: participo, combo: combo };
        }
        g.lista.push({ nombre: nombre, premio: premio });
        mesa.grupoBote = g;
        juntarGanadores.restart();
    }
    function anunciarGrupo() {
        juntarGanadores.stop();
        var g = mesa.grupoBote;
        if (g === null || g.anunciados === g.lista.length) return;
        var antes = g.anunciados;
        g.anunciados = g.lista.length;
        anunciarGanadores(g.lista, antes, g.participo, g.combo);
    }
    function olvidarGrupo() { juntarGanadores.stop(); mesa.grupoBote = null; }
    // lista: los que se reparten un bote; los "yaAnunciados" primeros ya cobraron.
    function anunciarGanadores(lista, yaAnunciados, participo, combo) {
        var nuevos = lista.slice(yaAnunciados);
        var mio = lista.find((x) => x.nombre === mesa.miNombreJugador);
        for (var i = 0; i < nuevos.length; i++) {
            var nombre = nuevos[i].nombre;
            if (mesa.ganadoresMano.indexOf(nombre) < 0) mesa.ganadoresMano = mesa.ganadoresMano.concat([nombre]);
            if (mesa.allIns.indexOf(nombre) >= 0) lanzarEfectoAllIn(nombre, "gana");
        }
        cobrarBote(nuevos);
        var texto = lista.length > 1 ? textoEmpate(lista, mio)
                  : mio ? Idioma.tf("banda_ganas", [Idioma.num(mio.premio)])
                  : Idioma.tf("banda_gana_otro", [lista[0].nombre, Idioma.num(lista[0].premio)]);
        mostrarBanda(texto + (combo ? "   ·   " + combo : ""), mio ? "ganar" : "perder");
        // Un sonido por bote: en un empate propio sonaban a la vez el de perder y el de ganar.
        if (yaAnunciados === 0)
            ganadorAnunciado((mio || lista[0]).nombre, mio !== undefined, (mio || lista[0]).premio, participo);
    }
    function textoEmpate(lista, mio) {
        var otros = lista.filter((x) => x !== mio).map((x) => x.nombre);
        // Con muchos, los nombres no caben: se dice cuántos son.
        if (mio) return otros.length > 2 ? Idioma.tf("banda_empatas_varios", [lista.length, Idioma.num(mio.premio)])
                                         : Idioma.tf("banda_empatas", [Idioma.lista(otros), Idioma.num(mio.premio)]);
        return otros.length > 3 ? Idioma.tf("banda_empate_varios", [lista.length, Idioma.num(premioComun(lista))])
                                : Idioma.tf("banda_empate", [Idioma.lista(otros), Idioma.num(premioComun(lista))]);
    }
    // Lo que se lleva cada uno: las fichas sueltas que no se pueden dividir van al primero.
    function premioComun(lista) { return Math.min.apply(null, lista.map((x) => x.premio)); }
    // ── Showdown sobre la misma mesa ─────────────────────────────────────────────
    // muestras: nombre -> {cartas: [c1, c2], combo: "Pareja", ganador: bool}. Quien está
    // aquí enseña su mano (avatar mínimo + cartas grandes + combinación). "mejoresGanadora"
    // son los códigos de las 5 cartas de la mano ganadora: en la mesa y en los asientos se
    // resaltan y el resto se atenúa.
    property var muestras: ({})
    property var mejoresGanadora: []
    // Botes del showdown, para las etiquetas compactas: [{numBote, cantidad,
    // participantes: [{nombre, aporte}], ganador, premio, ganadores: [{nombre, premio}]}]. Al pulsar una se ven los detalles.
    property var botesShowdown: []
    property int botePulsado: -1

    // Fase 1 del showdown (a la vez para todos los que muestran por obligación): el avatar se
    // encoge y las cartas crecen, aún boca abajo.
    function prepararShowdown(nombres) {
        var m = Object.assign({}, mesa.muestras);
        for (var i = 0; i < nombres.length; i++)
            if (!m[nombres[i]]) m[nombres[i]] = { cartas: [], combo: "", ganador: false, revelada: false };
        mesa.muestras = m;
    }
    // Fase 2: se revelan de uno en uno, en orden de apuesta (lo decide quien llama).
    function revelarMano(nombre, cartas, combo) {
        var m = Object.assign({}, mesa.muestras);
        m[nombre] = Object.assign({ ganador: false }, m[nombre] || {}, { cartas: cartas, combo: combo || "", revelada: true });
        mesa.muestras = m;
    }
    // Actualiza solo los nombres de combinación (p. ej. al salir el río en un runout).
    function actualizarCombos(combos) {
        var m = Object.assign({}, mesa.muestras);
        for (var k in combos) if (m[k]) m[k] = Object.assign({}, m[k], { combo: combos[k] });
        mesa.muestras = m;
    }
    // Quien enseña por decisión propia (retirado, ganador sin showdown): no influye en el
    // resultado, así que se prepara y se revela sin esperar al orden del showdown.
    function mostrarManos(lista) {
        var m = Object.assign({}, mesa.muestras);
        for (var i = 0; i < lista.length; i++) {
            var e = lista[i];
            m[e.nombre] = { cartas: e.cartas, combo: e.combo || "", ganador: !!e.ganador, revelada: true };
        }
        mesa.muestras = m;
    }
    // Bug real (2026-09-30, "sin animación de empate", mismo arreglo que
    // escritorio): el servidor manda un GANADOR_BOTE por CADA ganador de un
    // empate -- esta función se llama una vez por cabeza. Antes apagaba a
    // todos los demás en cada llamada, así que con un empate solo quedaba
    // resaltado el último en llegar. Ahora acumula (enciende, nunca apaga;
    // eso lo hace recogerCartas()/reiniciarSinAnimar() al empezar la mano
    // siguiente) y hace lo mismo con "mejores", por el mismo motivo y
    // porque un jugador puede ganar varios botes con combinaciones
    // distintas en la misma mano.
    function marcarGanador(nombre, mejores) {
        var m = Object.assign({}, mesa.muestras);
        if (m[nombre]) m[nombre] = Object.assign({}, m[nombre], { ganador: true });
        mesa.muestras = m;
        var combinadas = mesa.mejoresGanadora.slice();
        for (var i = 0; i < (mejores || []).length; i++) {
            if (combinadas.indexOf(mejores[i]) < 0) combinadas.push(mejores[i]);
        }
        mesa.mejoresGanadora = combinadas;
    }
    // Limpia el showdown y el estado de la mano SIN animar (mano nueva con las animaciones apagadas,
    // o tras reconectar/resincronizar): los asientos vuelven a su aspecto normal de golpe.
    function reiniciarSinAnimar() {
        mesa.muestras = ({});
        mesa.olvidarGrupo();
        mesa.ganadoresMano = [];
        mesa.mejoresGanadora = [];
        mesa.botesShowdown = [];
        mesa.botePulsado = -1;
        mesa.allIns = [];
        mesa.sinCartas = false;
        mesa.conCartas = [];
        mesa.repartiendo = false;
        mesa.repartidas = ({});
        for (var h = 0; h < 5; h++) { var hc = huecosComunitarias.itemAt(h); if (hc) hc.vaciado = hc.mostrado === ""; }
    }

    // Fin de mano: TODAS las cartas de los asientos (reveladas o no, y las propias) vuelven al
    // dealer (o al mazo) y los asientos vuelven a la normalidad. Las comunitarias se voltean y
    // vuelven solas cuando cartasMesa se vacía (ver los huecos). Después Main.qml/el banco rota los
    // marcadores (dealerNombre/sbNombre/bbNombre) y empieza la mano siguiente.
    function recogerCartas() {
        var destino = centroOrigen();
        var tam = cartaComunTam();
        var hubo = false;
        for (var i = 0; i < mesa.jugadores.count; i++) {
            var nombre = mesa.jugadores.get(i).nombre;
            var it = asientos.itemAt(i);
            if (!it) continue;
            var propio = nombre === miNombreJugador;
            var conMiniCartas = !propio && retirados.indexOf(nombre) < 0 && eliminados.indexOf(nombre) < 0;
            var conSlots = propio && mesa.misCartasVisibles > 0;
            if (propio ? !conSlots : !mesa.muestras[nombre] && !conMiniCartas) continue;
            for (var k = 0; k < 2; k++) {
                var slot = conSlots ? slotsPropios[k] : null;
                var o = slot ? { x: slot.x + slot.w / 2, y: slot.y + slot.h / 2 }
                             : it.asiento.centroMiniCarta(k, mesa);
                var w0 = slot ? slot.w : it.asiento.anchoMiniCarta;
                var h0 = slot ? slot.h : it.asiento.altoMiniCarta;
                cartasReparto.lanzar(o.x, o.y, destino.x, destino.y, w0, h0, tam.w * 0.7, tam.h * 0.7,
                                     90 * (k - 0.5), k * ms(50), ms(340), reversoActivo(),
                                     "recoge:" + nombre, k);
                hubo = true;
            }
        }
        mesa.muestras = ({});
        mesa.olvidarGrupo();
        mesa.ganadoresMano = [];
        mesa.mejoresGanadora = [];
        mesa.botesShowdown = [];
        mesa.botePulsado = -1;
        mesa.sinCartas = true;
        // Para el sonido: las de los asientos vuelan ya y las comunitarias (que primero se voltean)
        // un poco después; un solo evento que abarca las dos.
        var comunes = 0;
        for (var h = 0; h < 5; h++) { var hc = huecosComunitarias.itemAt(h); if (hc && hc.mostrado !== "") comunes++; }
        var total = (hubo ? 2 * Math.max(1, Math.round(mesa.jugadores.count / 2)) : 0) + comunes;
        if (hubo || comunes > 0) cartasRecogidas(Math.max(1, total), Math.round(ms(760)));
        return hubo;
    }

    function anunciarEliminado(nombre) {
        if (mesa.eliminados.indexOf(nombre) < 0) mesa.eliminados = mesa.eliminados.concat([nombre]);
        mostrarBanda(Idioma.tf("banda_eliminado", [nombre]), "eliminado");
        eliminadoAnunciado(nombre, nombre === mesa.miNombreJugador);
    }

    // Reparte la mano: "orden" son los nombres en el orden real (empezando por la
    // ciega pequeña), dos vueltas. Las mini-cartas de cada asiento se destapan según
    // aterriza cada carta voladora.
    function repartirMano(orden) {
        if (repartiendo) return false;
        // Sin reparto animado (no se sabe quién juega, o no hay animación), los asientos NO pueden
        // quedarse sin mini-cartas (sinCartas lo deja la recogida de la mano anterior): se ven todas.
        if (!animar || orden.length === 0) {
            sinCartas = false;
            conCartas = [];
            return false;
        }
        var total = orden.length * 2;
        var duracion = ms(duracionReparto);
        var vuelo = ms(vueloCartaReparto);
        var paso = total > 1 ? Math.max(0, (duracion - vuelo) / (total - 1)) : 0;
        var origen = centroOrigen();
        var tamComun = cartaComunTam();
        mostrarPilaDealer(duracion + vuelo);
        repartidas = ({});
        allIns = [];
        sinCartas = false;
        conCartas = orden.slice();
        for (var h = 0; h < 5; h++) { var hc = huecosComunitarias.itemAt(h); if (hc) hc.vaciado = true; }
        repartiendo = true;
        var lanzadas = 0;
        for (var ronda = 0; ronda < 2; ronda++) {
            for (var k = 0; k < orden.length; k++) {
                var nombre = orden[k];
                var i = indiceDe(nombre);
                var it = i < 0 ? null : asientos.itemAt(i);
                if (!it) continue;
                var slot = nombre === miNombreJugador && slotsPropios ? slotsPropios[ronda] : null;
                var propio = slot !== null;
                var destino = propio
                    ? { x: slot.x + slot.w / 2, y: slot.y + slot.h / 2 }
                    : it.asiento.centroMiniCarta(ronda, mesa);
                var w1 = propio ? slot.w : it.asiento.anchoMiniCarta;
                var h1 = propio ? slot.h : it.asiento.altoMiniCarta;
                var giro = propio ? 0 : (ronda - 0.5) * it.asiento.giroMiniCarta;
                if (cartasReparto.lanzar(origen.x, origen.y, destino.x, destino.y,
                                         tamComun.w, tamComun.h, w1, h1, giro,
                                         (ronda * orden.length + k) * paso, vuelo,
                                         reversoActivo(), nombre, ronda))
                    lanzadas++;
            }
        }
        if (lanzadas === 0) {
            repartiendo = false;
            sinCartas = false;
            conCartas = [];
            return false;
        }
        repartoIniciado(lanzadas, Math.round(duracion));
        // Red de seguridad: si por lo que sea alguna carta no aterriza, los asientos
        // NO se quedan sin mini-cartas.
        seguridadReparto.interval = Math.round(duracion + vuelo + 1200);
        seguridadReparto.restart();
        return true;
    }

    // Tamaño de una comunitaria: el mazo y las voladoras miden igual.
    function huecoAt(i) { return huecosComunitarias.itemAt(i); }
    function cartaComunTam() { return { w: mesa.anchoComun, h: mesa.altoComun }; }

    function terminarReparto() {
        seguridadReparto.stop();
        repartiendo = false;
        repartoTerminado();
    }

    Timer {
        id: seguridadReparto
        onTriggered: if (mesa.repartiendo) mesa.terminarReparto()
    }

    // ── Paño, canto y tiempo ─────────────────────────────────────────────
    Tapete {
        // Más ancho que la mesa si hay una columna al lado: el paño sigue por debajo.
        width: parent.width + mesa.extraDerecha
        height: parent.height
        preset: mesa.tapete
        bordePreset: mesa.tapeteBorde
        fotoBase64: mesa.fotoTapete
        elipse: true
        centro: mesa.centroPano
        radios: mesa.radiosPano
        animado: mesa.animar && mesa.visible
        // Entre las comunitarias y tus cartas: lo que se ve del paño con la mano en marcha.
        centroEmblema: Qt.point(mesa.width / 2, mesa.yComunes + mesa.altoComun / 2)
        altoEmblema: mesa.altoComun * 1.9
    }
    ArcoTiempo {
        // Solo la franja donde se ve el arco: pintar la pantalla entera en cada
        // tic del reloj sería tirar batería.
        readonly property real corte: mesa.height * 0.24
        y: corte
        width: mesa.width
        height: mesa.height * 0.62
        centroPano: Qt.point(mesa.centroPano.x, mesa.centroPano.y - corte)
        radiosPano: mesa.radiosPano
        inicioMs: mesa.inicioTurnoMs
        plazoMs: mesa.plazoTurnoMs
        visible: mesa.tuTurno
    }

    // Efecto all-in de temporada: sobre el paño, bajo las cartas y los asientos.
    EfectoAllIn {
        id: efectoAllIn
        anchors.fill: parent
        elipse: true
        centro: mesa.centroPano
        radios: mesa.radiosPano
    }

    // ── Comunitarias ─────────────────────────────────────────────────────
    Row {
        id: filaComunitarias
        x: (mesa.width - width) / 2
        y: mesa.yComunes
        spacing: 8 * mesa.u * mesa.holgura
        Repeater {
            id: huecosComunitarias
            model: 5
            delegate: Item {
                id: hueco
                required property int index
                readonly property string objetivo: index < mesa.cartasMesa.length ? mesa.cartasMesa[index] : ""
                property string mostrado: ""
                // Sitio vacío: aún no hay carta, o ya volvió al dealer.
                property bool vaciado: true
                readonly property bool enGanadora: mostrado !== "" && mesa.mejoresGanadora.indexOf(mostrado) >= 0
                // El halo de una ganadora no puede quedar bajo la carta vecina.
                z: enGanadora ? 1 : 0
                width: mesa.anchoComun
                height: mesa.altoComun
                Component.onCompleted: { mostrado = objetivo; vaciado = objetivo === ""; }
                onObjetivoChanged: {
                    if (objetivo === "" && mostrado !== "") {
                        llegada.stop();
                        volar.visible = false;
                        volteo.restart();
                    } else if (objetivo !== "" && mostrado === "" && mesa.animar) {
                        // Carta nueva: sale del origen, aterriza boca abajo y se voltea.
                        volteo.stop();
                        giro.angle = 0;
                        llegada.restart();
                    } else {
                        llegada.stop();
                        volar.visible = false;
                        volteo.stop();
                        giro.angle = 0;
                        vaciado = objetivo === "";
                        mostrado = objetivo;
                    }
                }
                // El sitio: un rebaje en el paño. Con negro y blanco translúcidos vale
                // para cualquier color, madera o foto.
                Rectangle {
                    anchors.fill: parent
                    radius: Math.max(3, width * 0.085)
                    color: Qt.rgba(0, 0, 0, 0.17)
                    border.width: Math.max(1, mesa.u)
                    border.color: Qt.rgba(1, 1, 1, 0.17)
                }
                Carta {
                    id: volar
                    visible: false
                    z: 5
                    width: hueco.width
                    height: hueco.height
                    reversoSkin: mesa.reversoActivo()
                }
                SequentialAnimation {
                    id: llegada
                    // Orden dentro del reparto de esta calle: 0 para la primera nueva.
                    PauseAnimation { duration: Math.max(0, hueco.index - mesa.longitudPrevia) * mesa.ms(mesa.escalonComunitarias) }
                    ScriptAction {
                        script: {
                            var o = mesa.centroOrigen();
                            var p = hueco.mapFromItem(mesa, o.x, o.y);
                            volar.x = p.x - volar.width / 2;
                            volar.y = p.y - volar.height / 2;
                            volar.rotation = -14;
                            volar.scale = 0.7;
                            volar.visible = true;
                        }
                    }
                    ParallelAnimation {
                        NumberAnimation { target: volar; property: "x"; to: 0; duration: mesa.ms(mesa.vueloComunitaria); easing.type: Easing.OutCubic }
                        NumberAnimation { target: volar; property: "y"; to: 0; duration: mesa.ms(mesa.vueloComunitaria); easing.type: Easing.OutCubic }
                        NumberAnimation { target: volar; property: "scale"; to: 1; duration: mesa.ms(mesa.vueloComunitaria); easing.type: Easing.OutCubic }
                        NumberAnimation { target: volar; property: "rotation"; to: 0; duration: mesa.ms(mesa.vueloComunitaria); easing.type: Easing.OutCubic }
                    }
                    ScriptAction { script: { volar.visible = false; hueco.vaciado = false; } }
                    NumberAnimation { target: giro; property: "angle"; to: 90; duration: mesa.ms(110); easing.type: Easing.InQuad }
                    ScriptAction { script: hueco.mostrado = hueco.objetivo }
                    NumberAnimation { target: giro; property: "angle"; to: 0; duration: mesa.ms(110); easing.type: Easing.OutQuad }
                }
                function volverAlOrigen() {
                    hueco.vaciado = true;
                    if (!mesa.animar) return;
                    var c = hueco.mapToItem(mesa, hueco.width / 2, hueco.height / 2);
                    var o = mesa.centroOrigen();
                    var t = mesa.cartaComunTam();
                    cartasReparto.lanzar(c.x, c.y, o.x, o.y, t.w, t.h, t.w * 0.7, t.h * 0.7, 0,
                                         0, mesa.ms(340), mesa.reversoActivo(), "mesa:" + hueco.index, hueco.index);
                }
                Carta {
                    id: cartaHueco
                    width: hueco.width
                    height: hueco.height
                    visible: !hueco.vaciado
                    codigo: hueco.mostrado
                    reversoSkin: mesa.reversoActivo()
                    apagada: mesa.mejoresGanadora.length > 0 && hueco.mostrado !== "" && !hueco.enGanadora
                    // Las de la mano ganadora se levantan un poco del paño.
                    y: hueco.enGanadora ? -5 * mesa.u : 0
                    Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    transform: Rotation {
                        id: giro
                        origin.x: cartaHueco.width / 2
                        origin.y: cartaHueco.height / 2
                        axis { x: 0; y: 1; z: 0 }
                        angle: 0
                    }
                    BrilloCarta {
                        anchors.fill: parent
                        radio: cartaHueco.radius
                        visible: hueco.enGanadora
                        animando: mesa.animar
                        velocidad: mesa.velocidad
                    }
                }
                SequentialAnimation {
                    id: volteo
                    PauseAnimation { duration: hueco.index * 70 }
                    NumberAnimation { target: giro; property: "angle"; to: 90; duration: 130; easing.type: Easing.InQuad }
                    ScriptAction { script: hueco.mostrado = "" }
                    NumberAnimation { target: giro; property: "angle"; to: 0; duration: 130; easing.type: Easing.OutQuad }
                    ScriptAction { script: hueco.volverAlOrigen() }
                }
            }
        }
    }

    // ── Bote ─────────────────────────────────────────────────────────────
    component Pastilla: Rectangle {
        id: pastilla
        property int cantidad: 0
        property string texto: Idioma.num(cantidad)
        property real letra: 13 * mesa.u
        width: filaPastilla.width + letra * 1.5
        height: letra * 1.75
        radius: height / 2
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#2A1810" }
            GradientStop { position: 1.0; color: "#0D0604" }
        }
        border.width: Math.max(1, 1.2 * mesa.u)
        border.color: Tema.conAlfa(Qt.lighter(Tema.colorAccent, 1.15), 0.75)
        Row {
            id: filaPastilla
            anchors.centerIn: parent
            spacing: pastilla.letra * 0.35
            IconoFicha {
                width: pastilla.letra * 0.95
                height: width
                anchors.verticalCenter: parent.verticalCenter
                colorFicha: "#EDB557"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: pastilla.texto
                color: "#F6D08A"
                font.pixelSize: pastilla.letra
                font.bold: true
                font.family: Tema.fuenteElegante
            }
        }
    }
    Pastilla {
        id: filaBote
        // El número del bote corre hasta el valor nuevo y la pastilla da un golpe.
        property real corrido: mesa.boteVisible
        Behavior on corrido { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        letra: 17.5 * mesa.u * mesa.holgura
        texto: Idioma.tf("mesa_bote", [Idioma.num(corrido)])
        x: (mesa.width - width) / 2
        y: mesa.yBote - height / 2
        opacity: (banda.visible && banda.esResultado) || mesa.cobrando ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 3 * mesa.u
            radius: height / 2
            color: "transparent"
            border.width: Math.max(0.8, 0.8 * mesa.u)
            border.color: Tema.conAlfa(Tema.colorAccent, 0.35)
        }
        SequentialAnimation {
            id: golpeBote
            NumberAnimation { target: filaBote; property: "scale"; to: 1.10; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: filaBote; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack }
        }
    }
    onBoteVisibleChanged: if (mesa.animar && boteVisible > 0) golpeBote.restart()

    // Tu jugada, bajo las comunitarias. Cede el sitio a los botes del showdown.
    Superficie {
        id: placaJugada
        readonly property bool hay: mesa.miJugada !== "" && !mesa.cartasOcultas && mesa.misCartasVisibles === 2
                                    && mesa.botesShowdown.length <= 1
        width: textoJugada.implicitWidth + 26 * mesa.u
        height: 25 * mesa.u * Math.min(1.2, mesa.holgura)
        radio: height / 2
        separacion: 1.5
        sombra: false
        x: (mesa.width - width) / 2
        y: mesa.yJugada - height / 2
        opacity: hay ? (mesa.meRetire ? 0.55 : 1) : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Text {
            id: textoJugada
            anchors.centerIn: parent
            text: mesa.miJugada
            color: Tema.colorTexto
            font.pixelSize: 15.5 * mesa.u * Math.min(1.2, mesa.holgura)
            font.bold: true
            font.family: Tema.fuenteElegante
        }
    }
    // Botes del showdown (principal y secundarios), solo si hay más de uno: al
    // pulsar una etiqueta salen los detalles.
    Row {
        x: (mesa.width - width) / 2
        y: mesa.yJugada - height / 2
        z: 6
        spacing: 8 * mesa.u
        visible: mesa.botesShowdown.length > 1
        Repeater {
            model: mesa.botesShowdown
            delegate: BotonContorno {
                required property var modelData
                required property int index
                implicitHeight: Math.max(Tema.tamanoMinTactil * 0.8, 30 * mesa.u)
                padding: 4 * mesa.u
                tamanoTexto: 13 * mesa.u
                radioBorde: 99
                activo: mesa.botePulsado === index
                text: modelData.numBote === 0 ? Idioma.tf("bote_etiqueta_principal", [Idioma.num(modelData.cantidad)])
                                              : Idioma.tf("bote_etiqueta_side", [modelData.numBote, Idioma.num(modelData.cantidad)])
                onClicked: mesa.botePulsado = mesa.botePulsado === index ? -1 : index
            }
        }
    }

    // ── Asientos y apuestas ──────────────────────────────────────────────
    Repeater {
        id: asientos
        model: mesa.jugadores
        delegate: Item {
            id: posicionador
            required property string nombre
            required property string saldo
            required property string apuesta
            required property int partidasGanadas
            required property int accountId
            required property bool tieneMarcoBasico
            required property string textura
            required property string efecto
            required property string decoracionLateral1
            required property string decoracionLateral2
            required property string decoracionSuperior
            required property string acabadoLateral1
            required property string acabadoLateral2
            required property string acabadoSuperior
            required property int index

            property alias asiento: asientoReal
            readonly property bool esPropio: mesa.sentado && nombre === mesa.miNombreJugador
            // Orden relativo a ti, para que los rivales salgan en el sentido real de
            // la mesa empezando por tu izquierda.
            readonly property int turno: mesa.jugadores.count > 0
                ? (index - mesa.miIndice + mesa.jugadores.count) % mesa.jugadores.count : 0
            readonly property var sitio: mesa.sitioRival(mesa.sentado ? turno - 1 : turno, mesa.rivales)
            readonly property var muestra: mesa.muestras[nombre] !== undefined ? mesa.muestras[nombre] : null
            z: esPropio ? 3 : muestra !== null ? 4 : 2

            x: esPropio ? 170 * mesa.u : Math.max(2, Math.min(mesa.width - width - 2, sitio.x - width / 2))
            y: esPropio ? mesa.height - height - 9 * mesa.u : sitio.y
            width: asientoReal.width
            height: asientoReal.height

            Asiento {
                id: asientoReal
                u: posicionador.esPropio ? mesa.u : mesa.uAsiento
                nombre: posicionador.nombre
                saldo: posicionador.saldo
                partidasGanadas: posicionador.partidasGanadas
                accountId: posicionador.accountId
                tieneMarcoBasico: posicionador.tieneMarcoBasico
                textura: posicionador.textura
                efecto: posicionador.efecto
                decoracionLateral1: posicionador.decoracionLateral1
                decoracionLateral2: posicionador.decoracionLateral2
                decoracionSuperior: posicionador.decoracionSuperior
                acabadoLateral1: posicionador.acabadoLateral1
                acabadoLateral2: posicionador.acabadoLateral2
                acabadoSuperior: posicionador.acabadoSuperior
                activo: posicionador.nombre === mesa.turnoNombre
                fraccionTiempo: activo ? mesa.fraccionTiempo : 1.0
                retirado: mesa.retirados.indexOf(posicionador.nombre) !== -1
                esDealer: posicionador.nombre === mesa.dealerMostrado
                esSb: posicionador.nombre === mesa.sbMostrado
                esBb: posicionador.nombre === mesa.bbMostrado
                esPropio: posicionador.esPropio
                espejo: !posicionador.esPropio && posicionador.sitio.lado > 0
                estado: mesa.miEstado
                reversoActivo: mesa.reversoActivo()
                muestra: posicionador.muestra
                allIn: mesa.allIns.indexOf(posicionador.nombre) >= 0
                aura: mesa.ganadoresMano.indexOf(posicionador.nombre) >= 0 ? "gana" : mesa.lider === posicionador.nombre ? "lidera" : ""
                eliminado: mesa.eliminados.indexOf(posicionador.nombre) >= 0
                animando: mesa.animar
                resaltadas: mesa.mejoresGanadora
                velocidad: mesa.velocidad
                cartasVisibles: mesa.repartiendo ? (mesa.repartidas[posicionador.nombre] || 0)
                                : (mesa.sinCartas || mesa.eliminados.indexOf(posicionador.nombre) >= 0 ? 0
                                   : (mesa.conCartas.length === 0 || mesa.conCartas.indexOf(posicionador.nombre) >= 0 ? 2 : 0))
            }
            MouseArea {
                anchors.fill: parent
                enabled: !posicionador.esPropio && posicionador.accountId > 0
                visible: enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: mesa.verJugador(posicionador.accountId)
            }
            // Lo que lleva apostado en esta calle.
            Pastilla {
                readonly property var p: posicionador.esPropio
                    ? { x: 292 * mesa.u, y: mesa.height - 79 * mesa.u } : mesa.sitioApuesta(posicionador.sitio)
                cantidad: mesa.apuestaDeCalle(posicionador.nombre, posicionador.apuesta)
                letra: 13.5 * (posicionador.esPropio ? mesa.u : mesa.uAsiento)
                x: p.x - posicionador.x - width / 2
                y: p.y - posicionador.y - height / 2
                readonly property bool hay: cantidad > 0 && posicionador.muestra === null && !mesa.cobrando
                visible: opacity > 0
                opacity: hay ? 1 : 0
                scale: hay ? 1 : 0.6
                Behavior on opacity { NumberAnimation { duration: 170 } }
                Behavior on scale { NumberAnimation { duration: 210; easing.type: Easing.OutBack } }
            }
        }
    }

    // ── Tus cartas ───────────────────────────────────────────────────────
    // Grandes y en el centro. Nacen boca abajo según aterrizan y se voltean,
    // escalonadas. No se van al retirarte (se apagan): la estimación sigue.
    Repeater {
        model: 2
        delegate: Carta {
            id: cartaPropia
            required property int index
            readonly property var hueco: mesa.slotsPropios[index]
            readonly property bool aLaVista: index < mesa.misCartasVisibles
            readonly property string real_: index === 0 ? mesa.miCarta1 : mesa.miCarta2
            readonly property string objetivo: aLaVista && !mesa.cartasOcultas ? real_ : ""
            property string mostrado: ""
            property bool listo: false
            Component.onCompleted: { mostrado = objetivo; listo = true; }
            onObjetivoChanged: {
                if (!listo) return;
                // Se voltea en los dos sentidos (al repartir y al ocultarlas).
                if (objetivo !== mostrado && mesa.animar && aLaVista) volteoPropia.restart();
                else { volteoPropia.stop(); giroPropia.angle = 0; mostrado = objetivo; }
            }
            readonly property bool enseño: mesa.muestras[mesa.miNombreJugador] !== undefined
            readonly property bool gana: enseño && mesa.mejoresGanadora.length > 0 && mostrado !== "" && mesa.mejoresGanadora.indexOf(mostrado) >= 0
            codigo: mostrado
            propia: true
            apagada: mesa.meRetire || (enseño && mesa.mejoresGanadora.length > 0 && !gana && mostrado !== "")
            reversoSkin: mesa.reversoActivo()
            visible: aLaVista
            z: 3
            width: hueco.w
            height: hueco.h
            x: hueco.x
            y: hueco.y + (areaPropia.pressed ? 3 * mesa.u : gana ? -6 * mesa.u : 0)
            Behavior on y { enabled: cartaPropia.listo; NumberAnimation { duration: 170; easing.type: Easing.OutQuad } }
            transform: Rotation {
                id: giroPropia
                origin.x: cartaPropia.width / 2
                origin.y: cartaPropia.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: 0
            }
            SequentialAnimation {
                id: volteoPropia
                // Al repartir ya aterrizan una detrás de otra: la pausa es solo para cuando
                // se voltean las dos a la vez (ocultarlas o enseñarlas).
                PauseAnimation { duration: mesa.repartiendo ? 0 : mesa.ms(cartaPropia.index * 110) }
                NumberAnimation { target: giroPropia; property: "angle"; to: 90; duration: mesa.ms(130); easing.type: Easing.InQuad }
                ScriptAction { script: cartaPropia.mostrado = cartaPropia.objetivo }
                NumberAnimation { target: giroPropia; property: "angle"; to: 0; duration: mesa.ms(130); easing.type: Easing.OutQuad }
            }
            BrilloCarta {
                anchors.fill: parent
                radio: cartaPropia.radius
                visible: cartaPropia.gana
                animando: mesa.animar
                velocidad: mesa.velocidad
            }
            // Tocar tus cartas las oculta o las enseña (solo para ti).
            MouseArea {
                id: areaPropia
                anchors.fill: parent
                onClicked: mesa.alternarCartasOcultas()
            }
        }
    }

    // ── Avisos ───────────────────────────────────────────────────────────
    // Mini-mazo junto al dealer, solo mientras reparte.
    Item {
        id: pilaDealer
        z: 9
        enabled: false
        opacity: 0
        visible: opacity > 0
        width: mesa.anchoComun * 0.62
        height: mesa.altoComun * 0.62
        Repeater {
            model: 3
            delegate: Carta {
                required property int index
                width: pilaDealer.width
                height: pilaDealer.height
                x: index * 1.5 * mesa.u
                y: -index * 1.5 * mesa.u
                reversoSkin: mesa.reversoActivo()
            }
        }
        SequentialAnimation {
            id: animPila
            property real msVisible: 800
            NumberAnimation { target: pilaDealer; property: "opacity"; to: 1; duration: mesa.ms(120) }
            PauseAnimation { duration: animPila.msVisible }
            NumberAnimation { target: pilaDealer; property: "opacity"; to: 0; duration: mesa.ms(220) }
        }
    }

    // Detalle del bote pulsado: quién entró, cuánto puso y quién se lo lleva.
    Superficie {
        id: detalleBote
        readonly property var bote: mesa.botePulsado >= 0 && mesa.botePulsado < mesa.botesShowdown.length
                                    ? mesa.botesShowdown[mesa.botePulsado] : null
        readonly property var ganadores: bote === null ? [] : bote.ganadores ? bote.ganadores
                                         : bote.ganador !== "" ? [{ nombre: bote.ganador, premio: bote.premio }] : []
        tipo: "panel"
        radio: 12 * mesa.u
        visible: bote !== null
        z: 16
        width: Math.min(270 * mesa.u, mesa.width - 16 * mesa.u)
        height: contenidoDetalle.implicitHeight + 26 * mesa.u
        x: (mesa.width - width) / 2
        y: Math.max(4 * mesa.u, (mesa.height - height) / 2)
        Column {
            id: contenidoDetalle
            anchors.centerIn: parent
            width: parent.width - 30 * mesa.u
            spacing: 5 * mesa.u
            Text {
                text: !detalleBote.bote ? ""
                      : detalleBote.bote.numBote === 0 ? Idioma.tf("bote_detalle_principal", [Idioma.num(detalleBote.bote.cantidad)])
                      : Idioma.tf("bote_detalle_side", [detalleBote.bote.numBote, Idioma.num(detalleBote.bote.cantidad)])
                color: Tema.colorOroTexto
                font.bold: true
                font.pixelSize: 16 * mesa.u
                font.family: Tema.fuenteElegante
            }
            Repeater {
                model: detalleBote.bote ? detalleBote.bote.participantes : []
                delegate: Row {
                    id: filaPart
                    required property var modelData
                    readonly property bool gana: detalleBote.ganadores.some((x) => x.nombre === modelData.nombre)
                    width: contenidoDetalle.width
                    Text {
                        width: parent.width * 0.55
                        text: filaPart.modelData.nombre
                        color: filaPart.gana ? Tema.colorOroTexto : Tema.colorTexto
                        font.pixelSize: 14 * mesa.u
                        font.bold: filaPart.gana
                        font.family: Tema.fuenteElegante
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width * 0.45
                        horizontalAlignment: Text.AlignRight
                        text: Idioma.tf("bote_puso", [Idioma.num(filaPart.modelData.aporte)])
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * mesa.u
                        font.family: Tema.fuenteElegante
                    }
                }
            }
            Text {
                width: contenidoDetalle.width
                wrapMode: Text.Wrap
                visible: text !== ""
                text: detalleBote.ganadores.length > 1
                      ? Idioma.tf("bote_empate", [Idioma.lista(detalleBote.ganadores.map((x) => x.nombre)), Idioma.num(mesa.premioComun(detalleBote.ganadores))])
                      : detalleBote.ganadores.length === 1
                      ? Idioma.tf("bote_gana", [detalleBote.ganadores[0].nombre, Idioma.num(detalleBote.ganadores[0].premio)]) : ""
                color: Tema.colorOroTexto
                font.pixelSize: 14 * mesa.u
                font.bold: true
                font.family: Tema.fuenteElegante
            }
        }
        MouseArea { anchors.fill: parent; onClicked: mesa.botePulsado = -1 }
    }

    // La cinta: all-in, gana, pierde, eliminado. Ocupa el sitio del bote (que se
    // aparta cuando es el resultado de la mano).
    Item {
        id: banda
        property string tipo: "ganar"
        property string texto: ""
        property real retencionMs: 1800
        readonly property bool esResultado: tipo === "ganar" || tipo === "perder"
        readonly property bool metal: tipo === "ganar" || tipo === "allin"
        z: 20
        enabled: false
        opacity: 0
        visible: opacity > 0
        x: (mesa.width - width) / 2
        y: mesa.yBote - height / 2
        width: Math.min(mesa.width * 0.86, textoBanda.implicitWidth + 74 * mesa.u)
        height: 34 * mesa.u * Math.min(1.25, mesa.holgura)
        transform: Translate { id: deslizaBanda; x: 0 }

        Superficie {
            anchors.fill: parent
            radio: height / 2
            tipo: banda.metal ? "oro" : "placa"
            colorMetal: banda.tipo === "allin" ? Tema.colorPeligro : Tema.colorAccent
            colorHilo: banda.tipo === "eliminado" ? Tema.colorPeligroTexto : Tema.colorAccent
            fuerzaHilo: 0.8
        }
        readonly property color tinta: banda.tipo === "ganar" ? Tema.colorSobreOro : banda.tipo === "allin" ? "#FFFFFF"
                                      : banda.tipo === "eliminado" ? Tema.colorPeligroTexto : Tema.colorTexto
        Repeater {
            model: 2
            delegate: Rectangle {
                required property int index
                width: 7 * mesa.u
                height: width
                rotation: 45
                color: banda.metal ? banda.tinta : Tema.colorOroTexto
                y: (banda.height - height) / 2
                x: index === 0 ? 17 * mesa.u : banda.width - 17 * mesa.u - width
            }
        }
        Text {
            id: textoBanda
            anchors.centerIn: parent
            width: Math.min(implicitWidth, mesa.width * 0.86 - 70 * mesa.u)
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 9 * mesa.u
            text: banda.texto
            color: banda.tinta
            font.bold: true
            font.pixelSize: 17 * mesa.u * Math.min(1.25, mesa.holgura)
            font.family: Tema.fuenteElegante
        }
        SequentialAnimation {
            id: animBanda
            ScriptAction { script: { banda.opacity = 0; banda.scale = 0.86; deslizaBanda.x = -60 * mesa.u; } }
            ParallelAnimation {
                NumberAnimation { target: banda; property: "opacity"; to: 1; duration: mesa.ms(150) }
                NumberAnimation { target: banda; property: "scale"; to: 1; duration: mesa.ms(260); easing.type: Easing.OutBack }
                NumberAnimation { target: deslizaBanda; property: "x"; to: 0; duration: mesa.ms(240); easing.type: Easing.OutBack }
            }
            PauseAnimation { duration: mesa.ms(banda.retencionMs) }
            NumberAnimation { target: banda; property: "opacity"; to: 0; duration: mesa.ms(400) }
        }
    }

    // El temblor del all-in grande: mueve el contenido, no el Item (que tiene anclas).
    transform: Translate { id: temblor; x: 0 }
    SequentialAnimation {
        id: animTemblor
        NumberAnimation { target: temblor; property: "x"; to: 5 * mesa.u; duration: mesa.ms(35) }
        NumberAnimation { target: temblor; property: "x"; to: -5 * mesa.u; duration: mesa.ms(50) }
        NumberAnimation { target: temblor; property: "x"; to: 3 * mesa.u; duration: mesa.ms(45) }
        NumberAnimation { target: temblor; property: "x"; to: -2 * mesa.u; duration: mesa.ms(40) }
        NumberAnimation { target: temblor; property: "x"; to: 0; duration: mesa.ms(40) }
    }

    RepartoVolando {
        id: cartasReparto
        anchors.fill: parent
        z: 10
        onAterrizo: function(nombre, indice) {
            var r = Object.assign({}, mesa.repartidas);
            r[nombre] = (r[nombre] || 0) + 1;
            mesa.repartidas = r;
            if (nombre === mesa.miNombreJugador) mesa.cartaPropiaAterrizada(indice);
        }
        onTodasAterrizaron: if (mesa.repartiendo) mesa.terminarReparto()
    }

    FichasVolando {
        id: fichas
        anchors.fill: parent
        z: 10
        duracionVuelo: Math.round(mesa.ms(460))
        escalonado: Math.round(mesa.ms(50))
        onAterrizaron: {
            if (!mesa.cobrando) mesa.boteVisible = mesa.bote;
        }
    }
}
