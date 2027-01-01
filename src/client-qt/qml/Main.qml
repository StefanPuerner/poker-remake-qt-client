pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
// QtCore en vez de Qt.labs.settings (2026-09-10): el de labs está
// obsoleto y avisaba en cada arranque. Mismo backend -- comprobado con
// el runtime de Qt 6 que QtCore.Settings lee lo que escribió el viejo
// con la misma category, así que nadie pierde su sesión al actualizar.
// Existe desde Qt 6.5; el CI más viejo (Android) usa 6.7.3.
import QtCore
// SOLO para el brillo del botón activo del mini-riel de Personalizar
// (2026-09-02, "en el riel... en el artifact se simula un brillo desde
// el boton"). Nativo de Qt 6.5+ (viene con el propio módulo Quick, no
// hace falta enlazar nada nuevo en CMake) -- a diferencia del resto de
// "sombras baratas" del proyecto (Rectangle desplazado, sin blur real),
// aquí sí compensa: son como mucho 4 botones en pantalla a la vez, no
// una rejilla de decenas de tarjetas.
import QtQuick.Effects
// SoundEffect: sonidos de la mesa (BancoMezclas) y el aviso de "tu turno". Necesita el módulo
// qtmultimedia también en el kit de Android (ver cmake/ClientesQt.cmake).
import QtMultimedia
// Selector de foto de avatar (2026-10-02) -- ver el comentario gemelo en el
// Main.qml de escritorio (Storage Access Framework en Android, sin permisos
// nuevos para elegir una imagen ya existente).
import QtQuick.Dialogs

ApplicationWindow {
    id: ventana
    visible: true
    width: Screen.desktopAvailableWidth * 0.75
    height: Screen.desktopAvailableHeight * 0.85
    minimumWidth: 720
    minimumHeight: 480
    title: "PokerRemake"
    color: Tema.colorFondo
    Material.theme: Material.Dark
    Material.accent: Tema.colorAccent

    // Mismo motivo que escritorio (ver Main.qml de qml/): cualquier
    // TextField enfocado se quedaba con el foco indefinidamente si dejabas
    // de escribir y tocabas en otro sitio sin control propio, en vez de
    // perderlo (y cerrar el teclado en pantalla) como en cualquier
    // formulario normal. z explícito -- aquí no hay un único Rectangle
    // raíz que envuelva todas las pantallas como en escritorio, así que no
    // basta con ser "el primer hijo" para garantizar quedar debajo de
    // todo.
    Item {
        id: capturaFocoFondo
        anchors.fill: parent
        z: -1000
        focus: true
        MouseArea {
            anchors.fill: parent
            onClicked: capturaFocoFondo.forceActiveFocus()
        }
    }

    // Igual que en escritorio (ver Binding en el Main.qml de ahí), pero
    // atado al tamaño real de la ventana en vez de a un factor de zoom
    // manual — en un móvil la "ventana" YA es la pantalla completa (o el
    // recuadro que Hyprland le asigne en escritorio, da igual: se adapta
    // igual de bien a ambos casos porque solo mira su propio tamaño).
    Binding { target: Tema; property: "escala"; value: Math.min(ventana.width / 1040, ventana.height / 680) * Tema.zoomManual }

    // Zoom manual — la detección automática de DPI entre entornos de
    // escritorio de Linux no dio resultado (mismo portátil, mismo
    // Hyprland vs GNOME, tamaños distintos sin explicación fiable), así
    // que en vez de perseguir eso, control directo del usuario. "Ctrl+="
    // además de "Ctrl++" porque en la mayoría de teclados "+" pide Shift
    // y el atajo "sin Shift" (donde vive el "=") es el que de verdad se
    // pulsa sin pensar.
    Shortcut {
        sequences: ["Ctrl++", "Ctrl+="]
        onActivated: Tema.subirZoom()
    }
    Shortcut {
        sequence: "Ctrl+-"
        onActivated: Tema.bajarZoom()
    }
    Shortcut {
        sequence: "Ctrl+0"
        onActivated: Tema.reiniciarZoom()
    }

    // Pantalla completa -- el atajo nativo de cada sistema (StandardKey.
    // FullScreen: F11 en Windows/Linux, Ctrl+Meta+F en macOS) y el mismo
    // control en Ajustes. Al salir se vuelve a como estaba antes
    // (ventana normal o maximizada), no siempre a "normal". El botón de
    // maximizar/pantalla completa del propio sistema ya funcionaba: todo
    // escala con el tamaño de la ventana (ver Tema.escala).
    property int visibilidadAntesDePantallaCompleta: Window.Windowed
    /// Solo en la web: la pantalla completa la da el navegador (PaginaWeb.hpp).
    readonly property var navegador: typeof paginaWeb !== "undefined" ? paginaWeb : null
    function alternarPantallaCompleta() {
        if (ventana.navegador !== null) { ventana.navegador.alternarCompleta(); return; }
        if (ventana.visibility === Window.FullScreen) {
            ventana.visibility = ventana.visibilidadAntesDePantallaCompleta;
        } else {
            ventana.visibilidadAntesDePantallaCompleta =
                ventana.visibility === Window.Maximized ? Window.Maximized : Window.Windowed;
            ventana.visibility = Window.FullScreen;
        }
    }
    Shortcut {
        id: atajoPantallaCompleta
        sequence: "F11"
        onActivated: ventana.alternarPantallaCompleta()
    }

    FontLoader {
        id: cargadorFuenteElegante
        source: "qrc:/qt/qml/PokerQuick/assets/fonts/EBGaramond.ttf"
    }
    Binding { target: Tema; property: "fuenteElegante"; value: cargadorFuenteElegante.name }

    // ── Navegación + gesto de atrás (Parte 7 del plan, punto 3) ─────────────
    // Pantalla plana: "pantalla" dice cuál se ve. La Portada es el centro; todas las
    // páginas vuelven a ella. Desde la Portada solo se vuelve a Inicio (elegir cómo
    // entrar) de invitado o sin conexión: con cuenta no hay nada que elegir.
    // Lobby y Partida quedan fuera a propósito: abandonar pide confirmación.
    property string pantalla: "Inicio"
    readonly property var mapaAtras: ({
        "Login": "Inicio",
        "Registro": "Inicio",
        "Recuperar": "Login",
        "Codigo": "Portada",
        "Salas": "Portada",
        "Ranking": "Portada",
        "Torneos": "Portada",
        "Social": "Portada",
        "Tienda": "Portada",
        "Cuenta": "Portada",
        "CrearSala": "Portada",
        "Temporada": "Portada",
        "Fin": "Portada"
    })
    function atras() {
        if (pantalla === "Portada") { if (tokenSesion === "") pantalla = "Inicio"; return tokenSesion === ""; }
        if (pantalla === "Salas" && viendoGuardadas && !sesionOffline) { viendoGuardadas = false; return true; }
        if (pantalla === "CrearSala") { formularioSala.retroceder(); return true; }
        if (mapaAtras[pantalla] === undefined) return false;
        var destino = mapaAtras[pantalla];
        // Login y Registro abiertos desde dentro (invitado que quiere cuenta).
        if ((pantalla === "Login" || pantalla === "Registro") && nombreJugador !== "") destino = "Portada";
        pantalla = destino;
        return true;
    }
    property bool ajustesAbiertos: false
    /// La columna de jugada, historial y chat junto a la mesa.
    property bool panelPartidaAbierto: true
    // Modo offline (Torneos > Solitario) -- ver el comentario gemelo en
    // qml/Main.qml (escritorio).
    property bool modoOfflineActivo: false
    property bool sesionOffline: false

    // ── Torneos > Solitario (Fase 6, ver docs/plan-torneos-solitario.md) ──
    // Código del reto que se está jugando AHORA MISMO ("" si ninguno) --
    // puesto por el botón "Jugar" de cada tarjeta, leído por onFinDePartida
    // para saber si ese fin de partida corresponde a un reto (y si ganaste).
    // Transitorio, no persiste -- si la app se cierra a media partida, se
    // pierde igual que la propia partida.
    property string retoEnCurso: ""
    // Se incrementa cada vez que puede haber cambiado un guardado de reto
    // (guardar y salir, terminar, abandonar, empezar de cero): las tarjetas
    // de Torneos lo leen para volver a preguntar "¿hay partida guardada?".
    property int retosGuardadosRev: 0
    // Avisos (punto rojo): solicitudes de amistad pendientes y logros ya
    // conseguidos pero sin reclamar. Los pinta el riel (Social/Cuenta) y la
    // pestaña de cada pantalla.
    readonly property int solicitudesPendientes: modeloSolicitudes.count
    property int logrosPorReclamar: 0
    property string mensajeLogros: ""
    // CSV de retos ganados pero SIN reclamar todavía (persistido, ver
    // Settings más abajo) -- separado de "ya reclamado" (que vive en
    // logrosModel, viene del servidor) porque jugar un reto no necesita
    // conexión y reclamarlo sí (pedido explícito del usuario, 2026-09-12):
    // se puede ganar toda la escalera sin conexión y reclamar de golpe al
    // volver a tener servidor. Gestionado por retoGanadoPendiente()/
    // marcarRetoGanadoPendiente()/quitarRetoGanadoPendiente() más abajo --
    // nunca a mano.
    property string retosGanadosPendientesCsv: ""
    function retoGanadoPendiente(codigo) {
        return retosGanadosPendientesCsv.split(",").indexOf(codigo) !== -1;
    }
    function marcarRetoGanadoPendiente(codigo) {
        if (retoGanadoPendiente(codigo)) return;
        retosGanadosPendientesCsv = retosGanadosPendientesCsv === ""
            ? codigo : retosGanadosPendientesCsv + "," + codigo;
    }
    function quitarRetoGanadoPendiente(codigo) {
        retosGanadosPendientesCsv = retosGanadosPendientesCsv.split(",")
            .filter(function(c) { return c !== "" && c !== codigo; }).join(",");
    }
    // Desbloqueado server-side de verdad (ya reclamado en algún momento,
    // en esta sesión o en una anterior) -- a diferencia de
    // retoGanadoPendiente(), esto SÍ requiere haber tenido conexión alguna
    // vez para este logro. logrosModel ya se pide al iniciar sesión (ver
    // pedirDatosDeCuenta()) y se refresca al reclamar (onRetoReclamado).
    function retoLogroDesbloqueado(codigo) {
        for (var i = 0; i < logrosModel.count; i++) {
            var l = logrosModel.get(i);
            if (l.codigo === codigo) return !!l.desbloqueado;
        }
        return false;
    }
    // Disponible para JUGAR (no para reclamar): el primero siempre, los
    // demás en cuanto el anterior esté ganado -- pendiente de reclamar o ya
    // reclamado, cualquiera de los dos cuenta.
    function retoDisponible(codigoPredecesor) {
        return codigoPredecesor === "" || retoGanadoPendiente(codigoPredecesor)
               || retoLogroDesbloqueado(codigoPredecesor);
    }
    // La escalera entera -- un único sitio con todos los parámetros reales
    // de cada peldaño (los mismos que recibe iniciarPartidaLocal()) más lo
    // puramente decorativo (nombre/descripción). Los Tréboles de aquí son
    // SOLO para mostrarlos en la tarjeta -- el servidor nunca se fía de
    // este número, los vuelve a fijar él mismo (ver kRetosSolitario,
    // AccountManager.cpp); si algún día no coincidieran, ganaría siempre el
    // servidor. codigoPredecesor "" en el primero -- sin requisito.
    // rareza/xp: puramente decorativos, mismo criterio de arriba -- deben
    // coincidir con kCatalogoLogros (AccountManager.cpp) o el círculo
    // numerado de la tarjeta se pintaría de un color que no es el real.
    // reto_solitario_3 subió de plata a oro 2026-09-16 (iba con menos XP
    // que reto_solitario_4 pese a ser el primer "Experto" 1 contra 1 de
    // la escalera). decoracionNombre: "" = ninguna, solo el 5 la lleva
    // (corona_real, ver el comentario de kRetosSolitario).
    readonly property var retosSolitario: [
        { codigo: "reto_solitario_1", codigoPredecesor: "",
          nombre: Idioma.t("reto_solitario_1_nombre"),
          descripcion: Idioma.t("reto_solitario_1_descripcion"),
          numBots: 2, dificultadBots: 0, saldo: 500, numManos: 200,
          treboles: 20, xp: 50, rareza: "bronce", decoracionNombre: "" },
        { codigo: "reto_solitario_2", codigoPredecesor: "reto_solitario_1",
          nombre: Idioma.t("reto_solitario_2_nombre"),
          descripcion: Idioma.t("reto_solitario_2_descripcion"),
          numBots: 5, dificultadBots: 0, saldo: 500, numManos: 200,
          treboles: 35, xp: 150, rareza: "plata", decoracionNombre: "" },
        { codigo: "reto_solitario_3", codigoPredecesor: "reto_solitario_2",
          nombre: Idioma.t("reto_solitario_3_nombre"),
          descripcion: Idioma.t("reto_solitario_3_descripcion"),
          numBots: 1, dificultadBots: 2, saldo: 1000, numManos: 200,
          treboles: 45, xp: 400, rareza: "oro", decoracionNombre: "" },
        { codigo: "reto_solitario_4", codigoPredecesor: "reto_solitario_3",
          nombre: Idioma.t("reto_solitario_4_nombre"),
          descripcion: Idioma.t("reto_solitario_4_descripcion"),
          numBots: 3, dificultadBots: 1, saldo: 500, numManos: 12,
          treboles: 55, xp: 400, rareza: "oro", decoracionNombre: "" },
        { codigo: "reto_solitario_5", codigoPredecesor: "reto_solitario_4",
          nombre: Idioma.t("reto_solitario_5_nombre"),
          descripcion: Idioma.t("reto_solitario_5_descripcion"),
          numBots: 5, dificultadBots: 2, saldo: 500, numManos: 200,
          treboles: 70, xp: 400, rareza: "oro", decoracionNombre: Idioma.t("objeto_corona_real_nombre") },
    ]
    // Retos > Diario (docs/plan-retos-diario-racha.md, 2026-09-22) -- ver el comentario
    // largo gemelo en qml/Main.qml. Mismos campos que retosSolitario, iniciarReto() sirve
    // tal cual para lanzarlos (SIN orden ni predecesor -- codigoPredecesor: "" en todos).
    // SOLO se puede jugar/reclamar el que toca HOY -- ver retoDiarioDeHoyIndice().
    // ⚠️ EL ORDEN IMPORTA: tiene que coincidir carácter a carácter con kRetosDiarios[]
    // en AccountManager.cpp Y con qml/Main.qml (mismo índice = mismo reto en los 3).
    readonly property var retosDiarios: [
        { codigo: "reto_diario_mesa_rapida", codigoPredecesor: "",
          nombre: Idioma.t("reto_diario_mesa_rapida_nombre"),
          descripcion: Idioma.t("reto_diario_mesa_rapida_descripcion"),
          numBots: 2, dificultadBots: 0, saldo: 300, numManos: 10, treboles: 10 },
        { codigo: "reto_diario_cara_a_cara", codigoPredecesor: "",
          nombre: Idioma.t("reto_diario_cara_a_cara_nombre"),
          descripcion: Idioma.t("reto_diario_cara_a_cara_descripcion"),
          numBots: 1, dificultadBots: 1, saldo: 400, numManos: 10, treboles: 10 },
        { codigo: "reto_diario_duelo", codigoPredecesor: "",
          nombre: Idioma.t("reto_diario_duelo_nombre"),
          descripcion: Idioma.t("reto_diario_duelo_descripcion"),
          numBots: 1, dificultadBots: 2, saldo: 1000, numManos: 200, treboles: 10 },
        { codigo: "reto_diario_mesa_llena", codigoPredecesor: "",
          nombre: Idioma.t("reto_diario_mesa_llena_nombre"),
          descripcion: Idioma.t("reto_diario_mesa_llena_descripcion"),
          numBots: 5, dificultadBots: 0, saldo: 300, numManos: 12, treboles: 10 },
        { codigo: "reto_diario_gran_mesa", codigoPredecesor: "",
          nombre: Idioma.t("reto_diario_gran_mesa_nombre"),
          descripcion: Idioma.t("reto_diario_gran_mesa_descripcion"),
          numBots: 5, dificultadBots: 1, saldo: 500, numManos: 200, treboles: 10 },
        { codigo: "reto_diario_contra_expertos", codigoPredecesor: "",
          nombre: Idioma.t("reto_diario_contra_expertos_nombre"),
          descripcion: Idioma.t("reto_diario_contra_expertos_descripcion"),
          numBots: 3, dificultadBots: 2, saldo: 500, numManos: 12, treboles: 10 },
        { codigo: "reto_diario_maraton", codigoPredecesor: "",
          nombre: Idioma.t("reto_diario_maraton_nombre"),
          descripcion: Idioma.t("reto_diario_maraton_descripcion"),
          numBots: 4, dificultadBots: 1, saldo: 500, numManos: 15, treboles: 10 },
    ]
    // "El de hoy" es el ÚNICO jugable/reclamable -- ver el comentario gemelo en
    // qml/Main.qml, mismo cálculo determinista en los dos árboles.
    function retoDiarioDeHoyIndice(mas) {
        var diaEpoca = diaDeHoy + (mas || 0);
        return ((diaEpoca * 2654435761) % retosDiarios.length + retosDiarios.length) % retosDiarios.length;
    }
    // Lo que pintan la Portada y la pantalla de Retos: los datos fijos de cada reto más
    // en qué punto está. "retosGuardadosRev" y el CSV obligan a recalcularlo.
    function conEstado(reto) {
        var r = Object.assign({}, reto);
        r.pendiente = retoGanadoPendiente(reto.codigo);
        r.guardado = modoJuego.hayRetoGuardado(reto.codigo);
        r.completado = retoLogroDesbloqueado(reto.codigo);
        r.disponible = retoDisponible(reto.codigoPredecesor);
        return r;
    }
    readonly property var escaleraRetos: (retosGuardadosRev, retosGanadosPendientesCsv, logrosModel.count, logrosRev, retosSolitario.map(conEstado))
    // ── Temporadas (docs/plan-temporadas.md) ─────────────────────────────
    // Copia de redcliente.temporada: durante un reto "redcliente" es el motor local, que no la
    // tiene, y al volver tiene que seguir aquí. Vacía con un servidor anterior o sin conexión.
    property var temporada: ({})
    readonly property bool hayTemporada: temporada.tema !== undefined && !sesionOffline
    /// Reloj en segundos para la cuenta atrás.
    property real ahora: Date.now() / 1000
    Timer {
        interval: 30000
        running: ventana.hayTemporada && ventana.pantalla !== "Partida"
        repeat: true
        onTriggered: {
            ventana.ahora = Date.now() / 1000;
            // Ha llegado la hora: el servidor la cierra en menos de 30 s y abre la siguiente.
            if (ventana.ahora >= ventana.temporada.termina) ventana.pedirTemporada();
        }
    }
    function pedirTemporada() {
        ahora = Date.now() / 1000;
        if (!sesionOffline && !modoOfflineActivo) redcliente.consultarTemporada(servidorHost, servidorPuerto, tokenSesion);
    }
    // Los cinco retos de la escalera de temporada: mismas partidas locales que retosSolitario,
    // iguales en todos los temas. Los premios los pone el servidor (Temporadas.cpp).
    readonly property var retosTemporada: {
        if (!hayTemporada || !Temporadas.decoraciones[temporada.tema]) return [];
        var tema = temporada.tema, base = "temporada_" + tema + "_", decos = Temporadas.decoraciones[tema];
        var partidas = [
            { numBots: 3, dificultadBots: 0, saldo: 400, numManos: 12, premio: "" },
            { numBots: 1, dificultadBots: 1, saldo: 200, numManos: 200, premio: decos[4] },
            { numBots: 5, dificultadBots: 1, saldo: 500, numManos: 200, premio: "t_" + tema + "_reverso" },
            { numBots: 4, dificultadBots: 2, saldo: 300, numManos: 15, premio: decos[5] },
            { numBots: 5, dificultadBots: 2, saldo: 1000, numManos: 200, premio: "t_" + tema + "_borde" }
        ];
        var guardados = retosGuardadosRev;  // obliga a recalcular al guardar o terminar uno
        return partidas.map(function(p, i) {
            var codigo = base + (i + 1), pendiente = retoGanadoPendiente(codigo), hecho = temporada.retos > i;
            return Object.assign({ codigo: codigo, tema: tema, rareza: "", xp: 0, decoracionNombre: "",
                nombre: Idioma.t("reto_temporada_" + (i + 1) + "_nombre"),
                descripcion: Idioma.t("reto_temporada_" + (i + 1) + "_descripcion"),
                treboles: i === 0 ? 150 : 0, pendiente: pendiente && !hecho, completado: hecho,
                guardado: modoJuego.hayRetoGuardado(codigo),
                disponible: i <= temporada.retos || retoGanadoPendiente(base + i) }, p);
        });
    }
    function reclamarReto(codigo) {
        if (codigo.indexOf("temporada_") === 0) redcliente.reclamarRetoTemporada(servidorHost, servidorPuerto, tokenSesion, codigo);
        else redcliente.reclamarRecompensaReto(servidorHost, servidorPuerto, tokenSesion, codigo);
    }
    /// Se pone de golpe todo lo que da un puesto del podio.
    function ponerseElPodio(tema, puesto) {
        var base = "t_" + tema + "_";
        var piezas = [["textura", "marco_" + puesto], ["titulo", "titulo_" + puesto], ["tapete", "campeon_" + puesto]];
        if (puesto === 1) piezas.push(["efecto", "aura"]);
        for (var i = 0; i < piezas.length; i++)
            redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, piezas[i][0], base + piezas[i][1]);
    }
    readonly property var retoDeHoy: (retosGuardadosRev, retosGanadosPendientesCsv, conEstado(retosDiarios[retoDiarioDeHoyIndice(0)]))
    /// Cambia cuando llegan logros nuevos (un ListModel no avisa de sus valores).
    property int logrosRev: 0
    property string firmaLogros: ""
    /// Día-época (UTC, como el servidor). Se pone al día al cambiar de pantalla: con la
    /// app abierta de un día para otro, la racha y el reto tienen que cambiar.
    property int diaDeHoy: Math.floor(Date.now() / 86400000)
    readonly property bool retoDiarioCobrado: (redcliente.estadisticasCuenta.retoDiarioUltimoDia || 0) === diaDeHoy
    readonly property bool rachaCobrada: (redcliente.estadisticasCuenta.rachaUltimoDia || 0) === diaDeHoy
    /// Días cobrados de la semana en curso: 0 si se rompió o si la anterior se completó.
    readonly property int rachaDias: {
        var ultimo = redcliente.estadisticasCuenta.rachaUltimoDia || 0, dia = redcliente.estadisticasCuenta.rachaDiaActual || 0;
        if (rachaCobrada) return dia;
        return ultimo === diaDeHoy - 1 && dia < 7 ? dia : 0;
    }
    function cobrarRacha() { redcliente.reclamarRachaSemanal(servidorHost, servidorPuerto, tokenSesion); }
    function cobrarRetoDeHoy() { redcliente.reclamarRetoDiario(servidorHost, servidorPuerto, tokenSesion, retoDeHoy.codigo); }
    // Arranca @p reto (una entrada de retosSolitario) -- comparte lo mismo
    // pulse tanto el botón "Jugar" como el enlace "Jugar de nuevo".
    function iniciarReto(reto, continuar) {
        // Reasignar "redcliente" ANTES de llamar a iniciarPartidaLocal() --
        // confirmado que la reasignación se propaga de inmediato, dentro
        // del mismo bloque de JS (ver el comentario de
        // ModoJuegoCoordinador.hpp).
        modoJuego.activarModoLocal();
        ventana.modoOfflineActivo = true;
        retoEnCurso = reto.codigo;
        // Con cuenta (online o cacheada) la partida cuenta como una contra bots
        // normal: XP, marco, logros y estadísticas se acumulan y se entregan al
        // servidor al terminar (ver pedirDatosDeCuenta()). Sin esto, un reto jugado
        // CONECTADO no acumulaba nada -- el flag solo se ponía al entrar sin conexión.
        redcliente.setAcumularXpOffline(tokenSesion !== "" || offlineConCuenta);
        retosGuardadosRev++;
        if (continuar) {
            // Reanuda la partida guardada del reto (fichero propio, ver
            // LocalGameClient::continuarReto()).
            redcliente.continuarReto(reto.codigo, reto.saldo);
            return;
        }
        // Nueva partida del reto: su guardado (si lo hay) se descarta y el
        // siguiente "Guardar y salir" escribe sobre el fichero del reto.
        redcliente.setRetoEnCurso(reto.codigo);
        redcliente.iniciarPartidaLocal(
            nombreJugador, reto.numBots, reto.numManos,
            /*ciegaGrande=*/20, reto.saldo, /*tipoLimite=*/0,
            /*aplicarMinRaise=*/false, /*monteFijo=*/0,
            reto.dificultadBots, /*permitirRecompra=*/false,
            /*preguntarExtension=*/false);
    }
    // Herramienta de desarrollo (--llamar iniciarDemoSalas): abre Salas sin
    // servidor, con salas y guardadas falsas -- ver el gemelo en qml/Main.qml.
    // En este árbol es la ÚNICA validación real de la pantalla: aquí no hay
    // cachegen que revise el QML (NO_CACHEGEN, ver cmake/ClientesQt.cmake).
    function iniciarDemoSalas() {
        ventana.entrarSinConexion(false);
        ventana.pantalla = "Salas";
        demoSalasDatos.start();
    }
    Timer {
        id: demoSalasDatos
        interval: 600
        onTriggered: {
            salasDisponibles.clear();
            for (var i = 0; i < 4; i++) {
                salasDisponibles.append({ id: "sala" + (i + 1), nombre: "Mesa de prueba " + (i + 1),
                                          conectados: i, esperados: 4 });
            }
            guardadasDisponibles.clear();
            // Los mismos campos que manda el servidor (ver onGuardadasActualizadas):
            // el delegado los declara "required", así que faltar uno rompe la fila.
            guardadasDisponibles.append({ archivo: "demo1.pok", humanos: 1, bots: 3, fecha: "2026-10-10 12:00" });
            guardadasDisponibles.append({ archivo: "demo2.pok", humanos: 2, bots: 2, fecha: "2026-10-09 18:30" });
            console.warn("SALAS salas=" + salasDisponibles.count
                         + " guardadas=" + guardadasDisponibles.count);
        }
    }
    // Herramienta de desarrollo (--llamar iniciarDemoRetos): abre Retos > Diario sin
    // conexión, para comprobar el aspecto de las pestañas nuevas
    // (docs/plan-retos-diario-racha.md) sin servidor -- ver el gemelo en qml/Main.qml.
    function iniciarDemoRetos() {
        ventana.entrarSinConexion(false);
        ventana.pantalla = "Torneos";
    }
    function iniciarDemoRacha() {
        ventana.entrarSinConexion(false);
        ventana.pantalla = "Torneos";
    }
    // Herramientas de desarrollo (main-mobile.cpp: --demo-local, --demo-sin-voto): la partida local
    // se juega sola, para comprobar la mesa con eventos reales del motor sin servidor.
    property bool demoAuto: false
    property bool demoNoVota: false
    property bool demoManual: false   // no juega por ti
    property int demoBots: 3
    // --fijar demoVestida=true: los bots llevan marcos y cosméticos variados, para
    // ver la mesa con lo que compra la gente.
    property bool demoVestida: false
    function vestirDemo(filas) {
        var trajes = [
            [0, "trenzado", "", "gema_roja", "gema_roja", "corona_real", "reverso_carmesi"],
            [3, "grabado", "pulso", "cinta_ondulada", "cinta_ondulada", "corona_laurel", "reverso_porcelana"],
            [12, "facetado", "destello", "constelacion", "constelacion", "ojo_vigilante", "reverso_azul_real"],
            [30, "canto_ficha", "onda", "pila_fichas", "pila_fichas", "corona_inicial", "reverso_obsidiana"],
            [80, "", "", "colmillo", "colmillo", "palos_en_fila", "reverso_plata"],
            [1, "", "", "", "", "", ""]
        ];
        for (var i = 0; i < filas.length; i++) {
            var t = trajes[i % trajes.length];
            filas[i].partidasGanadas = t[0]; filas[i].tieneMarcoBasico = true;
            filas[i].textura = t[1]; filas[i].efecto = t[2]; filas[i].decoracionLateral1 = t[3];
            filas[i].decoracionLateral2 = t[4]; filas[i].decoracionSuperior = t[5]; filas[i].reversoCarta = t[6];
        }
    }
    function iniciarDemoLocal() {
        ventana.entrarSinConexion(false);
        ventana.modoOfflineActivo = true;
        redcliente.iniciarPartidaLocal(ventana.nombreJugador, ventana.demoBots, 30, 20, 500, 0, false, 0, 0, false, false);
    }
    // Herramienta de desarrollo (--llamar iniciarDemoAjustesSonido): abre el cajón de
    // Ajustes con el sonido activado y el popup nuevo, ver el comentario gemelo en
    // qml/Main.qml (2026-09-22).
    function iniciarDemoAjustesSonido() {
        ventana.entrarSinConexion(false);
        ventana.sonidoActivado = true;
        ventana.ajustesAbiertos = true;
        popupSonidos.abrir();
    }
    // Vigilante de la demo: cada 5 s escribe el estado (console.warn sí sale en release) para
    // detectar partidas que se quedan paradas.
    Timer {
        running: ventana.demoAuto
        interval: 5000
        repeat: true
        onTriggered: console.warn("DEMO mano=" + ventana.manoActual + " ronda=" + ventana.rondaActual
                                  + " cartasMesa=" + ventana.cartasMesa.length + " tuTurno=" + ventana.tuTurno
                                  + " turno=" + ventana.turnoNombre + " voto=" + ventana.votoAbierto
                                  + " pantalla=" + ventana.pantalla)
    }
    // El jugador automático de la demo: pasa o iguala, se retira si no puede, y siempre sigue.
    Connections {
        target: redcliente
        enabled: ventana.demoAuto
        function onEsMiTurno(bote, igualar, miSaldo, miApuesta) {
            if (ventana.demoManual) return;
            var aPagar = igualar - miApuesta;
            Qt.callLater(function() {
                if (aPagar <= 0) redcliente.enviarAccion("CHECK", 0);
                else if (aPagar < miSaldo) redcliente.enviarAccion("CALL", 0);
                else redcliente.enviarAccion("FOLD", 0);
            });
        }
        function onEsperandoVoto(mensaje) { if (!ventana.demoNoVota) Qt.callLater(function() { redcliente.votar(); }); }
        function onEsperandoVotoExtension(mensaje) { Qt.callLater(function() { redcliente.votarExtension(false); }); }
    }
    // ── Sonidos y animaciones de la mesa (docs/plan-movil-animaciones.md) ─────────────────────
    property real volumenSonidos: 0.8
    // Grupos apagados en Ajustes (CSV): cartas, fichas, allin, resultado, retirarse, turno.
    property string sonidosSilenciados: ""
    // 0 = desactivadas, 1 = reducidas (solo fichas y avisos), 2 = completas.
    property int nivelAnimaciones: 2
    // Las animaciones de la mesa solo se hacen con eventos NUEVOS: se activan con la primera mano
    // nueva de la sesión y se apagan al reconectar/resincronizar (no se anima el estado que llega
    // de golpe al entrar a media mano).
    property bool animacionesMesaActivas: false
    // Configuración de sonidos por evento (assets/sonidos/eventos.json) y a qué grupo de Ajustes
    // pertenece cada evento.
    property var configSonidos: ({})
    readonly property var grupoDeEvento: ({
        "reparto": "cartas", "comunitaria": "cartas", "flop": "cartas", "recogida": "cartas", "barajar": "cartas", "fold": "retirarse",
        "fichas": "fichas", "cobro": "fichas", "allin": "allin",
        "ganar": "resultado", "perder": "resultado", "eliminado": "resultado", "turno": "turno"
    })
    function grupoSilenciado(grupo) {
        return ventana.sonidosSilenciados.split(",").indexOf(grupo) >= 0;
    }
    function alternarGrupoSonido(grupo) {
        var l = ventana.sonidosSilenciados === "" ? [] : ventana.sonidosSilenciados.split(",");
        var i = l.indexOf(grupo);
        if (i >= 0) l.splice(i, 1); else l.push(grupo);
        ventana.sonidosSilenciados = l.join(",");
    }
    // Con la app en segundo plano (o el móvil bloqueado) no suena nada.
    function sonar(evento, opciones) {
        if (!ventana.sonidoActivado || ventana.grupoSilenciado(ventana.grupoDeEvento[evento])) return;
        bancoSonidos.programar(ventana.configSonidos[evento], opciones);
    }
    // Carga mezclas.json (recurso: qué mezcla suena para cada evento) y crea las voces del banco.
    // XMLHttpRequest no puede leer "qrc:", de ahí "recursos" (LectorRecursos, C++).
    function cargarConfigSonidos() {
        try {
            var cfg = JSON.parse(recursos.leerTexto("qrc:/qt/qml/PokerQuick/assets/sonidos/eventos.json"));
            var rutas = {};
            for (var ev in cfg)
                for (var l in cfg[ev])
                    cfg[ev][l].sonidos.forEach(function(n) {
                        rutas[n] = "qrc:/qt/qml/PokerQuick/assets/sonidos/mesa/" + n + ".wav";
                    });
            ventana.configSonidos = cfg;
            bancoSonidos.rutas = rutas;
        } catch (e) {
            ventana.configSonidos = ({});
        }
    }
    // Vuelca el estado de los asientos en el modelo. Si se sientan los mismos en el
    // mismo orden se cambian solo los campos distintos: con clear() + append() cada
    // GAME_STATE destruía y volvía a crear los asientos, y cualquier animación en
    // marcha (el saldo que corre, el aro del turno) se cortaba.
    /// Con qué aspecto juega @p nombre, para enseñarlo fuera de la mesa (pantalla final).
    function cosmeticosDe(nombre) {
        for (var i = 0; i < jugadoresPartida.count; i++) {
            var j = jugadoresPartida.get(i);
            if (j.nombre !== nombre) continue;
            return { accountId: j.accountId, marco: Tema.marcoPorPartidasGanadas(j.partidasGanadas, j.tieneMarcoBasico),
                     textura: j.textura, efecto: j.efecto,
                     decoracionLateral1: j.decoracionLateral1, decoracionLateral2: j.decoracionLateral2, decoracionSuperior: j.decoracionSuperior,
                     acabadoLateral1: j.acabadoLateral1, acabadoLateral2: j.acabadoLateral2, acabadoSuperior: j.acabadoSuperior };
        }
        return {};
    }
    /// Nombres que se esperan en la sala y aún no están (al retomar una guardada).
    readonly property var faltanPorLlegar: {
        if (nombresEsperadosLobby === "" || listosActuales < 0) return [];
        var estan = [];
        for (var i = 0; i < jugadoresConectados.count; i++) estan.push(jugadoresConectados.get(i).nombre);
        return nombresEsperadosLobby.split(",").map(function(n) { return n.trim(); }).filter(function(n) { return n !== "" && estan.indexOf(n) < 0; });
    }
    function ponerJugadores(filas) {
        if (demoVestida) vestirDemo(filas);
        var iguales = filas.length === jugadoresPartida.count;
        for (var i = 0; iguales && i < filas.length; i++) iguales = jugadoresPartida.get(i).nombre === filas[i].nombre;
        if (!iguales) {
            jugadoresPartida.clear();
            for (var k = 0; k < filas.length; k++) jugadoresPartida.append(filas[k]);
            return;
        }
        for (var f = 0; f < filas.length; f++) {
            var actual = jugadoresPartida.get(f);
            for (var campo in filas[f])
                if (actual[campo] !== filas[f][campo]) jugadoresPartida.setProperty(f, campo, filas[f][campo]);
        }
    }
    // Lo que dice la primera línea de tu placa en la mesa.
    readonly property string estadoPropio: tuTurno
            ? Idioma.t("mesa_te_toca") + ", " + Math.ceil(fraccionTiempoRestante * timeoutMsActual / 1000) + " s"
        : esperandoVotos ? Idioma.t("fin_esperando")
        : retirados.indexOf(nombreJugador) >= 0 ? Idioma.t("mesa_retirado")
        : turnoNombre !== "" ? Idioma.tf("mesa_juega", [turnoNombre])
        : Idioma.t("mesa_tus_fichas")
    function abandonarPartida() {
        redcliente.abandonar();
        ventana.votoAbierto = false;
    }
    // Ya votaste seguir y faltan los demás.
    property bool esperandoVotos: false
    // Herramienta de desarrollo (--llamar finDePrueba / lobbyDePrueba): esas pantallas con datos de muestra.
    function finDePrueba() {
        ganadorFinal = nombreJugador; saldoFinal = 3480; manosDisputadasFinal = 27; partidaGuardada = false; finPorLimite = false;
        mejorManoFinal = "Full House"; mejorManoJugadorFinal = "Bot2";
        eliminacionesFinal = [{ nombre: "Bot1", mano: "9" }, { nombre: nombreJugador, mano: "X" }, { nombre: "Bot2", mano: "27" }, { nombre: "Bot3", mano: "14" }, { nombre: "Bot4", mano: "21" }];
        pantalla = "Fin";
    }
    function abrirDePrueba(cual) {
        ({ chuleta: chuleta.open, sonidos: popupSonidos.abrir, invitar: popupInvitarAmigos.abrir, datos: popupDatosCuenta.open,
           perfil: function() { popupPerfilJugador.abrir(2); }, salaLibre: function() { popupSala.abrir("1", "Mesa de Vera", 3, 6); },
           banner: function() { bannerInvitacionSala.mostrar(2, "Vera", "1", "", "Mesa de los jueves"); },
           version: function() { bannerVersionNueva.mostrar("0.16.0", ""); },
           reconexion: function() { ventana.reconectandoAhora = true; ventana.segundosReconexion = 42; },
           admin: function() { if (typeof popupFuncionalidadesAdmin !== "undefined") popupFuncionalidadesAdmin.abrir(); },
           acabado: function() { popupAcabado.abrir("decoracion_superior", "corona_real", "oro"); },
           lateral: function() { popupAcabado.abrirLateral("cinta_ondulada", "Cinta ondulada", "oro", true, false); },
           palo: function() { popupPalo.abrir("tapete_palo", "Palo gigante", "S"); },
           fichas: function() { popupColorFicha.abrir("fichas_orbitando", "Fichas orbitando", ""); },
           tapete: function() { popupTapete.abrir("tapete", "tapete_palos", "Palos", "", false); },
           opciones: function() { popupPerfilJugador.abrirOpciones(); }, chat: function() { popupChatDirecto.abrir(2, "Marta", "CONECTADO"); },
           opcionesChat: function() { popupChatDirecto.abrirOpciones(); }, borrar: function() { popupDatosCuenta.open(); popupDatosCuenta.verBorrar(); },
           denuncia: function() { accionPersona("denunciar", 2, "Marta"); }, bloquear: function() { accionPersona("bloquear", 2, "Marta"); },
           bloqueados: function() { modeloBloqueados.append({ accountId: 7, username: "ElBarbas" }); modeloBloqueados.append({ accountId: 6, username: "ReyDePicas" }); ventana.pestanaSocialActual = 3; },
           foto: function() { popupFotoMesa.abrir("Mesa con foto", false, ventana.construirPresetsMesa()); } }[cual] || function() {})();
    }
    function lobbyDePrueba() {
        jugadoresConectados.clear();
        [nombreJugador, "Vera", "ElBarbas"].forEach(function(n) { jugadoresConectados.append({ nombre: n }); });
        listosActuales = 3; esperadosActuales = 6; hostActual = nombreJugador; soyHost = true; codigoSalaPropia = "K7PX2"; salaIdPropia = "1";
        chatActive = true;
        mensajesChatSala.append({ autor: "Vera", mensaje: "¿Empezamos?", hora: "21:04" });
        mensajesChatSala.append({ autor: nombreJugador, mensaje: "Esperamos a uno más", hora: "21:04" });
        pantalla = "Lobby";
    }
    // Herramientas de desarrollo (--llamar verHistorial / verChat): abren esa pestaña del cajón de la
    // partida (el chat con unos mensajes de muestra) para comprobar su aspecto sin servidor.
    function verHistorial() { controlesPartida.abrirPanel("historial"); }
    function verChat() {
        mensajesChatPartida.append({ autor: "Bot1", mensaje: "Buena mano, suerte en la siguiente", hora: "21:04" });
        mensajesChatPartida.append({ autor: ventana.nombreJugador, mensaje: "gracias!", hora: "21:04" });
        mensajesChatPartida.append({ autor: "Bot2", mensaje: "Yo voy all-in a la próxima aunque no tenga nada, que quede claro", hora: "21:05" });
        controlesPartida.abrirPanel("chat");
    }
    // Una pista ya mezclada por evento (ver BancoMezclas.qml): pocos objetos de audio y un play() por evento.
    BancoSonidos {
        id: bancoSonidos
        activo: ventana.sonidoActivado
        volumen: ventana.volumenSonidos
    }
    // Aviso de "tu turno" (dos tonos, ver assets/sonidos/).
    SoundEffect {
        id: sonidoTurno
        source: "qrc:/qt/qml/PokerQuick/assets/sonidos/turno.wav"
        volume: ventana.volumenSonidos
    }
    // Ver el comentario gemelo en qml/Main.qml: el audio se para y se suelta ANTES de que el motor
    // QML destruya el árbol (crash de PipeWire al cerrar en escritorio).
    Connections {
        target: Qt.application
        function onAboutToQuit() {
            bancoSonidos.liberar();
            sonidoTurno.stop();
            sonidoTurno.source = "";
        }
    }
    property bool offlineConCuenta: false
    // "¿Hay cuenta detrás de esta sesión?" para decidir qué PINTAR -- ver
    // el comentario gemelo en qml/Main.qml (escritorio). No sustituye a
    // tokenSesion en los guards de llamadas de red.
    readonly property bool hayCuenta: tokenSesion !== "" || offlineConCuenta

    // Estadísticas y loadout propios al autenticarse -- ver el comentario
    // gemelo en qml/Main.qml (escritorio): sin esto la caché offline se
    // quedaba solo con el nombre y la sesión sin conexión entraba con tu
    // cuenta pero sin nivel, XP ni cosméticos.
    // Manos mostradas enviadas en la última sincronización de progreso offline
    // ("Pareja:3,Full House:1"), a la espera de la confirmación del servidor.
    property string manosMostradasEnCurso: ""
    function pedirDatosDeCuenta() {
        if (tokenSesion === "") return;
        redcliente.consultarEstadisticas(servidorHost, servidorPuerto, tokenSesion);
        redcliente.consultarLoadout(servidorHost, servidorPuerto, tokenSesion);
        // Foto de avatar propia -- ver el comentario gemelo en el Main.qml de escritorio.
        if (miAccountId > 0) redcliente.consultarFotoPerfil(servidorHost, servidorPuerto, miAccountId);
        // Logros también: la pestaña Logros es accesible sin conexión, y
        // solo se cachea lo que el servidor haya llegado a mandar.
        redcliente.consultarLogros(servidorHost, servidorPuerto, tokenSesion);
        // Solicitudes de amistad pendientes: para el punto de aviso de Social.
        redcliente.listarSolicitudesPendientes(servidorHost, servidorPuerto);
        redcliente.listarBloqueados(servidorHost, servidorPuerto);
        // XP ganado sin conexión desde la última vez que hubo servidor. El
        // servidor lo acota (ver AccountManager::sincronizarXpOffline()), así
        // que la bolsa local solo se vacía al confirmar cuánto acreditó.
        if (modoJuego.xpOfflinePendiente > 0) {
            redcliente.sincronizarXpOffline(servidorHost, servidorPuerto, tokenSesion,
                                            modoJuego.xpOfflinePendiente);
        }
        // Victoria básica (marco de Hierro)/logros/contador ganados sin
        // conexión desde la última vez que hubo servidor -- mismo criterio
        // que el XP de arriba, mensaje aparte (ver AccountManager::
        // sincronizarProgresoOffline()).
        if (modoJuego.ganoPartidaPendienteOffline || modoJuego.logrosPendientesOffline.length > 0
                || modoJuego.boteSinShowdownPendienteOffline > 0
            || modoJuego.manosMostradasPendientesOffline !== "") {
            // Foto de las manos mostradas que se mandan: al confirmar solo se
            // descuenta esto (si acaba otra partida mientras tanto, sus manos siguen
            // pendientes).
            manosMostradasEnCurso = modoJuego.manosMostradasPendientesOffline();
            redcliente.sincronizarProgresoOffline(servidorHost, servidorPuerto, tokenSesion,
                    modoJuego.ganoPartidaPendienteOffline, modoJuego.logrosPendientesOffline,
                    modoJuego.boteSinShowdownPendienteOffline, manosMostradasEnCurso);
        }
    }

    // Entra en una sesión sin conexión completa -- ver el comentario
    // gemelo en qml/Main.qml (escritorio).
    function entrarSinConexion(conCuenta) {
        var usarCuenta = conCuenta && modoJuego.usernameCacheado !== "";
        modoJuego.activarModoLocal();
        sesionOffline = true;
        modoOfflineActivo = true;
        offlineConCuenta = usarCuenta;
        // redcliente ya es el cliente local (activarModoLocal() arriba), así
        // que este método existe. Solo se acumula XP con cuenta: de invitado
        // no hay a quién acreditárselo.
        redcliente.setAcumularXpOffline(usarCuenta);
        decisionInicioTomada = true;
        tokenSesion = "";
        miAccountId = usarCuenta ? modoJuego.accountIdCacheado : 0;
        nombreJugador = usarCuenta ? modoJuego.usernameCacheado
                                   : Idioma.t("prefijo_invitado") + Math.floor(Math.random() * 100000);
        mensajeErrorConexion = "";
        pantalla = "Portada";
    }

    // Abre una página y pide lo que enseña: es la única puerta de entrada, así ninguna
    // sale con los datos de la visita anterior. "Logros" es la pestaña de Cuenta.
    function irA(nombre) {
        if (nombre === "Logros") { irA("Cuenta"); pestanaCuentaActual = 2; return; }
        ventana.pantalla = nombre;
        if (nombre === "Salas") {
            ventana.mensajeErrorConexion = "";
            ventana.viendoGuardadas = ventana.sesionOffline;
            redcliente.listarGuardadas(ventana.servidorHost, ventana.servidorPuerto);
            if (!ventana.sesionOffline) redcliente.refrescarSalas(ventana.servidorHost, ventana.servidorPuerto);
        }
        if (nombre === "Ranking") {
            // Elo por defecto al entrar (Fase M3 del port a móvil,
            // 2026-09-01) -- mismo criterio que escritorio: mide
            // habilidad, no dedicación, así que es la que de verdad
            // importa, no la primera pestaña de la lista.
            ventana.ordenRankingActual = 2;
            redcliente.consultarRanking(ventana.servidorHost, ventana.servidorPuerto);
            ventana.pedirTemporada();
        }
        if (nombre === "Social" && ventana.tokenSesion !== "") {
            ventana.pestanaSocialActual = 0;
            ventana.mensajeErrorSocial = "";
            redcliente.listarAmigos(ventana.servidorHost, ventana.servidorPuerto);
            // El resumen trae los avisos de no leídos: sin pedirlo al
            // entrar se veían los de la última visita, aunque esos
            // mensajes ya estuvieran leídos (visto 2026-09-10).
            redcliente.listarResumenChats(ventana.servidorHost, ventana.servidorPuerto);
        }
        if (nombre === "Cuenta") {
            // Fase M1 del port de progresión a móvil (2026-09-01, ver
            // memoria qt_mobile_progression_port_plan) -- mismo
            // criterio de reset-al-reentrar que Social en escritorio:
            // siempre Perfil, no lo que se hubiera dejado a medias.
            ventana.pestanaCuentaActual = 0;
            ventana.mensajeErrorLogin = "";
            if (ventana.tokenSesion !== "") {
                redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
                redcliente.consultarTienda(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
                redcliente.consultarLoadout(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
                redcliente.consultarLogros(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
            }
        }
        if (nombre === "Temporada") {
            ventana.pedirTemporada();
            if (ventana.tokenSesion !== "") redcliente.consultarTienda(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
        }
        if (nombre === "Torneos") {
            ventana.mensajeTorneos = "";
            ventana.pedirTemporada();
            // Refresca logros por si se reclamó algo desde otro
            // dispositivo -- ya se pidió al iniciar sesión
            // (pedirDatosDeCuenta()), esto solo lo pone al día.
            // Estadísticas también -- Retos > Racha (docs/plan-retos-diario-racha.md)
            // pinta el calendario de 7 días y el contador semanal del reto diario a
            // partir de ahí, y necesitan llegar frescos al entrar en la pantalla.
            if (ventana.tokenSesion !== "") {
                redcliente.consultarLogros(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
                redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
            }
        }
        if (nombre === "Tienda") {
            // Fase M2 del port de progresión a móvil (2026-09-01, ver
            // memoria qt_mobile_progression_port_plan) -- mismo
            // criterio de reset-al-reentrar, port directo del bloque
            // gemelo de escritorio.
            ventana.pestanaTiendaActual = 0;
            ventana.mensajeTienda = "";
            ventana.busquedaTienda = "";
            ventana.tiendaSoloMio = false;
            if (ventana.tokenSesion !== "") {
                redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
                redcliente.consultarTienda(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
                redcliente.consultarLoadout(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
            }
        }
    }
    // Lo que enseña la Portada: partida guardada, salas con sitio, amigos y racha.
    function pedirDatosDePortada() {
        redcliente.listarGuardadas(servidorHost, servidorPuerto);
        if (sesionOffline) return;
        redcliente.refrescarSalas(servidorHost, servidorPuerto);
        pedirTemporada();
        if (tokenSesion === "") return;
        redcliente.consultarEstadisticas(servidorHost, servidorPuerto, tokenSesion);
        redcliente.listarAmigos(servidorHost, servidorPuerto);
        redcliente.listarSolicitudesPendientes(servidorHost, servidorPuerto);
    }
    // Contra bots con servidor: una sala privada tuya que empieza sola en cuanto existe
    // (ver onLobbyActualizado), así cuenta y se guarda como cualquier otra partida.
    property bool salaConBots: false
    property bool arrancarAlCrear: false
    readonly property int salasConSitio: {
        var n = 0;
        for (var i = 0; i < salasDisponibles.count; i++) {
            var sala = salasDisponibles.get(i);
            if (sala.conectados < sala.esperados) n++;
        }
        return n;
    }
    property int amigosEnLinea: 0
    /// Sube cuando cambia quién es amigo o está bloqueado: las fichas abiertas se enteran.
    property int relacionesRev: 0
    function estaEn(lista, accountId) {
        for (var i = 0; i < lista.count; i++) if (lista.get(i).accountId === accountId) return true;
        return false;
    }
    /// Lo elegido en los tres puntos de alguien (BotonPersona.qml) o en la lista de bloqueados.
    function accionPersona(accion, accountId, username) {
        if (accion === "denunciar")
            popupDenuncia.abrir(accountId, username, popupChatDirecto.opened || pantalla === "Partida" ? 2 : 0, estaEn(modeloBloqueados, accountId));
        else if (accion === "desbloquear")
            redcliente.desbloquearJugador(servidorHost, servidorPuerto, tokenSesion, accountId);
        else if (accion === "bloquear")
            confirmar.preguntar(Idioma.tf("bloquear_titulo", [username]),
                                (estaEn(modeloAmigos, accountId) ? Idioma.t("bloquear_amigo") + " " : "") + Idioma.t("bloquear_texto"), Idioma.t("persona_bloquear"),
                                () => redcliente.bloquearJugador(servidorHost, servidorPuerto, tokenSesion, accountId));
        else
            confirmar.preguntar(Idioma.tf("quitar_titulo", [username]), Idioma.t("quitar_texto"), Idioma.t("quitar_boton"),
                                () => redcliente.quitarAmigo(servidorHost, servidorPuerto, tokenSesion, accountId));
    }
    function refrescarRelaciones() {
        redcliente.listarBloqueados(servidorHost, servidorPuerto);
        redcliente.listarAmigos(servidorHost, servidorPuerto);
        redcliente.listarSolicitudesPendientes(servidorHost, servidorPuerto);
        if (pantalla === "Social" && pestanaSocialActual === 1) redcliente.listarJugadoresRecientes(servidorHost, servidorPuerto);
    }
    /// Lo que un administrador ha hecho con tu cuenta ("id|tipo|motivo"), una sola vez.
    function mostrarAviso(aviso) {
        if (aviso === "" || avisoCuenta.opened || pantalla === "Partida" || pantalla === "Lobby") return;
        var a = aviso.split("|");
        var id = parseInt(a[0]);
        avisoCuenta.preguntar(Idioma.t("moderacion_titulo"),
            Idioma.tf("moderacion_" + a[1], [nombreJugador]) + "\n" + Idioma.tf("moderacion_motivo", [Idioma.t("motivo_" + a[2])]),
            Idioma.t("boton_entendido"),
            () => redcliente.marcarAvisoVisto(servidorHost, servidorPuerto, tokenSesion, id));
    }
    // Un amigo entra, sale o se pone a jugar: se cambia su fila, sin rehacer la lista.
    function ponerEstadoAmigo(accountId, estado) {
        var listas = [modeloAmigos, modeloAmigosConChat];
        for (var l = 0; l < listas.length; l++)
            for (var i = 0; i < listas[l].count; i++)
                if (listas[l].get(i).accountId === accountId) listas[l].setProperty(i, "estado", estado);
        if (popupChatDirecto.accountId === accountId) popupChatDirecto.estado = estado;
        contarAmigosEnLinea();
    }
    function contarAmigosEnLinea() {
        var n = 0;
        for (var i = 0; i < modeloAmigos.count; i++)
            if (Idioma.enLinea(modeloAmigos.get(i).estado)) n++;
        amigosEnLinea = n;
    }

    onPantallaChanged: {
        diaDeHoy = Math.floor(Date.now() / 86400000);
        if (pantalla === "Portada" || pantalla === "Fin") salaConBots = false;
        if (pantalla === "Portada") pedirDatosDePortada();
        // De vuelta en Inicio, la identidad está otra vez por decidir. Sin
        // esto, tras una sesión sin conexión o de invitado, un login con
        // éxito se descartaba en silencio: onLoginOk ignora las respuestas
        // "tardías" mientras decisionInicioTomada sigue en true (visto en el
        // móvil, 2026-09-11).
        if (pantalla === "Inicio") decisionInicioTomada = false;
        if (pantalla === "Inicio" && sesionOffline) {
            sesionOffline = false;
            offlineConCuenta = false;
            modoOfflineActivo = false;
            modoJuego.activarModoRed();
        }
    }
    // Refresca las estadísticas propias cada vez que se abre el cajón --
    // mismo criterio que escritorio (ver Main.qml de qml/). No-op sin
    // sesión (consultarEstadisticas() descarta un token vacío por su cuenta).
    onAjustesAbiertosChanged: {
        if (ajustesAbiertos && ventana.tokenSesion !== "") {
            redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
        }
    }

    // Prioridad compartida por el gesto de atrás real (Android, vía
    // onClosing más abajo) Y por Esc en escritorio (conveniencia de
    // prueba: Android no tiene tecla Esc, así que esto nunca se dispara
    // ahí — no hace falta gatearlo por plataforma). Devuelve true si
    // "consumió" el back (cerró/navegó algo).
    function consumirAtras() {
        if (EstadoOverlays.popupActivo !== null) { EstadoOverlays.popupActivo.close(); return true; }
        if (ajustesAbiertos) { ajustesAbiertos = false; return true; }
        if (pantalla === "Partida" && controlesPartida.consumirAtras()) return true;
        return atras(); // false en Inicio: no hay nada que consumir
    }

    Shortcut {
        sequence: "Esc"
        // Con una ventana abierta, Esc la cierra ella misma.
        enabled: EstadoOverlays.popupActivo === null
        onActivated: ventana.consumirAtras()
    }

    // ── Ajustes persistentes (nombre, sonido, tema) ─────────────────────
    // Mismo patrón que escritorio (ver Main.qml de qml/) -- antes esto
    // vivía solo en memoria, se perdía al cerrar la app. "tema" NO es un
    // property alias directo a Tema.temaActual a propósito: un alias a una
    // propiedad de un SINGLETON rompe el Settings entero en silencio (nada
    // se guarda, ni siquiera el resto de aliases) -- comprobado en real en
    // el cliente de escritorio. Se guarda como entero normal y se
    // sincroniza a mano en los dos sentidos, justo debajo.
    Settings {
        id: ajustesPersistentes
        category: "PokerRemake"
        // Reemplaza al viejo "nombreGuardado" (nombre libre persistido) --
        // ahora la identidad la da la cuenta (o un nombre de invitado
        // efímero, sin persistir). Property normal de "ventana", nunca un
        // alias a un singleton (mismo aviso de "tema" un poco más abajo).
        property alias tokenGuardado: ventana.tokenSesion
        property alias sonido: ventana.sonidoActivado
        // Sonidos de la mesa (Ajustes > Sonidos): volumen, grupos silenciados y nivel de animaciones.
        property alias volumenSonidosPersistido: ventana.volumenSonidos
        property alias sonidosSilenciadosPersistido: ventana.sonidosSilenciados
        property alias nivelAnimacionesPersistido: ventana.nivelAnimaciones
        // "Confirmar all-in" se recuerda entre sesiones (antes había que volver a activarlo
        // cada vez que se abría la app).
        property alias confirmarAllInPersistido: ventana.confirmarAllIn
        property alias verMiTapetePersistido: ventana.verMiTapete
        // Torneos > Solitario -- ver el comentario de retosGanadosPendientesCsv.
        property alias retosGanadosPendientes: ventana.retosGanadosPendientesCsv
        property alias panelPartidaAbierto: ventana.panelPartidaAbierto
        property int temaGuardado: 0
        // Idioma (ver docs/plan-idiomas.md) -- mismo motivo de sincronizar
        // a mano que "tema" justo arriba. "" = nunca elegido todavía, ver
        // Component.onCompleted.
        property string idiomaGuardado: ""
    }
    Component.onCompleted: {
        ventana.cargarConfigSonidos();
        modoJuego.setPausasAnimacion(ventana.nivelAnimaciones > 0);
        Tema.temaActual = ajustesPersistentes.temaGuardado;
        Idioma.actual = ajustesPersistentes.idiomaGuardado !== ""
            ? ajustesPersistentes.idiomaGuardado : Idioma.idiomaDelSistema();
        // Reautenticación silenciosa: si hay un token guardado de una
        // sesión anterior, se intenta ANTES de que el usuario vea nada de
        // Inicio -- si el servidor lo acepta (onLoginOk), se entra directo
        // a Salas sin pedir contraseña; si no (onSesionInvalida), se
        // limpia y Inicio se muestra normal.
        if (tokenSesion !== "") {
            redcliente.iniciarSesionConToken(servidorHost, servidorPuerto, tokenSesion);
        }
        // Aviso de versión antigua: en segundo plano, sin bloquear nada de
        // lo de arriba -- si falla (sin red, API caída) no pasa nada, ver
        // VersionChecker.hpp.
        versionChecker.comprobar();
    }
    Connections {
        target: Tema
        function onTemaActualChanged() { ajustesPersistentes.temaGuardado = Tema.temaActual; }
    }
    Connections {
        target: Idioma
        function onActualChanged() { ajustesPersistentes.idiomaGuardado = Idioma.actual; }
    }
    Connections {
        target: versionChecker
        function onHayVersionNuevaChanged() {
            if (versionChecker.hayVersionNueva) {
                bannerVersionNueva.mostrar(versionChecker.versionRemota, versionChecker.urlRelease);
            }
        }
    }
    // ── Ajustes ──────────────────────────────────────────────────────────
    // Desactivado por defecto (misma decisión que en escritorio).
    property bool sonidoActivado: false
    // "Confirmar antes de ALL-IN" -- no existía en móvil (el botón ALL
    // pedía confirmación SIEMPRE, sin ajuste que lo controle). Mismo
    // criterio que escritorio: desactivado por defecto, sin persistir.
    property bool confirmarAllIn: false
    // Pestaña activa de la pantalla Cuenta (riel): 0=Perfil, 1=Progreso,
    // 2=Logros, 3=Personalizar. Mismo criterio que escritorio.
    property int pestanaCuentaActual: 0
    // Pestaña de Amigos: 0 = amigos, 1 = añadir (buscar y recientes), 2 = solicitudes.
    property int pestanaSocialActual: 0
    function abrirPestanaSocial(indice) {
        pestanaSocialActual = indice;
        mensajeErrorSocial = "";
        if (indice === 0) {
            redcliente.listarAmigos(servidorHost, servidorPuerto);
            redcliente.listarResumenChats(servidorHost, servidorPuerto);
        }
        else if (indice === 1) redcliente.listarJugadoresRecientes(servidorHost, servidorPuerto);
        else if (indice === 3) redcliente.listarBloqueados(servidorHost, servidorPuerto);
        else redcliente.listarSolicitudesPendientes(servidorHost, servidorPuerto);
    }

    // ── Sesión / red ─────────────────────────────────────────────────────
    property string nombreJugador: ""
    // Token de sesión de la cuenta activa ("" = invitado o sin sesión) --
    // persistido vía Settings.tokenGuardado (alias de arriba).
    property string tokenSesion: ""
    // Foto de avatar (2026-10-02) -- ver el comentario gemelo en el Main.qml de escritorio.
    property int miAccountId: 0
    onTokenSesionChanged: if (tokenSesion === "") { miAccountId = 0; statsLeidas = false; statsCodigoDesde = -1; }
    property bool subiendoFotoPerfil: false
    property string errorFotoPerfil: ""
    // Evita una carrera real en dispositivo (no se ve en el PC de prueba,
    // donde todo es local e instantáneo): la reautenticación silenciosa de
    // Component.onCompleted puede tardar en responder, y "Entrar como
    // invitado" se habilita en cuanto conectadoAlServidor lo hace (una
    // sonda de red aparte, normalmente más rápida). Si el usuario pulsa
    // invitado antes de que la reautenticación responda, un onLoginOk
    // tardío volvía a rellenar tokenSesion segundos después -- la sección
    // Cuenta del cajón de Ajustes reaparecía sola aun jugando de invitado
    // (bug real reportado). true en cuanto la identidad de esta sesión
    // queda decidida (invitado explícito, o login/registro con éxito);
    // onLoginOk/onRegistroOk ignoran cualquier respuesta que llegue
    // después de eso.
    property bool decisionInicioTomada: false
    // "Entrando…" en el botón mientras viaja el login: con el margen de 12 s
    // de las peticiones de cuenta (NetworkClient::kTimeoutCuentaMs), sin esto
    // parecía que el botón no hacía nada, y se pulsaba otra vez.
    property bool enviandoLogin: false
    // Ver onReautenticacionSinRespuesta.
    property bool reautenticacionPendiente: false
    // Compartido por las pantallas Login y Registro, y por la sección
    // Cuenta del cajón de ajustes -- se limpia al entrar en cualquiera de
    // ellas o al reintentar, para no dejar visible el error de un intento
    // anterior.
    property string mensajeErrorLogin: ""
    // La sesión dejó de valer (se cambió la contraseña en otro sitio, o suspendida): a volver a
    // entrar, con el nombre ya puesto y diciendo por qué. En una mesa no se corta la partida:
    // se mira otra vez al volver.
    function sesionPerdida(mensaje) {
        if (tokenSesion === "" || pantalla === "Partida" || pantalla === "Lobby") return;
        pantallaAcceso.usuario = nombreJugador;
        redcliente.olvidarSesion();
        tokenSesion = "";
        nombreJugador = "";
        decisionInicioTomada = false;
        ajustesAbiertos = false;
        popupDatosCuenta.close();
        modeloBloqueados.clear();
        mensajeErrorLogin = mensaje || "error_sesion_caducada";
        pantalla = "Login";
    }
    // Las peticiones de Cuenta (nombre, contraseña, código) también pueden toparse con eso.
    function tratarErrorCuenta(mensaje) {
        if (mensaje === "error_sesion_caducada") sesionPerdida(mensaje);
        else mensajeErrorLogin = mensaje;
    }
    // Recién dado, para enseñarlo una vez (pantalla "Codigo").
    property string codigoRecuperacionNuevo: ""
    function guardarImagen(imagen, nombre) { return (navegador || fotoHelper).guardarImagen(imagen, nombre); }
    property string servidorHost: SERVER_HOST_DEFAULT
    property int servidorPuerto: SERVER_PORT_DEFAULT
    // Estado de conectividad mostrado en Inicio -- mismo mecanismo que
    // escritorio (comprobandoConexion distingue "aún no sabemos" de "ya
    // sabemos que no hay servidor", para no enseñar el aviso rojo un
    // instante antes de tener respuesta real).
    property bool conectadoAlServidor: false
    property bool comprobandoConexion: true
    // Sonda periódica mientras se está en Inicio -- host/puerto son fijos
    // en tiempo de ejecución, así que no hace falta relanzarla por ningún
    // cambio de ajustes, solo al llegar a esta pantalla y cada intervalo
    // mientras se siga en ella. triggeredOnStart dispara una comprobación
    // inmediata tanto al arrancar la app como al volver a Inicio.
    Timer {
        interval: 12000
        running: ventana.pantalla === "Inicio"
        repeat: true
        triggeredOnStart: true
        onTriggered: redcliente.comprobarConexion(ventana.servidorHost, ventana.servidorPuerto)
    }
    // Lo que ven los amigos que estás haciendo. En diferido: al terminar una partida cambian
    // varias cosas seguidas y solo cuenta cómo quedan.
    readonly property string actividad: pantalla !== "Partida" ? ""
                                        : retoEnCurso !== "" ? "reto"
                                        : modoOfflineActivo || salaConBots ? "bots" : "mesa"
    onActividadChanged: Qt.callLater(contarActividad)
    function contarActividad() { modoJuego.setActividad(actividad); }
    // Compartido entre Inicio y Salas — las dos pueden iniciar una conexión
    // (refrescarSalas/unirseASala/cargarPartidaGuardada) y un fallo puede
    // llegar estando en cualquiera de las dos.
    property string mensajeErrorConexion: ""
    // Mismo criterio que escritorio (ver Main.qml de qml/): se autolimpia
    // a los 5s en vez de quedarse hasta la próxima acción que lo reasigne.
    onMensajeErrorConexionChanged: {
        if (mensajeErrorConexion !== "") timerErrorConexion.restart();
    }
    Timer {
        id: timerErrorConexion
        interval: 5000
        onTriggered: {
            mensajeErrorConexion = "";
            interval = 5000;
        }
    }
    // Reconexión automática (60s, mismo mecanismo que ncurses/escritorio)
    // — más importante aún en móvil, donde cambiar de wifi o mandar la
    // app a segundo plano corta la conexión con mucha más frecuencia
    // que en un PC.
    property bool reconectandoAhora: false
    property int segundosReconexion: 0
    property bool viendoGuardadas: false
    // Deslizar-hacia-abajo-para-refrescar (pull-to-refresh) en las listas
    // de Salas/Guardadas -- puestas a true al soltar por debajo del
    // umbral, a false en cuanto llega la respuesta del servidor.
    /// El servidor se va a reiniciar (Cierre.hpp): hora en segundos a la que se guardan las mesas
    /// que sigan jugando. Hasta entonces no abre ninguna. 0 = no se reinicia.
    property real cierreServidorA: 0
    readonly property bool mesasCerradas: cierreServidorA > 0
    property int minutosCierre: 0
    function contarCierre() { minutosCierre = Math.max(0, Math.ceil((cierreServidorA - Date.now() / 1000) / 60)); }
    onCierreServidorAChanged: contarCierre()
    Timer { interval: 5000; repeat: true; running: ventana.mesasCerradas; onTriggered: ventana.contarCierre() }
    property bool refrescandoSalas: false
    property string _salasCsv: ""
    /// Con la lista delante se mantiene al día sola: nadie adivina que hay que tirar de ella.
    Timer {
        interval: 6000
        repeat: true
        // Con las mesas cerradas, en cualquier menú: así se sabe cuándo vuelven.
        running: (ventana.mesasCerradas ? ventana.pantalla !== "Partida" : ventana.pantalla === "Salas" && !ventana.viendoGuardadas)
                 && !ventana.sesionOffline
                 && Qt.application.state >= Qt.ApplicationInactive  // a la vista, aunque sin el foco
        onTriggered: redcliente.refrescarSalas(ventana.servidorHost, ventana.servidorPuerto)
    }
    property bool refrescandoGuardadas: false
    // Qué archivo está renombrando el popup compartido campoRenombrar
    // (una sola instancia para toda la lista).
    property string archivoARenombrar: ""
    ListModel { id: salasDisponibles }
    ListModel { id: guardadasDisponibles }
    // ── Ranking global -- mismo criterio que escritorio (ver Main.qml de
    // qml/): rankingCrudo sin ordenar, reordenarRanking() reconstruye
    // rankingModel según la pestaña elegida sin volver a preguntar al
    // servidor.
    property var rankingCrudo: []
    // 0 = más victorias, 1 = mejor ratio, 2 = Elo (Fase M3 del port de
    // progresión a móvil, 2026-09-01) -- pestaña por defecto al ENTRAR
    // (mide habilidad, no dedicación), mismo criterio que escritorio.
    property int ordenRankingActual: 2
    ListModel { id: rankingModel }
    // Podio (Fase M3) -- top 3 de la pestaña activa, mismo criterio que
    // escritorio: array de JS normal (máx. 3), "" si aún no hay 3
    // cuentas en el ranking.
    property var rankingPodio: []

    // ── Logros (Fase 4 del sistema de progresión) -- Fase M1 del port a
    // móvil (2026-09-01, ver memoria qt_mobile_progression_port_plan).
    ListModel { id: logrosModel }

    // ── Tienda (Fase 5) -- catálogo crudo + los 2 helpers para resolver
    // un título ajeno (ver PopupPerfilJugador.qml), Fase M0 del port de
    // progresión a móvil (2026-09-01, ver memoria
    // qt_mobile_progression_port_plan). La pantalla Tienda en sí
    // (comprar/equipar, pestaña propia en el riel) es la Fase M2, mismo
    // turno -- port directo de escritorio (catálogo + búsqueda + selector
    // de carta), con la MISMA diferencia deliberada que Personalizar: sin
    // previsualización al pasar el dedo.
    property var tiendaCrudo: []
    function objetoTiendaPorCodigo(codigo) {
        if (codigo === "") return null;
        for (var i = 0; i < tiendaCrudo.length; i++) {
            if (tiendaCrudo[i].codigo === codigo) return tiendaCrudo[i];
        }
        // De temporada y fuera del catálogo: lo lleva puesto otra persona.
        const nombre = Temporadas.nombreObjeto(codigo);
        if (nombre !== "") return { codigo: codigo, nombre: nombre, rareza: "oro" };
        return null;
    }
    // Localización del catálogo (logros/tienda) -- ver comentario gemelo
    // en qml/Main.qml. El servidor solo manda texto en español; aquí se
    // busca la traducción por código en Idioma.qml y, si no existe
    // todavía, se cae de vuelta al texto tal cual lo mandó el servidor
    // (nunca a la clave literal, que aquí sería una clave construida sin
    // sentido para el jugador).
    function nombreLogroLocalizado(codigo, nombreServidor) {
        var clave = "logro_" + codigo + "_nombre";
        var t = Idioma.t(clave);
        return t === clave ? nombreServidor : t;
    }
    function descripcionLogroLocalizado(codigo, descripcionServidor) {
        var clave = "logro_" + codigo + "_descripcion";
        var t = Idioma.t(clave);
        return t === clave ? descripcionServidor : t;
    }
    function nombreObjetoLocalizado(codigo, nombreServidor) {
        var deTemporada = Temporadas.nombreObjeto(codigo);
        if (deTemporada !== "") return deTemporada;
        var clave = "objeto_" + codigo + "_nombre";
        var t = Idioma.t(clave);
        return t === clave ? nombreServidor : t;
    }
    // tienda.logroNombre llega del servidor YA resuelto a español (no hay
    // logroCodigo en el protocolo) -- mapa inverso fijo para poder
    // localizarlo igual que el resto. Peor caso si un nombre no está en
    // este mapa: ese campo concreto se queda en español.
    function codigoLogroPorNombre(nombreEs) {
        var mapa = {
            "Primera sangre": "primera_sangre",
            "Trasnochador": "trasnochador",
            "Club de los Cien": "club_de_los_cien",
            "Manos de Hierro": "manos_de_hierro",
            "Círculo cerrado": "circulo_cerrado",
            "El Farolero": "el_farolero",
            "El Fénix": "el_fenix",
            "La Corona": "la_corona",
            "Escalera de Color": "escalera_color",
            "Póker de Ases": "poker_ases",
            "Rey de la Mesa": "barrida_total",
            "Centurión": "centurion",
            "Aprendiz de mesa": "reto_solitario_1",
            "Cazador de mesa llena": "reto_solitario_2",
            "Duelista": "reto_solitario_3",
            "Rápido y certero": "reto_solitario_4",
            "Rey del Solitario": "reto_solitario_5",
            "Jugador constante": "jugador_constante"
        };
        return mapa[nombreEs] || "";
    }
    // Mensajes del servidor con un dato variable dentro -- ver el
    // comentario gemelo en qml/Main.qml.
    function resolverMensajeServidor(mensaje) {
        if (mensaje.indexOf("sancion_suspendida:") === 0) {
            var s = mensaje.substring(19).split("|");
            var motivo = Idioma.t("motivo_" + s[1]);
            return s[0] === "0" ? Idioma.tf("sancion_siempre", [motivo])
                                : Idioma.tf("sancion_suspendida", [Idioma.fechaHora(s[0]), motivo]);
        }
        var i = mensaje.indexOf(":");
        if (i < 0) return Idioma.t(mensaje);
        return Idioma.tf(mensaje.substring(0, i), [mensaje.substring(i + 1)]);
    }
    // Nombre de combinación de póker -- ver el comentario gemelo en
    // qml/Main.qml.
    function comboLocalizado(comboEs) { return Idioma.combo(comboEs); }
    function colorRareza(r) {
        return r === "oro" ? "#e3bb82" : r === "plata" ? "#9aa4ab" : r === "bronce" ? "#c98f5f" : "#7d848f";
    }
    property int pestanaTiendaActual: 0  // 0 = Marco (textura/efecto/decoraciones), 1 = Mesa (reverso de cartas), 2 = Perfil (títulos)
    // Búsqueda en vivo del catálogo -- mismo criterio que escritorio,
    // filtra sobre tiendaCrudo sin pedir nada nuevo al servidor.
    property string busquedaTienda: ""
    // Carta elegida en PopupSeleccionCarta -- "" = ninguna. Solo ELIGE
    // (y se cierra); comprar/equipar de verdad pasa por los botones de
    // la propia tarjeta "Carta de póker" de la Tienda, que miran esta
    // property para saber cuál es "la elegida".
    property string cartaSeleccionada: ""
    function infoCartaSeleccionada() {
        for (var i = 0; i < tiendaCrudo.length; i++) {
            if (tiendaCrudo[i].codigo === cartaSeleccionada) return tiendaCrudo[i];
        }
        return null;
    }
    // Previsualización en vivo del avatar (Fase M2.1, 2026-09-02, pedido
    // explícito: "no existe preview en tienda... en movil pulsar en el
    // cuadro" -- port directo de escritorio, mismo criterio SIN estado
    // pegajoso). En escritorio se dispara con el ratón encima
    // (hoverEnabled + onEntered/onExited); en móvil no hay hover táctil,
    // así que el equivalente real es "mientras el dedo está apoyado"
    // (MouseArea.pressed) -- se ve mientras tocas la tarjeta, desaparece
    // al soltar, igual de efímera que el hover.
    property string previewCodigo: ""
    property string previewCategoria: ""
    function valorPreview(categoria, valorReal) {
        if (previewCategoria === categoria && previewCodigo !== "") return previewCodigo;
        return valorReal || "";
    }
    // Cambia el objeto en preview de una sola vez -- ver el comentario gemelo
    // en qml/Main.qml: con la categoría nueva y el código viejo todavía
    // puesto, valorPreview() le pasaba un instante ese código a otra capa.
    function fijarPreview(categoria, codigo) {
        previewCodigo = "";
        previewCategoria = categoria;
        previewCodigo = codigo;
    }
    // Acabado en la vista previa: el de la decoración que llevas puesta,
    // salvo que estés previsualizando OTRA de esa categoría -- entonces el
    // del marco (""), que es con el que se equiparía por defecto.
    function acabadoPreview(categoria, codigoReal, acabadoReal) {
        if (previewCategoria === categoria && previewCodigo !== "" && previewCodigo !== codigoReal) return "";
        return acabadoReal || "";
    }

    // ── Acabado al equipar (fase 2 del material) ─────────────────────────
    // Pedido del usuario (2026-09-10): "al equipar un cosmético que tiene
    // color intercambiable, antes de equiparse salta una ventana flotante
    // donde eliges el color, y luego sigue la asignación normal". Solo si es
    // una decoración de metal y hay de verdad dónde elegir (con marco de
    // hierro solo cabe el hierro); quitar (codigo "") nunca pregunta. Para
    // cambiarle el metal a una que ya llevas: quitarla y volver a equiparla.
    readonly property string marcoPropio: Tema.marcoPorPartidasGanadas(statsPartidasGanadas, statsTieneMarcoBasico)
    // Loadout propio (para pintar tu asiento en partidas locales, ver onEstadoMesaActualizado).
    readonly property var miLoadoutLocal: redcliente.loadoutMarco || ({})
    // Sin marco todavía (ninguna partida ganada), los accesorios se
    // previsualizan con Hierro -- el marco de la primera victoria -- y un
    // aviso bajo el avatar lo dice (decisión del usuario, 2026-09-10). Antes
    // salía el avatar sin marco, y todo lo que se monta sobre el metal
    // (engaste de las gemas, respaldo de los naipes, aro del "pulso") se
    // pintaba en negro. Los títulos no pasan por aquí: no van en el marco.
    readonly property bool sinMarcoPropio: Tema.metalesHasta(marcoPropio).length === 0
    readonly property bool previsualizandoConHierro: sinMarcoPropio && previewCodigo !== "" && previewCategoria !== "titulo"
    readonly property string marcoPreview: previsualizandoConHierro ? "hierro" : marcoPropio
    // Tapete: se compra el TIPO y el color/madera se elige aquí (ver PopupTapete.qml).
    // El loadout guarda "tipo:variante".
    function abrirPopupTapete(codigo) {
        // Foto propia (2026-10-03): no hay color que elegir, sino la foto --
        // subirla, cambiarla o equiparla desde PopupFotoMesa.
        if (codigo === "tapete_foto") {
            var infoFoto = objetoTiendaPorCodigo(codigo);
            popupFotoMesa.abrir(infoFoto ? infoFoto.nombre : codigo,
                                redcliente.loadoutMarco.tapete === "tapete_foto",
                                ventana.construirPresetsMesa());
            ventana.listarPresetsMesa();
            return;
        }
        // Los de temporada van con su color: no hay variante que elegir.
        if (Temporadas.leer(codigo) !== null) {
            var fila = objetoTiendaPorCodigo(codigo);
            redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, fila.categoria, codigo);
            return;
        }
        var info = objetoTiendaPorCodigo(codigo);
        // "tapete_borde" (capas de tapete, 2026-09-30) tiene sus propias
        // maderas, guardadas por separado de la base -- mismo popup de
        // variante, distinto slot/campo de loadout.
        var esBorde = info && info.categoria === "tapete_borde";
        var slot = esBorde ? "tapete_borde" : "tapete";
        var actual = (esBorde ? redcliente.loadoutMarco.tapeteBorde : redcliente.loadoutMarco.tapete) || "";
        var partes = actual.split(":");
        var equipado = partes[0] === codigo;
        popupTapete.abrir(slot, codigo, info ? info.nombre : codigo, equipado && partes.length > 1 ? partes[1] : "", equipado);
    }
    function equiparConAcabado(slot, codigo) {
        // Elegir palo (2026-10-01): "Mano Real"/"Escalera de Color" abren
        // su propio popup de palo en vez de equiparse directo -- solo al
        // EQUIPAR (codigo real); quitar (codigo === "") sigue el camino
        // normal de abajo, no necesita elegir nada.
        if (codigo === "mano_real" || codigo === "escalera_diamantes") {
            var info = objetoTiendaPorCodigo(codigo);
            var paloActual = redcliente.loadoutMarco.decoracionSuperior === codigo
                              ? (redcliente.loadoutMarco.acabadoSuperior || "") : "";
            popupPalo.abrir(codigo, info ? info.nombre : codigo, paloActual);
            return;
        }
        // Fichas orbitando (2026-10-04): al equipar sale el selector de color.
        if (codigo === "destello") {
            var infoFichas = objetoTiendaPorCodigo(codigo);
            var colorFichasActual = (redcliente.loadoutMarco.efecto || "").indexOf(":") >= 0
                                    ? redcliente.loadoutMarco.efecto.split(":")[1] : "";
            popupColorFicha.abrir(codigo, infoFichas ? infoFichas.nombre : codigo, colorFichasActual);
            return;
        }
        if (codigo === "" || !Tema.decoracionesMetalicas[codigo] || Tema.metalesHasta(marcoPropio).length < 2) {
            redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, slot, codigo);
            return;
        }
        popupAcabado.abrir(slot, codigo, marcoPropio);
    }
    // "Lo mío": solo lo que ya tienes, para ponértelo.
    property bool tiendaSoloMio: false
    function calcularFilasTienda() {
        var categoriasMarco = ["textura", "efecto", "decoracion_lateral", "decoracion_superior"];
        var busqueda = busquedaTienda.trim().toLowerCase();
        var esCartaBaraja = function(o) { return o.codigo.indexOf("carta_") === 0; };

        // Las 52 cartas sueltas no se listan como tarjetas propias -- van
        // todas dentro del selector "+" (PopupSeleccionCarta).
        var filas = tiendaCrudo.filter(function(o) {
            if (esCartaBaraja(o)) return false;
            // 0 = Marco (textura/efecto/decoraciones), 1 = Mesa (reverso de
            // cartas -- Fase 1 de "segunda ola de cosméticos", 2026-09-17),
            // 2 = Perfil (títulos).
            var pasaPestana = ventana.pestanaTiendaActual === 0
                   ? categoriasMarco.indexOf(o.categoria) >= 0
                   : ventana.pestanaTiendaActual === 1
                   ? (o.categoria === "reverso_carta" || o.categoria === "tapete" || o.categoria === "tapete_borde" || o.categoria === "efecto_allin")
                   : o.categoria === "titulo";
            var pasaBusqueda = busqueda === "" || o.nombre.toLowerCase().indexOf(busqueda) >= 0;
            // De temporada solo sale lo que ya es tuyo y lo que se vende ahora: los premios
            // y lo demás se enseñan juntos en la vitrina (PantallaTemporada).
            var pasaTemporada = !o.temporada || o.poseido === 1 || o.via === "tienda";
            return pasaPestana && pasaBusqueda && pasaTemporada && (!ventana.tiendaSoloMio || o.poseido === 1);
        });

        // Tarjeta sintética representando la baraja entera -- mismo
        // criterio que escritorio.
        if (ventana.pestanaTiendaActual === 0) {
            var cartas = tiendaCrudo.filter(esCartaBaraja);
            var nombreBaraja = Idioma.t("nombre_carta_baraja");
            var pasaBusquedaBaraja = busqueda === "" || nombreBaraja.toLowerCase().indexOf(busqueda) >= 0;
            var algunaPoseida = cartas.some(function(c) { return c.poseido === 1; });
            if (pasaBusquedaBaraja && cartas.length > 0 && (!ventana.tiendaSoloMio || algunaPoseida)) {
                var lateral1 = redcliente.loadoutMarco.decoracionLateral1 || "";
                var lateral2 = redcliente.loadoutMarco.decoracionLateral2 || "";
                var algunaEquipada = cartas.some(function(c) {
                    return c.codigo === lateral1 || c.codigo === lateral2;
                });
                filas.push({
                    codigo: "_baraja",
                    categoria: "decoracion_lateral",
                    nombre: nombreBaraja,
                    precioTreboles: 30,
                    nivelMinimo: 1,
                    esDeLogro: 0,
                    poseido: algunaPoseida ? 1 : 0,
                    equipado: algunaEquipada ? 1 : 0
                });
            }
        }

        // Orden de la tienda: arriba lo que se puede COMPRAR, por nivel y, dentro
        // del nivel, por precio ascendente; debajo lo que se consigue por LOGRO;
        // y abajo del todo lo que ya tienes. Cada grupo se ordena igual.
        var grupoTienda = function(o) {
            if (o.poseido === 1) return 2;
            return (o.esDeLogro === 1 || o.esDeLogro === true) ? 1 : 0;
        };
        filas.sort(function(a, b) {
            var g = grupoTienda(a) - grupoTienda(b);
            if (g !== 0) return g;
            if (!a.temporada !== !b.temporada) return a.temporada ? -1 : 1;  // las de temporada, primero
            if (a.nivelMinimo !== b.nivelMinimo) return a.nivelMinimo - b.nivelMinimo;
            if (a.precioTreboles !== b.precioTreboles) return a.precioTreboles - b.precioTreboles;
            return a.nombre.localeCompare(b.nombre);
        });

        return filas;
    }
    // Poner y quitar: las decoraciones laterales eligen lado, los tapetes color, y las
    // de metal acabado; el resto se pone directamente.
    function ponerObjeto(codigo, categoria) {
        if (categoria === "decoracion_lateral") {
            var info = objetoTiendaPorCodigo(codigo);
            popupAcabado.abrirLateral(codigo, info ? info.nombre : codigo, marcoPropio,
                                      redcliente.loadoutMarco.decoracionLateral1 === codigo,
                                      redcliente.loadoutMarco.decoracionLateral2 === codigo);
        } else if (categoria === "tapete" || categoria === "tapete_borde") abrirPopupTapete(codigo);
        else equiparConAcabado(categoria, codigo);
    }
    function quitarObjeto(codigo, categoria) {
        var slots = categoria !== "decoracion_lateral" ? [categoria]
            : ["decoracion_lateral_1", "decoracion_lateral_2"].filter(function(slot, i) {
                return redcliente.loadoutMarco[i === 0 ? "decoracionLateral1" : "decoracionLateral2"] === codigo; });
        for (var i = 0; i < slots.length; i++)
            redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, slots[i], "");
    }

    property string mensajeTienda: ""
    property string mensajeTorneos: ""
    // Iconos de decoración -- mismo criterio que Avatar.qml::
    // rutaIconoDecoracion() (el nombre de fichero es el propio código).
    function rutaIconoObjetoTienda(codigo, categoria) {
        var base = "qrc:/qt/qml/PokerQuick/assets/iconos/";
        // "palos_en_fila" tenía aquí su propio case (devolvía suit_club.png
        // como representante de los cuatro palos). Desde 2026-09-09 la
        // placa con los cuatro va compuesta en el propio PNG
        // (scripts/generar_iconos.sh), así que cumple la regla del nombre
        // y cae sola en el return de más abajo -- un caso especial menos.
        switch (codigo) {
        case "": return "";
        case "mano_real":
            return base + "carta_ace_picas.png";
        case "escalera_diamantes":
            return base + "carta_7_diamantes.png";
        case "cuatro_ases":
            return base + "carta_ace_corazones.png";
        // Representativo -- el selector "+" tiene las 52. Faltaba aquí y no en
        // escritorio: la miniatura pedía "_baraja.png", que no existe
        // ("Cannot open", log del móvil del 2026-09-10).
        case "_baraja":
            return base + "carta_ace_picas.png";
        }
        if (categoria === "decoracion_lateral" || categoria === "decoracion_superior" ||
            categoria === "reverso_carta") {
            return base + codigo + ".png";
        }
        // Un símbolo genérico por categoría (no por objeto suelto, a
        // diferencia de las decoraciones) -- pedido explícito 2026-09-02:
        // "necesitamos un simbolo de efecto y textura para poner en las
        // esquinas de las tarjetas que ahora mismo estan vacias". Gema
        // facetada (lorc_gems, game-icons.net) para textura, llama
        // (carl-olsen_flame, game-icons.net) para efecto -- las dos
        // recoloreadas al dorado del tema al convertirlas, igual que el
        // resto del catálogo de iconos.
        if (categoria === "textura") return base + "textura_generica.png";
        if (categoria === "efecto") return base + "efecto_generico.png";
        return "";
    }
    property var rankingTemporada: []
    function reordenarRanking() {
        // Con un servidor anterior no hay filas de temporada: se ordena por puntos como siempre.
        var deTemporada = ordenRankingActual === 2 && hayTemporada;
        var filas = (deTemporada ? rankingTemporada : rankingCrudo).slice();
        if (ordenRankingActual === 0) {
            filas.sort((a, b) => b.partidasGanadas - a.partidasGanadas);
        } else if (ordenRankingActual === 1) {
            filas.sort((a, b) => (b.partidasGanadas / b.partidasJugadas) -
                                  (a.partidasGanadas / a.partidasJugadas));
        } else if (!deTemporada) {
            filas.sort((a, b) => b.elo - a.elo);
        }
        // "posicion" es el puesto REAL -- se guarda ANTES de repartir
        // entre podio/resto, mismo motivo que escritorio: la lista de
        // abajo empieza en el 4º puesto pero debe seguir mostrando "4",
        // "5"... no reiniciar en "1".
        // En temporada, 0 = todavía no opta al podio: va en la lista, sin puesto.
        for (var i = 0; i < filas.length; i++) {
            filas[i].posicion = deTemporada ? filas[i].puesto : i + 1;
            if (filas[i].rivales === undefined) filas[i].rivales = 0;
        }

        // Podio: top 3 aparte, la lista de siempre sigue desde el 4º
        // puesto -- mismo criterio que escritorio, sin duplicar el top 3.
        // Con menos de tres clasificados, los que haya: los demás puestos salen libres.
        var enPodio = 0;
        while (enPodio < 3 && enPodio < filas.length && filas[enPodio].posicion > 0) enPodio++;
        rankingPodio = filas.slice(0, enPodio);
        var resto = filas.slice(enPodio);
        rankingModel.clear();
        for (var i = 0; i < resto.length; i++) rankingModel.append(resto[i]);
        Qt.callLater(pantallaRanking.irAMi);
    }
    // ── Social -- mismo criterio que escritorio (ver Main.qml de qml/) ──
    ListModel { id: modeloAmigos }
    ListModel { id: modeloBusqueda }
    ListModel { id: modeloRecientes }
    ListModel { id: modeloSolicitudes }
    ListModel { id: modeloBloqueados }
    property string pendienteSolicitudUsername: ""
    property string mensajeErrorSocial: ""
    // ── Amigos + chat fusionados (Cerrar Social v1) ─────────────────────
    // Mismo criterio que escritorio (ver Main.qml de qml/): "Chats" no es
    // una pestaña aparte, cada fila de Amigos ya muestra presencia Y el
    // último mensaje. modeloResumenChats es la fuente cruda; modeloAmigosConChat
    // es el cruce por accountId que de verdad pinta la lista.
    ListModel { id: modeloResumenChats }
    ListModel { id: modeloAmigosConChat }
    function reconstruirModeloAmigosConChat() {
        var resumenPorId = {};
        for (var i = 0; i < modeloResumenChats.count; i++) {
            var r = modeloResumenChats.get(i);
            resumenPorId[r.accountId] = r;
        }
        modeloAmigosConChat.clear();
        for (var j = 0; j < modeloAmigos.count; j++) {
            var a = modeloAmigos.get(j);
            var r2 = resumenPorId[a.accountId];
            modeloAmigosConChat.append({
                accountId: a.accountId,
                username: a.username,
                estado: a.estado,
                ultimoTexto: r2 ? r2.ultimoTexto : "",
                // !! fuerza booleano de verdad -- mismo bug/arreglo que
                // escritorio (parsearFilasChat() en C++ manda "0"/"1" como
                // número, no bool; sin el !!, el primer amigo sin chat aún
                // fija el rol de ListModel como Bool y el siguiente con
                // chat rompe "Can't assign to existing role... of
                // different type").
                ultimoEsMio: r2 ? !!r2.ultimoEsMio : false,
                noLeidos: r2 ? r2.noLeidos : 0,
                // Personalización del amigo, para pintar su avatar completo
                // en la tarjeta (campo "avatares" de AMIGOS_LISTA). Un
                // servidor anterior no lo manda: valores por defecto.
                partidasGanadas: a.partidasGanadas || 0,
                tieneMarcoBasico: !!a.tieneMarcoBasico,
                textura: a.textura || "",
                efecto: a.efecto || "",
                decoracionLateral1: a.decoracionLateral1 || "",
                decoracionLateral2: a.decoracionLateral2 || "",
                decoracionSuperior: a.decoracionSuperior || "",
                acabadoLateral1: a.acabadoLateral1 || "",
                acabadoLateral2: a.acabadoLateral2 || "",
                acabadoSuperior: a.acabadoSuperior || ""
            });
            // Cabecera del chat flotante al día si está abierta justo para
            // este amigo -- mismo criterio que escritorio (chatAmigoSeleccionadoEstado).
            if (popupChatDirecto.accountId === a.accountId) popupChatDirecto.estado = a.estado;
        }
    }
    // El estado "pendiente" viene del SERVIDOR (ver el comentario largo en
    // Main.qml de qml/) -- esta función solo hace la actualización
    // optimista de la fila recién mandada, sin esperar a la próxima
    // búsqueda.
    function marcarPendienteEnModelos(username) {
        for (var i = 0; i < modeloBusqueda.count; i++) {
            if (modeloBusqueda.get(i).username === username) modeloBusqueda.setProperty(i, "pendiente", 1);
        }
        for (var j = 0; j < modeloRecientes.count; j++) {
            if (modeloRecientes.get(j).username === username) modeloRecientes.setProperty(j, "pendiente", 1);
        }
    }
    // ── Estadísticas propias (pestaña Cuenta del cajón) ─────────────────
    property int statsManosJugadas: 0
    property int statsManosGanadas: 0
    property int statsPartidasJugadas: 0
    property int statsPartidasGanadas: 0
    // Fase M0 del port de progresión a móvil (2026-09-01, ver memoria
    // qt_mobile_progression_port_plan) -- sin esto, el marco Hierro
    // (ganado también contra bots) nunca se activaba en el propio avatar
    // de Cuenta, solo el tier real desde partidasGanadas.
    property bool statsTieneMarcoBasico: false
    // Fase M1 del port de progresión a móvil (2026-09-01) -- XP total,
    // para la pestaña Progreso (Cuenta). Sin esto móvil no tenía forma
    // de saber en qué nivel está el jugador.
    /// ¿Han llegado ya las estadísticas de esta cuenta? Hasta entonces no se sabe el nivel ni
    /// los Tréboles: enseñar "Nivel 1" sería mentira.
    property bool statsLeidas: false
    readonly property bool cargandoCuenta: tokenSesion !== "" && !sesionOffline && !statsLeidas
    property int statsXpTotal: 0
    property int statsRachaActual: 0
    property int statsRachaMaxima: 0
    property int statsMayorBote: 0
    property string statsMejorManoNombre: ""
    property int statsMejorManoFecha: 0
    property int statsVecesCartaAlta: 0
    property int statsVecesPareja: 0
    property int statsVecesDoblePareja: 0
    property int statsVecesTrio: 0
    property int statsVecesEscalera: 0
    property int statsVecesColor: 0
    property int statsVecesFullHouse: 0
    property int statsVecesPoker: 0
    property int statsVecesEscaleraColor: 0
    property int statsVecesEscaleraReal: 0
    // Fase M1 del port de progresión a móvil (2026-09-01) -- para
    // progresoLogro() en la pestaña Logros ("cuánto te queda").
    property int statsVecesGanoSinShowdown: 0
    property int statsRachaManosGanadas: 0
    // Bloque de logros 2026-10-01, expuestas 2026-10-02 (mismo motivo que
    // escritorio -- antes solo vivían en el servidor, nunca se leían de
    // vuelta, así que los 5 caían en "Puntual" por descuido).
    property int statsRachaFaroles: 0
    property int statsVecesRetirado: 0
    property int statsVecesAbandonada: 0
    // Fase M2 del port de progresión a móvil (2026-09-01) -- saldo de
    // Tréboles (precio de la Tienda) y si la cuenta es admin (código de
    // objeto visible en las tarjetas, mismo criterio que escritorio).
    property int statsTreboles: 0
    /// Cuándo se creó el código de recuperación; 0 = no tiene, -1 = no se sabe.
    property real statsCodigoDesde: -1
    property bool statsEsAdmin: false

    // Fase 4 del sistema de progresión: colores/etiquetas de rareza --
    // port directo de escritorio, sin diferencias.
    function etiquetaRareza(r) {
        return r === "oro" ? Idioma.t("marco_oro") : r === "plata" ? Idioma.t("marco_plata")
               : r === "bronce" ? Idioma.t("marco_bronce") : "";
    }
    function logrosDesbloqueados() {
        var n = 0;
        for (var i = 0; i < logrosModel.count; i++) {
            if (logrosModel.get(i).desbloqueado) n++;
        }
        return n;
    }
    // Orden fijo Bronce→Plata→Oro, desbloqueados siempre al final.
    function ordenarLogros(logros) {
        var rango = { "bronce": 0, "plata": 1, "oro": 2 };
        var copia = logros.slice();
        copia.sort(function(a, b) {
            // Primero lo que se puede reclamar, luego lo que falta y al final lo hecho.
            var pa = a.desbloqueado && a.reclamado === 0 ? 0 : a.desbloqueado ? 2 : 1;
            var pb = b.desbloqueado && b.reclamado === 0 ? 0 : b.desbloqueado ? 2 : 1;
            if (pa !== pb) return pa - pb;
            var ra = rango[a.rareza] !== undefined ? rango[a.rareza] : 99;
            var rb = rango[b.rareza] !== undefined ? rango[b.rareza] : 99;
            return ra - rb;
        });
        return copia;
    }
    // "Cuánto te queda" -- solo para los logros con un contador numérico
    // de verdad ya expuesto al cliente, el resto son eventos puntuales.
    function progresoLogro(codigo) {
        if (codigo === "primera_sangre") {
            return Math.min(statsPartidasGanadas, 1) + " / 1";
        }
        if (codigo === "club_de_los_cien") {
            return Math.min(statsManosJugadas, 100) + " / 100";
        }
        // "Centurión" (2026-09-09) -- manos GANADAS, el contrapeso del
        // Club de los Cien, que cuenta las jugadas.
        if (codigo === "centurion") {
            return Math.min(statsManosGanadas, 100) + " / 100";
        }
        if (codigo === "el_farolero") {
            return Math.min(statsVecesGanoSinShowdown, 15) + " / 15";
        }
        if (codigo === "manos_de_hierro") {
            return Math.min(statsRachaManosGanadas, 5) + " / 5";
        }
        // Los 5 del bloque 2026-10-01 (mismo motivo que escritorio).
        if (codigo === "milenario") {
            return Math.min(statsManosJugadas, 1000) + " / 1000";
        }
        if (codigo === "racha_invencible") {
            return Math.min(statsRachaManosGanadas, 10) + " / 10";
        }
        if (codigo === "racha_faroles") {
            return Math.min(statsRachaFaroles, 10) + " / 10";
        }
        if (codigo === "cobarde_detectado") {
            return Math.min(statsVecesRetirado, 200) + " / 200";
        }
        if (codigo === "se_fue_por_tabaco") {
            return Math.min(statsVecesAbandonada, 10) + " / 10";
        }
        return Idioma.t("texto_logro_puntual");
    }

    // ── Progreso de marco de avatar + nivel (pestaña Cuenta > Progreso) ──
    // Fase M1 del port de progresión a móvil (2026-09-01, ver memoria
    // qt_mobile_progression_port_plan) -- port directo de las mismas
    // funciones de escritorio (Main.qml de qml/), sin diferencias.
    function nombreMarco(m) {
        return m === "platino" ? Idioma.t("marco_platino") : m === "oro" ? Idioma.t("marco_oro")
               : m === "plata" ? Idioma.t("marco_plata") : m === "bronce" ? Idioma.t("marco_bronce")
               : m === "hierro" ? Idioma.t("marco_hierro") : Idioma.t("marco_ninguno");
    }
    function nombreProximoMarco(n, tieneMarcoBasico) {
        if (n < 1 && !tieneMarcoBasico) return Idioma.t("marco_hierro");
        if (n < 5) return Idioma.t("marco_bronce");
        if (n < 15) return Idioma.t("marco_plata");
        if (n < 25) return Idioma.t("marco_oro");
        if (n < 50) return Idioma.t("marco_platino");
        return "";  // ya en platino, no hay siguiente
    }
    function proximoUmbralMarco(n, tieneMarcoBasico) {
        if (n < 1 && !tieneMarcoBasico) return 1;
        if (n < 5) return 5;
        if (n < 15) return 15;
        if (n < 25) return 25;
        return 50;
    }
    function umbralAnteriorMarco(n) {
        if (n < 1) return 0;
        if (n < 5) return 1;
        if (n < 15) return 5;
        if (n < 25) return 15;
        return 25;
    }
    // Fase 2 del sistema de progresión: nivel 1→2 a 150 XP, cada nivel
    // siguiente pide un 20% más que el anterior, sin techo -- el nivel se
    // CALCULA aquí a partir de xpTotal en vez de guardarse aparte.
    function progresoNivel(xpTotal) {
        var nivel = 1;
        var umbral = 150;
        var restante = xpTotal;
        while (restante >= umbral) {
            restante -= umbral;
            nivel++;
            umbral = Math.round(umbral * 1.2);
        }
        return { nivel: nivel, xpEnNivel: restante, xpParaSiguiente: umbral };
    }
    property var progresoNivelActual: progresoNivel(statsXpTotal || 0)

    // ── Lobby ────────────────────────────────────────────────────────────
    property string codigoSalaPropia: ""
    // El sala_id propio -- mismo motivo que en escritorio: antes solo lo
    // conocía quien CREABA la sala (SALA_CREADA); ahora también llega al
    // unirse (SALA_UNIDA). Necesario para invitarASala() desde el Lobby.
    property string salaIdPropia: ""
    property string nombresEsperadosLobby: ""
    property string hostActual: ""
    // soyHost es SIEMPRE verdad de servidor (ver Main.qml de qml/, mismo
    // criterio): se recalcula comparando el "host" que manda
    // LOBBY_UPDATE/PARTIDA_INICIADA contra nombreJugador, ya corregido al
    // nombre real vía onNombreAsignado(). El flag local optimista de
    // antes (creadorDeLaSala) hacía que cualquiera que pulsase "Reanudar"
    // en una partida guardada se creyera host, aunque el servidor hubiera
    // asignado el puesto a otro -- bug real reportado en playtest.
    property bool soyHost: false
    // Los dos números de "X / Y listos" -- una property normal en vez de
    // ensamblar el texto ya traducido a mano (ver onLobbyActualizado), así
    // se re-traduce solo si cambia el idioma. Ver el comentario gemelo en
    // qml/Main.qml.
    property int listosActuales: 0
    property int esperadosActuales: 0
    property bool chatActive: false
    // Chat de sala (Lobby + quien espera a sentarse a mitad de partida) y
    // chat de partida (pestaña "Chat" del cajón, solo jugadores ya
    // sentados) van cada uno a su propia lista -- antes compartían una
    // sola (mensajesChat) y se mezclaban sin más: lo que alguien escribía
    // en la sala de espera aparecía igual en el chat de la mano en curso y
    // viceversa. El servidor ya los separa por el campo "canal" del CHAT
    // (ver NetworkObserver::relayPendingChat()/broadcastASala()).
    property string mensajeEnEspera: ""
    property var listaEsperando: []
    ListModel { id: jugadoresConectados }
    ListModel { id: mensajesChatSala }
    ListModel { id: mensajesChatPartida }

    // ── Partida ──────────────────────────────────────────────────────────
    ListModel { id: historial }
    property int objetivoManos: 0
    property int tipoLimiteActual: 0
    property bool permitirRecompraActual: false
    property bool rellenarConBotsActual: false
    property bool preguntarExtensionActual: true
    property string rondaActual: ""
    property int boteActual: 0
    property string turnoNombre: ""
    // Dealer/ciegas de la mano actual (campos "dealer"/"sb"/"bb" de
    // GAME_STATE) -- para los marcadores D/SB/BB de Mesa/Asiento.
    property string dealerNombre: ""
    property string sbNombre: ""
    property string bbNombre: ""
    // "solo_vs_bots" de GAME_STATE (Fase 1 de "segunda ola de
    // cosméticos", 2026-09-17) -- mismo criterio que escritorio: true
    // por defecto, más seguro que forzar el reverso ajeno por error si
    // el campo no llegara. Mesa.qml lo usa en reversoActivo().
    property bool soloVsBots: true
    // Tapete de mesa (2026-09-19) -- ver el comentario gemelo en qml/Main.qml.
    property string tapeteAnfitrion: ""
    // Borde de tapete (capas de tapete, 2026-09-30) -- mismo interruptor
    // "verMiTapete" que la base (es "tu mesa" como conjunto).
    property string tapeteBordeAnfitrion: ""
    property bool verMiTapete: false
    readonly property string miTapete: redcliente.loadoutMarco.tapete || ""
    readonly property string miTapeteBorde: redcliente.loadoutMarco.tapeteBorde || ""
    readonly property string tapeteMesaActivo: miTapete === "" && !ventana.modoOfflineActivo ? tapeteAnfitrion
        : ((verMiTapete || ventana.modoOfflineActivo) ? miTapete : tapeteAnfitrion)
    readonly property string tapeteBordeMesaActivo: miTapete === "" && !ventana.modoOfflineActivo ? tapeteBordeAnfitrion
        : ((verMiTapete || ventana.modoOfflineActivo) ? miTapeteBorde : tapeteBordeAnfitrion)
    // Foto de mesa (2026-10-03, docs/plan-mesa-con-foto.md): mismo criterio
    // que el árbol de escritorio (ver allí para el detalle).
    property int tapeteFotoAccountIdAnfitrion: 0
    readonly property bool mostrandoMiTapete: miTapete !== "" && (verMiTapete || ventana.modoOfflineActivo)
    readonly property int tapeteFotoAccountIdActivo: mostrandoMiTapete ? ventana.miAccountId : tapeteFotoAccountIdAnfitrion
    readonly property string fotoTapeteMesaActiva: {
        redcliente.fotosCambios;
        return tapeteMesaActivo === "tapete_foto" && tapeteFotoAccountIdActivo > 0
               ? redcliente.fotoMesaBase64Cacheada(tapeteFotoAccountIdActivo) : "";
    }
    readonly property string fotoMiaMesa: {
        redcliente.fotosCambios;
        return ventana.miAccountId > 0 ? redcliente.fotoMesaBase64Cacheada(ventana.miAccountId) : "";
    }
    readonly property bool tengoTapeteFoto: (ventana.objetoTiendaPorCodigo("tapete_foto") || {}).poseido === 1
    property bool subiendoFotoMesa: false
    // Presets de foto de mesa (2026-10-03): hueco activo y hashes de los 4 tal
    // como los dio FOTOS_MESA_LISTA; las miniaturas salen de la caché.
    property int presetsActivaMesa: 0
    property var presetsHashesMesa: ["", "", "", ""]
    // Hueco donde cae la próxima foto subida (1-4).
    property int huecoFotoMesaPendiente: 1
    function construirPresetsMesa() {
        var lista = [];
        for (var i = 0; i < 4; i++) {
            var hash = presetsHashesMesa[i] || "";
            var lleno = hash !== "";
            lista.push({
                slot: i + 1,
                lleno: lleno,
                activa: presetsActivaMesa === i + 1,
                base64: lleno && ventana.miAccountId > 0
                        ? redcliente.miniaturaMesaBase64(ventana.miAccountId, i + 1) : ""
            });
        }
        return lista;
    }
    function listarPresetsMesa() {
        if (ventana.miAccountId > 0) redcliente.listarFotosMesa(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
    }
    property string errorFotoMesa: ""
    onMiTapeteChanged: {
        if (miTapete === "tapete_foto" && miAccountId > 0) redcliente.pedirFotoMesaSiFalta(miAccountId);
    }
    property int manoActual: 0
    property int ciegaActual: 0
    property var cartasMesa: []
    property string miCarta1: ""
    property string miCarta2: ""
    // Mostrar/ocultar tus propias cartas (2026-10-01) -- control puramente
    // local, ver el comentario gemelo en qml/Main.qml.
    property bool cartasOcultas: false
    property var retirados: []
    property bool tuTurno: false
    property int igualarActual: 0
    property int miApuestaActual: 0
    property int miSaldoActual: 0
    property int aPagarParaIgualar: Math.max(0, igualarActual - miApuestaActual)
    property int minSubidaActual: 0
    property int maxSubidaActual: 0
    property string comboActual: ""
    property string comboProbable: ""
    property string comboMaxima: ""
    property bool puedoRecomprar: false
    property bool recompraSolicitada: false
    property int timeoutMsActual: 30000
    ListModel { id: jugadoresPartida }

    // ── Showdown / voto de fin de mano / fin de partida ────────────────────
    property bool showdownAbierto: false
    property var revealsShowdown: []
    property var resumenBotes: []
    // ── Showdown sobre la misma mesa ─────────────────────────────────────────────────────────
    // Las 5 cartas de la mejor mano de cada jugador que ha enseñado (para resaltar la ganadora).
    property var mejoresPorJugador: ({})
    // Lo que puso cada uno en cada bote (llega antes de resolverlo): numBote -> [{nombre, aporte}].
    property var detallesBotes: ({})
    // "Mostrar cartas" disponible (te retiraste, o ganaste sin showdown). Se apaga al pulsarlo.
    property bool puedeMostrarMisCartas: false
    // Cola de eliminados por anunciar (una banda cada vez).
    property var colaEliminados: []
    // Quiénes reciben cartas y en qué orden: empieza la ciega pequeña y sigue por los asientos; los
    // eliminados (0 fichas y nada puesto) no reciben.
    function ordenRepartoActual() {
        var n = jugadoresPartida.count;
        var sb = -1;
        for (var i = 0; i < n; i++) if (jugadoresPartida.get(i).nombre === ventana.sbNombre) sb = i;
        if (sb < 0) return [];
        var r = [];
        for (var k = 0; k < n; k++) {
            var j = jugadoresPartida.get((sb + k) % n);
            if ((parseInt(j.saldo) || 0) > 0 || (parseInt(j.apuesta) || 0) > 0) r.push(j.nombre);
        }
        return r;
    }
    // ¿Se animan las cosas de la mesa ahora mismo? (nivel completo, evento nuevo, con conexión)
    readonly property bool animarMesa: ventana.nivelAnimaciones >= 2 && ventana.animacionesMesaActivas && !ventana.reconectandoAhora
    function anunciarSiguienteEliminado() {
        if (ventana.colaEliminados.length === 0) return;
        var n = ventana.colaEliminados[0];
        ventana.colaEliminados = ventana.colaEliminados.slice(1);
        mesaJuego.anunciarEliminado(n);
        if (ventana.colaEliminados.length > 0) temporizadorEliminados.restart();
    }
    Timer {
        id: temporizadorEliminados
        interval: 1500
        onTriggered: ventana.anunciarSiguienteEliminado()
    }
    // El servidor sigue adelante si nadie vota en VOTO_TIMEOUT_MS (GameTypes.hpp: mantener en sync).
    // Lo manda el servidor en cada ESPERAR_VOTO (0 = sala sin temporizador, no hay cuenta atrás).
    property int votoPlazoSegundos: 60
    property double votoInicioMs: 0
    property int votoRestanteSegundos: 60
    Timer {
        interval: 1000
        repeat: true
        running: ventana.votoAbierto && !ventana.modoOfflineActivo && ventana.votoPlazoSegundos > 0
        onTriggered: ventana.votoRestanteSegundos = Math.max(0, ventana.votoPlazoSegundos - Math.floor((Date.now() - ventana.votoInicioMs) / 1000))
    }
    property bool votoAbierto: false
    property string mensajeVoto: ""
    property bool votoExtensionAbierto: false
    property string votoExtensionMensaje: ""
    // FASE 2 de la extensión de partida (tras la unanimidad del voto de
    // arriba): cuántas manos más se juegan. Solo el host lo elige
    // (soyYoQuienElige); el resto solo ve el mensaje de espera.
    property bool esperandoManosExtra: false
    property string manosExtraMensaje: ""
    property bool soyYoQuienElige: false
    property string ganadorFinal: ""
    property int saldoFinal: 0
    property bool finPorLimite: false
    property int manosDisputadasFinal: 0
    property string mejorManoFinal: ""
    property string mejorManoJugadorFinal: ""
    property var eliminacionesFinal: []
    property bool partidaGuardada: false
    property string notaGuardada: ""

    // Mismo patrón que escritorio: el servidor manda timeout_ms en cada
    // turno de CUALQUIER jugador (onTurnoIniciado) — el Timer corre
    // mientras haya un turno activo, y Mesa aplica la fracción al asiento
    // que corresponda.
    property real inicioTurnoMs: 0
    property real fraccionTiempoRestante: 1.0
    Timer {
        interval: 100
        running: ventana.turnoNombre !== ""
        repeat: true
        onTriggered: {
            var transcurrido = Date.now() - ventana.inicioTurnoMs;
            ventana.fraccionTiempoRestante = Math.max(0, 1 - transcurrido / ventana.timeoutMsActual);
        }
    }

    // Antes de unirse/reanudar hace falta un nombre: a un invitado sin él se le pone uno,
    // en vez de mandar una petición vacía o cortarle el paso.
    function asegurarNombre() {
        if (ventana.nombreJugador === "")
            ventana.nombreJugador = Idioma.t("prefijo_invitado") + Math.floor(Math.random() * 100000);
    }
    function unirse(salaId, codigo) {
        asegurarNombre();
        redcliente.unirseASala(servidorHost, servidorPuerto, nombreJugador, salaId, codigo);
    }
    function observar(salaId) {
        asegurarNombre();
        redcliente.unirseComoEspectador(servidorHost, servidorPuerto, nombreJugador, salaId);
    }
    function reanudar(archivo) {
        asegurarNombre();
        // El "false" de público/privado que sigue aquí abajo ya NO decide
        // nada -- el servidor usa el público/privado guardado de verdad en
        // el snapshot para CARGAR_PARTIDA (ver server/main.cpp), no lo que
        // mande el cliente. Antes SÍ mandaba a fuego "privada" en cada
        // recarga, así que cualquier sala pública se volvía privada con
        // código nuevo sin que nadie lo pidiera (bug real reportado).
        redcliente.cargarPartidaGuardada(servidorHost, servidorPuerto, nombreJugador, archivo, "", false);
    }

    // El servidor va poniendo boteActual a 0 progresivamente A MEDIDA que
    // paga cada bote del showdown (Partida.cpp::showdown(), para que el
    // saldo/bote se vea fresco en otros clientes mientras se resuelven
    // varios side pots) -- si la pantalla de showdown usa boteActual
    // directamente, muestra "Bote: 0" casi todo el rato que estás viendo
    // las cartas reveladas, en vez del bote real que hubo en juego. Se
    // reconstruye sumando lo que YA se capturó en su momento (antes de que
    // lo pisaran): resumenBotes (viene de onBoteEvaluado, antes del pago) o,
    // si no hubo evaluación real (bote sin showdown, un solo jugador vivo),
    // el premio ya guardado en revealsShowdown.
    function boteTotalShowdown() {
        if (resumenBotes.length > 0)
            return resumenBotes.reduce(function(acc, b) { return acc + b.cantidad; }, 0);
        if (revealsShowdown.length > 0)
            return revealsShowdown.reduce(function(acc, r) { return acc + r.premio; }, 0);
        return boteActual;
    }

    // Fecha corta DD/MM/AA: toLocaleDateString() da el formato largo ("viernes, 11 de
    // septiembre de 2026"), que no cabe en la columna de valor y se solapaba con la
    // etiqueta.
    function formatearFechaCorta(unixSegundos) {
        var d = new Date(unixSegundos * 1000);
        var dosDigitos = function(n) { return (n < 10 ? "0" : "") + n; };
        return dosDigitos(d.getDate()) + "/" +
               dosDigitos(d.getMonth() + 1) + "/" +
               dosDigitos(d.getFullYear() % 100);
    }

    Connections {
        target: redcliente
        // ── Cuentas de usuario ──────────────────────────────────────────
        // registroOk/loginOk comparten handler -- en los dos casos el
        // destino es el mismo (Salas, como ya hacía "Entrar como
        // invitado"), tanto si viene de las pantallas Login/Registro como
        // del intento silencioso al arrancar (iniciarSesionConToken, ver
        // Component.onCompleted).
        function onRegistroOk(accountId, username, token, codigo) { entrarConCodigo(accountId, username, token, codigo); }
        function onRecuperacionOk(accountId, username, token, codigo) { entrarConCodigo(accountId, username, token, codigo); }
        // Con la cuenta recién creada o recuperada: antes de la portada, su código.
        function entrarConCodigo(accountId, username, token, codigo) {
            enviandoLogin = false;
            if (decisionInicioTomada) return;
            decisionInicioTomada = true;
            nombreJugador = username;
            tokenSesion = token;
            miAccountId = accountId;
            mensajeErrorLogin = "";
            codigoRecuperacionNuevo = codigo;
            pantalla = codigo !== "" ? "Codigo" : "Portada";
            redcliente.conectarPresencia(servidorHost, servidorPuerto);
            // Fase M0 del port de progresión a móvil (2026-09-01, ver
            // memoria qt_mobile_progression_port_plan) -- se pide ya
            // mismo, no solo al entrar en Tienda (que en móvil ni existe
            // todavía), para que tiendaCrudo esté listo y se pueda
            // resolver el nombre/rareza de un título ajeno desde
            // cualquier pantalla (ver PopupPerfilJugador.qml).
            redcliente.consultarTienda(servidorHost, servidorPuerto, tokenSesion);
            ventana.pedirDatosDeCuenta();
        }
        function onSesionCerrada(mensaje) { sesionPerdida(mensaje); }
        // ── Convivencia ──────────────────────────────────────────────────
        function onBloqueadosActualizados(bloqueados) {
            // Sin vaciarla antes: así no se pierde una pulsación en "Desbloquear" al refrescar.
            for (var i = 0; i < bloqueados.length; i++) {
                if (i < modeloBloqueados.count) modeloBloqueados.set(i, bloqueados[i]);
                else modeloBloqueados.append(bloqueados[i]);
            }
            while (modeloBloqueados.count > bloqueados.length) modeloBloqueados.remove(modeloBloqueados.count - 1);
            relacionesRev++;
        }
        function onConvivenciaRespuesta(accion, ok, mensaje, accountId) {
            if (accion === "aviso" || accion === "admin") return;
            if (accion === "borrar") {
                if (ok) popupDatosCuenta.close(); else tratarErrorCuenta(mensaje);
                return;
            }
            if (accion === "denunciar") {
                popupDenuncia.enviada = ok;
                popupDenuncia.mensajeError = ok ? "" : mensaje;
            } else if (!ok) {
                avisoCuenta.preguntar(Idioma.t("error_no_hecho"), resolverMensajeServidor(mensaje), Idioma.t("boton_entendido"), null);
            } else if (accion !== "desbloquear" && popupChatDirecto.accountId === accountId) {
                popupChatDirecto.close();
            }
            if (ok) refrescarRelaciones();
        }
        function onRegistroError(mensaje) {
            enviandoLogin = false;
            mensajeErrorLogin = mensaje;
        }
        // Foto de avatar (2026-10-02) -- ver el comentario gemelo en el Main.qml de escritorio.
        function onFotoPerfilSubida(hash) {
            subiendoFotoPerfil = false;
            errorFotoPerfil = "";
            if (ventana.miAccountId > 0) {
                redcliente.consultarFotoPerfil(servidorHost, servidorPuerto, ventana.miAccountId);
            }
        }
        function onFotoPerfilSubidaError(mensaje) {
            subiendoFotoPerfil = false;
            errorFotoPerfil = Idioma.t(mensaje);
        }
        function onLoginOk(accountId, username, token) {
            enviandoLogin = false;
            reautenticacionPendiente = false;
            // Ver decisionInicioTomada más arriba -- si el usuario ya
            // eligió "Entrar como invitado" mientras esto viajaba, se
            // ignora: llega tarde y no debe suplantar esa elección.
            if (decisionInicioTomada) return;
            decisionInicioTomada = true;
            nombreJugador = username;
            tokenSesion = token;
            miAccountId = accountId;
            mensajeErrorLogin = "";
            // Sala/partida guardada en disco de una sesión anterior
            // (Android mató el proceso mientras seguíamos dentro) -- ver
            // el comentario largo en NetworkClient::intentarRecuperarSesion().
            // El propio C++ decide si hay algo que recuperar (persistencia
            // vive ahí, no aquí, para poder forzar sync() a disco en el
            // momento exacto en que cambia -- ver esa función). El overlay
            // de "reconectando" lo dispara solo la señal reconectando()
            // que esto emite si de verdad intenta algo (mismo mecanismo
            // que cualquier otra reconexión, ver onReconectando más abajo);
            // si falla, onReconexionFallida ya limpia lo persistido.
            var recuperacion = redcliente.intentarRecuperarSesion(servidorHost, servidorPuerto);
            if (recuperacion.recuperando) {
                pantalla = recuperacion.enPartida ? "Partida" : "Lobby";
            } else {
                pantalla = "Portada";
            }
            redcliente.conectarPresencia(servidorHost, servidorPuerto);
            // Ver el mismo comentario en onRegistroOk.
            redcliente.consultarTienda(servidorHost, servidorPuerto, tokenSesion);
            ventana.pedirDatosDeCuenta();
        }
        function onLoginError(mensaje) {
            enviandoLogin = false;
            mensajeErrorLogin = mensaje;
        }
        // Fase M2 del port de progresión a móvil -- ver el comentario
        // junto a "tiendaCrudo" más arriba.
        function onTiendaActualizada(tienda) {
            tiendaCrudo = tienda.map(function(o) {
                o.nombre = nombreObjetoLocalizado(o.codigo, o.nombre);
                if (o.logroNombre !== "") {
                    o.logroNombre = nombreLogroLocalizado(codigoLogroPorNombre(o.logroNombre), o.logroNombre);
                }
                return o;
            });
        }
        // Fase M2 -- comprar (Tienda), mismo criterio que
        // onObjetoEquipado/onObjetoEquiparError de abajo.
        function onObjetoComprado(codigo) {
            ventana.mensajeTienda = "";
            redcliente.consultarTienda(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
            // El saldo de Tréboles viene con las estadísticas.
            redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
        }
        function onObjetoCompraError(mensaje) {
            ventana.mensajeTienda = mensaje;
        }
        // Fase 4 del sistema de progresión -- ya llega parseado
        // (parsearFilasChat() en C++, ver NetworkClient.hpp), un
        // QVariantMap por logro.
        function onLogrosActualizados(logros) {
            // Los mismos de antes (al entrar llegan primero los guardados y luego los del
            // servidor): no se rehace la lista.
            var firma = Idioma.actual + JSON.stringify(logros);
            if (firma === firmaLogros) return;
            firmaLogros = firma;
            var traducidos = logros.map(function(l) {
                l.nombre = nombreLogroLocalizado(l.codigo, l.nombre);
                l.descripcion = descripcionLogroLocalizado(l.codigo, l.descripcion);
                return l;
            });
            var ordenados = ordenarLogros(traducidos);
            var porReclamar = 0;
            for (var i = 0; i < ordenados.length; i++) {
                // Un servidor anterior no manda "reclamado": todo lo desbloqueado
                // cuenta como ya reclamado (recibía su recompensa al momento).
                if (ordenados[i].reclamado === undefined) ordenados[i].reclamado = 1;
                if (ordenados[i].desbloqueado === 1 && ordenados[i].reclamado === 0) porReclamar++;
            }
            logrosModel.clear();
            logrosModel.append(ordenados);  // de una vez: de uno en uno avisa 40 veces
            logrosPorReclamar = porReclamar;
            logrosRev++;
        }
        // Personalizar (Fase M1 del port a móvil) -- refresca loadout Y
        // tienda tras equipar/desequipar, mismo criterio que escritorio.
        function onObjetoEquipado(slot, codigo) {
            ventana.mensajeTienda = "";
            redcliente.consultarLoadout(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
            redcliente.consultarTienda(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
        }
        function onObjetoEquiparError(mensaje) {
            ventana.mensajeTienda = mensaje;
        }
        // ── Torneos > Solitario ──────────────────────────────────────────
        function onRetoReclamado(codigoReto, treboles) {
            ventana.quitarRetoGanadoPendiente(codigoReto);
            ventana.mensajeTorneos = Idioma.tf("reto_reclamado_treboles", [treboles]);
            redcliente.consultarLogros(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
            redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
        }
        function onTemporadaCambio() {
            ventana.temporada = redcliente.temporada;
            ventana.ahora = Date.now() / 1000;
            // Terminó una que jugaste y aún no has visto el final: se abre sola, una vez.
            if (ventana.temporada.sin_ver > 0 && ventana.pantalla === "Portada") {
                ventana.irA("Temporada");
                pantallaTemporada.verCerrada(ventana.temporada.sin_ver);
            }
        }
        function onRetoTemporadaReclamado(codigo, treboles) {
            var premio = "";
            for (var i = 0; i < ventana.retosTemporada.length; i++)
                if (ventana.retosTemporada[i].codigo === codigo) premio = ventana.retosTemporada[i].premio;
            ventana.quitarRetoGanadoPendiente(codigo);
            ventana.mensajeTorneos = treboles > 0 ? Idioma.tf("reto_reclamado_treboles", [treboles])
                                                  : Idioma.tf("reto_reclamado_objeto", [Temporadas.nombreObjeto(premio)]);
            ventana.pedirTemporada();
            redcliente.consultarTienda(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
            redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
        }
        function onRetoTemporadaError(codigo, mensaje) {
            // Lo que ya no se puede cobrar no se queda pidiéndolo para siempre.
            if (mensaje === "error_reto_ya_reclamado" || mensaje === "error_reto_temporada_terminada")
                ventana.quitarRetoGanadoPendiente(codigo);
            ventana.mensajeTorneos = mensaje;
            ventana.pedirTemporada();
        }
        function onRetoReclamarError(mensaje) {
            // "mensaje" ya es una CLAVE -- ver el comentario gemelo en
            // qml/Main.qml.
            ventana.mensajeTorneos = mensaje;
        }
        // ── Retos > Diario y Racha (docs/plan-retos-diario-racha.md, 2026-09-22) ──
        function onRetoDiarioReclamado(codigoReto, treboles) {
            ventana.quitarRetoGanadoPendiente(codigoReto);
            ventana.mensajeTorneos = Idioma.tf("reto_reclamado_treboles", [treboles]);
            redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
        }
        function onRetoDiarioReclamarError(mensaje) {
            ventana.mensajeTorneos = mensaje;
        }
        function onRachaReclamada(treboles, dia) {
            ventana.mensajeTorneos = Idioma.tf("reto_reclamado_treboles", [treboles]);
            if (dia === 7) redcliente.consultarLogros(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
            redcliente.consultarEstadisticas(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion);
        }
        function onRachaReclamarError(mensaje) {
            ventana.mensajeTorneos = mensaje;
        }
        function onSesionInvalida(mensaje) {
            // Token caducado/revocado -- se olvida y se deja Inicio tal
            // cual (ya es la pantalla por defecto al arrancar, antes de
            // que esto pueda llegar).
            if (pantalla === "Inicio" && !decisionInicioTomada) mensajeErrorConexion = mensaje;
            tokenSesion = "";
        }
        // El login automático con el token guardado no tuvo respuesta (red caída
        // o lenta). NO es una sesión inválida: el token se queda y se reintenta
        // en cuanto el indicador de Inicio confirme servidor (onConexionComprobada).
        function onReautenticacionSinRespuesta() {
            reautenticacionPendiente = true;
        }
        function onLogoutOk() {
            tokenSesion = "";
            modeloBloqueados.clear();
            nombreJugador = "";
            decisionInicioTomada = false;
            pantalla = "Inicio";
        }
        function onUsernameCambiado(nuevoUsername) {
            nombreJugador = nuevoUsername;
            mensajeErrorLogin = "";
            popupDatosCuenta.hecho("acceso_nombre_hecho");
        }
        function onUsernameError(mensaje) {
            tratarErrorCuenta(mensaje);
        }
        function onPasswordCambiada() {
            mensajeErrorLogin = "";
            popupDatosCuenta.hecho("acceso_clave_hecho");
        }
        function onPasswordError(mensaje) {
            tratarErrorCuenta(mensaje);
        }
        function onCodigoRecuperacionCreado(codigo) {
            mensajeErrorLogin = "";
            popupDatosCuenta.codigoCreado(codigo);
            redcliente.consultarEstadisticas(servidorHost, servidorPuerto, tokenSesion);
        }
        function onCodigoRecuperacionError(mensaje) { tratarErrorCuenta(mensaje); }
        // ── Social ────────────────────────────────────────────────────────
        function onJugadoresBusquedaActualizados(jugadores) {
            modeloBusqueda.clear();
            for (var i = 0; i < jugadores.length; i++) modeloBusqueda.append(jugadores[i]);
        }
        function onAmigosActualizados(amigos) {
            modeloAmigos.clear();
            for (var i = 0; i < amigos.length; i++) modeloAmigos.append(amigos[i]);
            reconstruirModeloAmigosConChat();
            contarAmigosEnLinea();
            relacionesRev++;
        }
        function onAmigoEstadoCambio(accountId, estado) { ponerEstadoAmigo(accountId, estado); }
        function onPerfilCambiado(accountId) {
            // Desde otro dispositivo tuyo, o un amigo.
            if (accountId === ventana.miAccountId) {
                redcliente.consultarEstadisticas(servidorHost, servidorPuerto, tokenSesion);
                redcliente.consultarLoadout(servidorHost, servidorPuerto, tokenSesion);
            } else {
                redcliente.listarAmigos(servidorHost, servidorPuerto);
            }
        }
        function onPresenciaAbierta() { redcliente.listarAmigos(servidorHost, servidorPuerto); }
        function onSolicitudesActualizadas(solicitudes) {
            modeloSolicitudes.clear();
            for (var i = 0; i < solicitudes.length; i++) modeloSolicitudes.append(solicitudes[i]);
        }
        function onJugadoresRecientesActualizados(recientes) {
            modeloRecientes.clear();
            for (var i = 0; i < recientes.length; i++) modeloRecientes.append(recientes[i]);
        }
        function onResumenChatsActualizado(chats) {
            modeloResumenChats.clear();
            for (var i = 0; i < chats.length; i++) modeloResumenChats.append(chats[i]);
            reconstruirModeloAmigosConChat();
        }
        // PUSH por el socket de presencia: si estamos mirando Amigos,
        // refresca el resumen para que el último mensaje/badge se pongan
        // al día sin salir y volver a entrar en la pestaña.
        function onMensajeDirectoRecibido(fromAccountId, fromUsername, texto, creadoEn, mensajeId) {
            // Con el chat de ese amigo abierto, VistaChatDirecto relee la
            // conversación (la marca como leída) y su respuesta ya pide el
            // resumen. Pedirlo aquí a la vez podía llegar antes y contar como
            // no leído un mensaje que estás viendo.
            if (popupChatDirecto.visible && popupChatDirecto.accountId === fromAccountId) return;
            if (pestanaSocialActual === 0) {
                redcliente.listarResumenChats(servidorHost, servidorPuerto);
            }
        }
        function onInvitacionSalaRecibida(fromAccountId, fromUsername, salaId, codigo, nombreSala) {
            bannerInvitacionSala.mostrar(fromAccountId, fromUsername, salaId, codigo, nombreSala);
        }
        function onSolicitudAmistadEnviada() {
            mensajeErrorSocial = "";
            if (pendienteSolicitudUsername !== "") marcarPendienteEnModelos(pendienteSolicitudUsername);
            pendienteSolicitudUsername = "";
        }
        function onSolicitudAmistadError(mensaje) {
            pendienteSolicitudUsername = "";
            mensajeErrorSocial = mensaje;
        }
        // Alguien te ha enviado una solicitud: se pide la lista y el punto de aviso
        // (Social > Solicitudes) sale solo al cambiar el recuento.
        function onSolicitudAmistadRecibida(fromAccountId, fromUsername) {
            redcliente.listarSolicitudesPendientes(servidorHost, servidorPuerto);
        }
        function onLogroReclamado(codigo) {
            mensajeLogros = "";
            // La recompensa (XP, título, objetos) ya está concedida: se refresca todo lo que la refleja.
            redcliente.consultarLogros(servidorHost, servidorPuerto, tokenSesion);
            redcliente.consultarEstadisticas(servidorHost, servidorPuerto, tokenSesion);
            redcliente.consultarTienda(servidorHost, servidorPuerto, tokenSesion);
            redcliente.consultarLoadout(servidorHost, servidorPuerto, tokenSesion);
        }
        function onLogroReclamarError(mensaje) {
            mensajeLogros = mensaje;
            redcliente.consultarLogros(servidorHost, servidorPuerto, tokenSesion);
        }
        function onSolicitudRespondida() {
            redcliente.listarSolicitudesPendientes(servidorHost, servidorPuerto);
            redcliente.listarAmigos(servidorHost, servidorPuerto);
        }
        function onSolicitudRespondidaError(mensaje) {
            mensajeErrorSocial = mensaje;
        }
        function onConectado() {
            pantalla = "Lobby";
            chatActive = true;
            // Sin esto, el chat y el historial de una sesión anterior (con
            // otro nombre, en otra sala) se quedaban visibles para
            // siempre en la app -- nunca se vaciaban al empezar una
            // conexión nueva. No es una fuga del servidor entre salas: el
            // cliente simplemente nunca limpiaba su propia lista local.
            mensajesChatSala.clear();
            mensajesChatPartida.clear();
            historial.clear();
            mensajeEnEspera = "";
            listaEsperando = [];
        }
        function onSalaCreada(salaId, codigo) {
            codigoSalaPropia = codigo;
            salaIdPropia = salaId;
        }
        function onLobbyActualizado(jugadoresCsv, listos, esperados, host, esperadosNombresCsv) {
            jugadoresConectados.clear();
            var nombres = jugadoresCsv.split(",");
            for (var i = 0; i < nombres.length; i++) {
                jugadoresConectados.append({ nombre: nombres[i] });
            }
            listosActuales = listos;
            esperadosActuales = esperados;
            hostActual = host;
            soyHost = (host === nombreJugador);
            nombresEsperadosLobby = esperadosNombresCsv;
            if (arrancarAlCrear && soyHost) { arrancarAlCrear = false; redcliente.empezarPartida(); }
        }
        function onChatRecibido(de, texto, canal) {
            for (var b = 0; b < modeloBloqueados.count; b++) if (modeloBloqueados.get(b).username === de) return;
            var destino = canal === "partida" ? mensajesChatPartida : mensajesChatSala;
            if (destino.count >= 200) destino.remove(0);
            destino.append({
                autor: de,
                mensaje: texto,
                hora: Qt.formatTime(new Date(), "hh:mm")
            });
        }
        function onEnEspera(mensaje) {
            mensajeEnEspera = mensaje;
        }
        function onSalaEsperandoActualizada(nombres) {
            listaEsperando = nombres;
        }
        function onPartidaIniciada(manos, tipoLimite, permitirRecompra, rellenarConBots, preguntarExtension, host) {
            pantalla = "Partida";
            chatActive = false;
            mensajeEnEspera = "";
            objetivoManos = manos;
            tipoLimiteActual = tipoLimite;
            permitirRecompraActual = permitirRecompra;
            rellenarConBotsActual = rellenarConBots;
            preguntarExtensionActual = preguntarExtension;
            soyHost = (host === nombreJugador);
        }
        // Animación de apuesta: fichas del avatar al bote (Mesa.qml).
        function onFichasApostadas(jugador, cantidad) {
            if (ventana.nivelAnimaciones >= 1) mesaJuego.lanzarFichas(jugador, cantidad);
        }
        // Dealer y ciegas de la mano que empieza, ANTES de las ciegas: los marcadores viajan al
        // asiento nuevo (Mesa.moverMarcador). El GAME_STATE siguiente los repite.
        function onBotonesAsignados(dealer, sb, bb) {
            // El mazo se baraja mientras los botones viajan, antes de repartir (no en la primera mano).
            if (ventana.animarMesa && dealerNombre !== "") ventana.sonar("barajar", {});
            dealerNombre = dealer;
            sbNombre = sb;
            bbNombre = bb;
        }
        // Alguien se queda sin fichas: aro dorado en su asiento y, si no fue por una ciega, banda.
        function onJugadorAllIn(jugador, cantidad, porCiega) {
            if (ventana.nivelAnimaciones >= 1) mesaJuego.avisarAllIn(jugador, cantidad, !porCiega);
        }
        // Eliminados: asiento apagado y aviso (uno cada vez si son varios).
        function onJugadoresEliminados(jugadoresCsv) {
            var nombres = jugadoresCsv.length > 0 ? jugadoresCsv.split(",") : [];
            if (ventana.nivelAnimaciones < 1) {
                mesaJuego.eliminados = mesaJuego.eliminados.concat(nombres);
                return;
            }
            ventana.colaEliminados = ventana.colaEliminados.concat(nombres);
            if (!temporizadorEliminados.running) ventana.anunciarSiguienteEliminado();
        }
        // Te retiraste, o ganaste sin showdown: puedes enseñar tu mano si quieres.
        function onPuedesMostrar() {
            ventana.puedeMostrarMisCartas = true;
        }
        // Showdown sobre la mesa: primero todos los obligados se preparan a la vez (avatar pequeño,
        // cartas grandes) y luego se revelan de uno en uno en orden de apuesta.
        function onOrdenShowdown(jugadoresCsv) {
            // Ya no hay más turnos: fuera los botones de apuesta y el aro de tiempo.
            tuTurno = false;
            turnoNombre = "";
            mesaJuego.prepararShowdown(jugadoresCsv.length > 0 ? jugadoresCsv.split(",") : []);
        }
        function onManoRevelada(jugador, cartasCsv, combo, mejoresCsv, temprana) {
            // Si es la tuya (obligada o por decisión), ya no hay nada que ofrecer enseñar.
            if (jugador === nombreJugador) ventana.puedeMostrarMisCartas = false;
            mesaJuego.revelarMano(jugador, cartasCsv.split(","), comboLocalizado(combo));
            if (mejoresCsv.length > 0) {
                var m = Object.assign({}, ventana.mejoresPorJugador);
                m[jugador] = mejoresCsv.split(",");
                ventana.mejoresPorJugador = m;
            }
        }
        function onDetalleBote(numBote, aportesCsv) {
            var lista = aportesCsv.length > 0 ? aportesCsv.split(",").map(function(x) {
                var p = x.split(":");
                return { nombre: p[0], aporte: parseInt(p[1]) || 0 };
            }) : [];
            var det = Object.assign({}, ventana.detallesBotes);
            det[numBote] = lista;
            ventana.detallesBotes = det;
        }
        function onTapeteAnfitrionActualizado(tapete, borde) {
            tapeteAnfitrion = tapete;
            tapeteBordeAnfitrion = borde;
        }
        function onTapeteFotoAnfitrionActualizado(accountId) {
            tapeteFotoAccountIdAnfitrion = accountId;
        }
        // Foto de mesa propia: al subirla se vuelve a pedir para que la caché
        // y la vista previa muestren la nueva.
        function onFotoMesaSubida(hash) {
            subiendoFotoMesa = false;
            errorFotoMesa = "";
            if (ventana.miAccountId > 0) {
                redcliente.consultarFotoMesa(servidorHost, servidorPuerto, ventana.miAccountId);
            }
            ventana.listarPresetsMesa();
        }
        function onFotosMesaListadas(activa, hashes) {
            presetsActivaMesa = activa;
            presetsHashesMesa = hashes;
            for (var i = 0; i < 4; i++) {
                if (hashes[i]) redcliente.pedirMiniaturaMesa(ventana.miAccountId, i + 1, hashes[i]);
            }
        if (popupFotoMesa.opened) popupFotoMesa.presets = ventana.construirPresetsMesa();
        }
        function onFotoMesaActivada(slot) {
        presetsActivaMesa = slot;
        if (ventana.miAccountId > 0) redcliente.consultarFotoMesa(ventana.servidorHost, ventana.servidorPuerto, ventana.miAccountId);
        ventana.listarPresetsMesa();
        }
        // Llega una miniatura o la foto de mesa: el pop-up se repinta si sigue abierto.
        function onFotoPerfilActualizada(accountId) {
        if (popupFotoMesa.opened) popupFotoMesa.presets = ventana.construirPresetsMesa();
        }
        function onFotoMesaSubidaError(mensaje) {
            subiendoFotoMesa = false;
            errorFotoMesa = Idioma.t(mensaje);
        }
        function onEstadoMesaActualizado(ronda, bote, turno, jugadoresStr, timeoutMs,
                                         dealer, sb, bb, soloVsBotsNuevo) {
            rondaActual = ronda;
            boteActual = bote;
            // En el showdown ya no hay turno (el servidor repite el del último en actuar): sin aro de turno.
            // Tras cada acción el servidor manda un estado con el turno del que acaba de actuar: un
            // retirado no puede tenerlo (se le encendía el aro de turno y el reloj tras retirarse).
            turnoNombre = (ronda === "SHOWDOWN" || retirados.indexOf(turno) >= 0) ? "" : turno;
            // Vigilante de desarrollo: alguien marcado como retirado que recibe el turno es un fallo
            // (del cliente, que lo marcó mal, o del motor).
            dealerNombre = dealer;
            sbNombre = sb;
            bbNombre = bb;
            soloVsBots = soloVsBotsNuevo;
            if (turno !== nombreJugador) tuTurno = false;
            if (timeoutMs > 0) {
                timeoutMsActual = timeoutMs;
                inicioTurnoMs = Date.now();
                fraccionTiempoRestante = 1.0;
            }
            var jugadores = jugadoresStr.split(";");
            var filas = [];
            for (var i = 0; i < jugadores.length; i++) {
                var campos = jugadores[i].split(":");
                // campos[4..9]: visibilidad a otros jugadores, parte B
                // (2026-09-01, ver memoria qt_progression_review_2026_09_01,
                // portado el mismo día a móvil) -- loadout completo de
                // cada jugador sentado, no solo partidasGanadas.
                                // En una partida LOCAL (retos, modo sin conexión) el motor no conoce las cuentas y
                // manda a todos los asientos con el avatar por defecto: el propio se rellena aquí
                // con tu marco y tu loadout reales (ya cacheados en el cliente).
                var esYoLocal = ventana.modoOfflineActivo && campos[0] === nombreJugador;
                filas.push({
                    nombre: campos[0],
                    saldo: campos[1],
                    apuesta: campos[2],
                    partidasGanadas: esYoLocal ? (ventana.statsPartidasGanadas) : campos.length > 3 ? parseInt(campos[3]) : 0,
                    tieneMarcoBasico: esYoLocal ? (ventana.statsTieneMarcoBasico) : campos.length > 4 ? campos[4] === "1" : false,
                    textura: esYoLocal ? (ventana.miLoadoutLocal.textura || "") : campos.length > 5 ? campos[5] : "",
                    efecto: esYoLocal ? (ventana.miLoadoutLocal.efecto || "") : campos.length > 6 ? campos[6] : "",
                    decoracionLateral1: esYoLocal ? (ventana.miLoadoutLocal.decoracionLateral1 || "") : campos.length > 7 ? campos[7] : "",
                    decoracionLateral2: esYoLocal ? (ventana.miLoadoutLocal.decoracionLateral2 || "") : campos.length > 8 ? campos[8] : "",
                    decoracionSuperior: esYoLocal ? (ventana.miLoadoutLocal.decoracionSuperior || "") : campos.length > 9 ? campos[9] : "",
                    acabadoLateral1: esYoLocal ? (ventana.miLoadoutLocal.acabadoLateral1 || "") : campos.length > 10 ? campos[10] : "",
                    acabadoLateral2: esYoLocal ? (ventana.miLoadoutLocal.acabadoLateral2 || "") : campos.length > 11 ? campos[11] : "",
                    acabadoSuperior: esYoLocal ? (ventana.miLoadoutLocal.acabadoSuperior || "") : campos.length > 12 ? campos[12] : "",
                    reversoCarta: campos.length > 13 ? campos[13] : "",
                    // Foto de avatar (2026-10-02) -- ver el comentario
                    // gemelo en el Main.qml de escritorio.
                    accountId: esYoLocal ? ventana.miAccountId : campos.length > 14 ? parseInt(campos[14]) : 0,
                    fotoHash: campos.length > 15 ? campos[15] : "",
                    efectoAllIn: esYoLocal ? (ventana.miLoadoutLocal.efectoAllIn || "") : campos.length > 16 ? campos[16] : ""
                });
                if (campos.length > 15 && campos[14] !== "" && parseInt(campos[14]) > 0 &&
                    campos[15] !== "" &&
                    redcliente.fotoHashCacheada(parseInt(campos[14])) !== campos[15]) {
                    redcliente.consultarFotoPerfil(ventana.servidorHost, ventana.servidorPuerto, parseInt(campos[14]));
                }
                if (campos[0] === nombreJugador) {
                    // Mismo bug que en escritorio: miSaldoActual solo se
                    // ponía al día en onEsMiTurno -- si aún no te ha
                    // tocado, se quedaba a 0. Este GAME_STATE llega en
                    // cada turno de cualquiera, así que es el sitio
                    // correcto para mantenerlo al día siempre.
                    miSaldoActual = parseInt(campos[1]);
                    // No hay un evento dedicado de "recompra confirmada" —
                    // se detecta viendo que el propio saldo ya no es 0.
                    if (miSaldoActual > 0) {
                        puedoRecomprar = false;
                        recompraSolicitada = false;
                    }
                }
            }
            ventana.ponerJugadores(filas);
            mesaJuego.cerrarCalle(ronda);
            // Quien vuelve a tener fichas (recompra) deja de estar apagado.
            if (mesaJuego.eliminados.length > 0) {
                var apagados = [];
                for (var e = 0; e < mesaJuego.eliminados.length; e++) {
                    for (var q = 0; q < jugadoresPartida.count; q++) {
                        var jq = jugadoresPartida.get(q);
                        if (jq.nombre === mesaJuego.eliminados[e] && (parseInt(jq.saldo) || 0) === 0) apagados.push(jq.nombre);
                    }
                }
                if (apagados.length !== mesaJuego.eliminados.length) mesaJuego.eliminados = apagados;
            }
        }
        function onEventoJuego(evento, tipo, jugador) {
            historial.append({
                linea: evento,
                tipo: tipo,
                jugador: jugador,
                hora: Qt.formatTime(new Date(), "hh:mm")
            });
        }
        function onNuevaMano(mano, ciega) {
            manoActual = mano;
            ciegaActual = ciega;
            ventana.puedeMostrarMisCartas = false;
            ventana.colaEliminados = [];
            // La mano nueva cierra cualquier decisión de fin de mano que siguiera abierta (el servidor
            // sigue adelante si vence el plazo del voto).
            esperandoVotos = false;
            votoAbierto = false;
            votoExtensionAbierto = false;
            // Fin de la mano anterior: TODAS las cartas vuelven al dealer (las de los asientos, las
            // tuyas y las comunitarias, que primero se voltean). Sin animaciones, simplemente se
            // limpia la mesa.
            if (ventana.animarMesa) mesaJuego.recogerCartas();
            else mesaJuego.reiniciarSinAnimar();
            revealsShowdown = [];
            resumenBotes = [];
            mejoresPorJugador = ({});
            detallesBotes = ({});
            retirados = [];
            cartasMesa = [];
            miCarta1 = "";
            miCarta2 = "";
            showdownAbierto = false;
            // A partir de aquí lo que llega son eventos NUEVOS de esta sesión: se pueden animar.
            ventana.animacionesMesaActivas = true;
            // Hasta que se repartan, nadie tiene cartas (repartirMano las devuelve).
            if (ventana.animarMesa && !redcliente.esEspectador) mesaJuego.sinCartas = true;
        }
        function onMesaActualizada(cartasCsv) {
            cartasMesa = cartasCsv.length > 0 ? cartasCsv.split(",") : [];
        }
        function onMisCartasRepartidas(c1, c2) {
            // Llega justo al repartir, antes de cualquier turno. Con animaciones, primero arranca el
            // reparto (tus cartas esperan a que aterrice cada carta voladora: tu asiento las ve
            // boca abajo y las voltea) y después se guardan.
            if (ventana.animarMesa) mesaJuego.repartirMano(ventana.ordenRepartoActual());
            miCarta1 = c1;
            miCarta2 = c2;
        }
        function onAccionRealizada(jugador, accion) {
            if (accion === "FOLD") {
                // Las cartas de los demás vuelan al dealer al retirarse. Las TUYAS se quedan: la
                // estimación de combinaciones sigue actualizándose y te interesa ver qué habrías tenido.
                if (ventana.animarMesa && jugador !== nombreJugador) mesaJuego.retirarse(jugador);
                retirados = retirados.concat([jugador]);
            }
        }
        function onEsMiTurno(bote, igualar, miSaldo, miApuesta, timeoutMs, minSubida, maxSubida, c1, c2, comboA, comboP, comboM) {
            // Si te toca jugar, el voto de la mano anterior ya pasó (ver onNuevaMano).
            votoAbierto = false;
            votoExtensionAbierto = false;
            miCarta1 = c1;
            miCarta2 = c2;
            tuTurno = true;
            popupPerfilJugador.close();  // que mirar a un rival no te cueste el turno
            if (sonidoActivado && !grupoSilenciado("turno") && Qt.application.state === Qt.ApplicationActive) sonidoTurno.play();
            igualarActual = igualar;
            miApuestaActual = miApuesta;
            miSaldoActual = miSaldo;
            minSubidaActual = minSubida;
            maxSubidaActual = maxSubida;
            timeoutMsActual = timeoutMs;
            inicioTurnoMs = Date.now();
            fraccionTiempoRestante = 1.0;
            comboActual = comboA;
            comboProbable = comboP;
            comboMaxima = comboM;
            accionesPartida.nuevoTurno();
            for (var j = 0; j < jugadoresPartida.count; j++) {
                if (jugadoresPartida.get(j).nombre === nombreJugador) {
                    jugadoresPartida.setProperty(j, "saldo", String(miSaldo));  // el rol nace texto en el append() (campos[1]) y Asiento lo declara string
                    break;
                }
            }
        }
        function onComboActualizado(comboA, comboP, comboM) {
            comboActual = comboA;
            comboProbable = comboP;
            comboMaxima = comboM;
        }
        function onSaldosActualizados(jugadoresStr) {
            var jugadores = jugadoresStr.split(";");
            for (var i = 0; i < jugadores.length; i++) {
                var campos = jugadores[i].split(":");
                for (var j = 0; j < jugadoresPartida.count; j++) {
                    if (jugadoresPartida.get(j).nombre === campos[0]) {
                        jugadoresPartida.setProperty(j, "saldo", campos[1]);
                        break;
                    }
                }
            }
        }
        function onShowdownIniciado(cartasCsv) {
            tuTurno = false;
            turnoNombre = "";
            cartasMesa = cartasCsv.length > 0 ? cartasCsv.split(",") : [];
            mesaJuego.botesShowdown = [];
            mesaJuego.botePulsado = -1;
        }
        function onCartasMostradas(jugador, cartasCsv, combo) {
            // (Sustituido por onManoRevelada: el showdown ya no abre un overlay.)
        }
        function onBoteEvaluado(numBote, cantidad, jugadoresCsv) {
            var competidores = jugadoresCsv.length > 0 ? jugadoresCsv.split(",") : [];
            var participantes = detallesBotes[numBote] || competidores.map(function(n) { return { nombre: n, aporte: 0 }; });
            mesaJuego.botesShowdown = mesaJuego.botesShowdown.concat([{
                numBote: numBote,
                cantidad: cantidad,
                ganador: "",
                premio: 0,
                participantes: participantes
            }]);
        }
        function onBoteGanado(jugador, premio, numBote, combo) {
            // Etiqueta del bote: quién lo ganó y cuánto se llevó (con empate, se suma).
            var botes = mesaJuego.botesShowdown.slice();
            for (var i = 0; i < botes.length; i++) {
                if (botes[i].numBote !== numBote) continue;
                botes[i] = Object.assign({}, botes[i], {
                    ganador: botes[i].ganador === "" ? jugador : botes[i].ganador,
                    premio: botes[i].premio + premio,
                    ganadores: (botes[i].ganadores || []).concat([{ nombre: jugador, premio: premio }])
                });
            }
            mesaJuego.botesShowdown = botes;
            // Resaltar la mano ganadora y anunciarlo (cinta, fichas al ganador, sonido).
            mesaJuego.marcarGanador(jugador, mejoresPorJugador[jugador] || []);
            mesaJuego.anunciarGanadorBote(numBote, jugador, premio, retirados.indexOf(nombreJugador) < 0,
                                          comboLocalizado(combo));
        }
        function onGanadorSinShowdown(jugador, bote) {
            // Todos se retiraron menos uno: la mesa se queda a la vista, cobra y (igual que
            // cualquier retirado) puede elegir si enseña su mano.
            mesaJuego.anunciarGanador(jugador, bote, retirados.indexOf(nombreJugador) < 0, "");
        }
        function onEsperandoVoto(mensaje) {
            mensajeVoto = mensaje;
            esperandoVotos = false;
            votoAbierto = true;
            votoPlazoSegundos = Math.round((redcliente.plazoVotoMs || 0) / 1000);
            votoInicioMs = Date.now();
            votoRestanteSegundos = votoPlazoSegundos;
            tuTurno = false;
            turnoNombre = "";
        }
        function onVotoConfirmado() {
            // Ack real del servidor a votar() -- ver el comentario largo
            // en Main.qml de qml/: el panel ya no se cierra al pulsar
            // "Continuar" de forma optimista, evita el softlock real
            // reportado (showdown abierto sin panel, tras una
            // reconexión fallida).
            esperandoVotos = votoAbierto;
            votoAbierto = false;
            mensajeVoto = "";
        }
        function onHostCambiado(host) {
            // El host efectivo cambió a mitad de partida -- mismo
            // recálculo que onLobbyActualizado/onPartidaIniciada.
            hostActual = host;
            soyHost = (host === nombreJugador);
        }
        function onEsperandoVotoExtension(mensaje) {
            votoExtensionMensaje = mensaje;
            votoExtensionAbierto = true;
            tuTurno = false;
            turnoNombre = "";
        }
        // FASE 2 (unanimidad conseguida): al host le llega este evento en
        // concreto (unicast) -- muestra el selector de cuántas manos
        // añadir en vez del mensaje genérico de espera.
        function onElegirManosExtraPedido(mensaje) {
            manosExtraMensaje = mensaje;
            soyYoQuienElige = true;
            esperandoManosExtra = true;
        }
        // FASE 2 para el resto (broadcast, incluido el propio host, pero
        // onElegirManosExtraPedido ya puso soyYoQuienElige=true para él).
        function onEsperandoEleccionManos(mensaje, host) {
            manosExtraMensaje = mensaje;
            esperandoManosExtra = true;
        }
        function onPartidaExtendida(manosExtra, nuevoObjetivoManos) {
            esperandoManosExtra = false;
            soyYoQuienElige = false;
            // BUG real encontrado en vivo: "Mano X/Y" se quedaba con el
            // objetivo original tras extender -- ya viene calculado del
            // servidor, no hace falta sumarlo aquí.
            objetivoManos = nuevoObjetivoManos;
        }
        // manosDisputadasFinal/mejorManoFinal/mejorManoJugadorFinal/
        // eliminacionesFinal se leen de redcliente (propiedades, no
        // parámetros de la señal) -- ver el comentario largo en
        // NetworkClient.hpp junto a esas Q_PROPERTY: en el APK de Android
        // real, una señal de 7 parámetros aquí perdía los 4 últimos en
        // silencio (bug visto solo ahí). estadisticasFinCambiaron() se
        // emite justo antes que esta señal, así que las propiedades ya
        // están al día para cuando se leen aquí.
        function onFinDePartida(ganador, saldo, porLimite) {
            ganadorFinal = ganador;
            saldoFinal = saldo;
            finPorLimite = porLimite;
            manosDisputadasFinal = redcliente.manosDisputadasFinal;
            mejorManoFinal = redcliente.mejorManoFinal;
            mejorManoJugadorFinal = redcliente.mejorManoJugadorFinal;
            var eliminacionesCsv = redcliente.eliminacionesFinalCsv;
            eliminacionesFinal = eliminacionesCsv.length > 0
                ? eliminacionesCsv.split(";").map(function(par) {
                      var campos = par.split(":");
                      return { nombre: campos[0], mano: campos[1] };
                  })
                : [];
            partidaGuardada = false;
            tuTurno = false;
            turnoNombre = "";
            showdownAbierto = false;
            votoAbierto = false;
            votoExtensionAbierto = false;
            esperandoManosExtra = false;
            soyYoQuienElige = false;
            // Torneos > Solitario: si esto era un reto (retoEnCurso), se
            // comprueba aquí si lo ganaste -- "ganador" es el parámetro de
            // esta misma función. NO se reclama nada todavía (eso exige
            // conexión, ver retoGanadoPendiente()); solo se marca
            // localmente, tenga o no tenga conexión la app después.
            if (retoEnCurso !== "" && ganador === nombreJugador) {
                marcarRetoGanadoPendiente(retoEnCurso);
            }
            retoEnCurso = "";
            retosGuardadosRev++;  // terminar la partida borra el guardado del reto
            pantalla = "Fin";
            // Modo offline (Torneos > Solitario) -- ver el comentario
            // gemelo en qml/Main.qml (escritorio). Va ANTES de las
            // llamadas de red de abajo (los datos de LocalGameClient ya
            // se leyeron más arriba).
            if (ventana.modoOfflineActivo && !ventana.sesionOffline) {
                modoJuego.activarModoRed();
                ventana.modoOfflineActivo = false;
                // La partida local que acaba de terminar dejó XP/logros/manos pendientes:
                // se entregan ya, no en el próximo inicio de sesión.
                if (tokenSesion !== "") ventana.pedirDatosDeCuenta();
            }
        }
        function onPartidaGuardada(archivo) {
            // BUG corregido (visto en vivo: "Guardar y salir" desde dentro
            // del showdown dejaba la pantalla congelada): esto solo ponía
            // el booleano, pero nada disparaba ir a ningún sitio. La
            // pantalla Fin ya tenía preparado el texto "PARTIDA GUARDADA"
            // (ver partidaGuardada más abajo) — solo faltaba navegar ahí,
            // igual que ya hacen onFinDePartida/onAbandonaste.
            partidaGuardada = true;
            notaGuardada = !ventana.mesasCerradas || ventana.modoOfflineActivo ? ""
                         : Idioma.t(tokenSesion !== "" ? "fin_por_reinicio" : "fin_por_reinicio_invitado");
            showdownAbierto = false;
            votoAbierto = false;
            votoExtensionAbierto = false;
            esperandoManosExtra = false;
            soyYoQuienElige = false;
            if (retoEnCurso !== "") {
                // "Guardar y salir" desde un reto: de vuelta a la lista de retos,
                // donde la tarjeta ya dice "Continuar".
                retoEnCurso = "";
                retosGuardadosRev++;
                partidaGuardada = false;
                pantalla = "Torneos";
            } else {
                pantalla = "Fin";
            }
            if (ventana.modoOfflineActivo && !ventana.sesionOffline) {
                modoJuego.activarModoRed();
                ventana.modoOfflineActivo = false;
                // La partida local que acaba de terminar dejó XP/logros/manos pendientes:
                // se entregan ya, no en el próximo inicio de sesión.
                if (tokenSesion !== "") ventana.pedirDatosDeCuenta();
            }
        }
        function onAbandonaste(mensaje) {
            mensajeErrorConexion = mensaje;
            showdownAbierto = false;
            votoAbierto = false;
            votoExtensionAbierto = false;
            esperandoManosExtra = false;
            soyYoQuienElige = false;
            // Bug real reportado: sin esto, soyHost se quedaba en true
            // para siempre tras abandonar -- ver Main.qml de qml/.
            soyHost = false;
            // Ver el comentario gemelo en qml/Main.qml.
            pantalla = retoEnCurso !== "" ? "Torneos" : (salaConBots || ventana.modoOfflineActivo) ? "Portada" : "Salas";
            salaConBots = false;
            retoEnCurso = "";
            retosGuardadosRev++;
            // Ver el comentario en onFinDePartida -- aquí va ANTES de las
            // llamadas de red porque ninguna lee nada de LocalGameClient primero.
            if (ventana.modoOfflineActivo && !ventana.sesionOffline) {
                modoJuego.activarModoRed();
                ventana.modoOfflineActivo = false;
                // La partida local que acaba de terminar dejó XP/logros/manos pendientes:
                // se entregan ya, no en el próximo inicio de sesión.
                if (tokenSesion !== "") ventana.pedirDatosDeCuenta();
            }
            redcliente.refrescarSalas(servidorHost, servidorPuerto);
        }
        function onError(mensaje) {
            mensajeErrorConexion = Idioma.t("prefijo_error") + mensaje;
        }
        function onConexionComprobada(conectado) {
            comprobandoConexion = false;
            conectadoAlServidor = conectado;
            // Login automático que se quedó sin respuesta (onReautenticacionSinRespuesta):
            // en cuanto vuelve a haber servidor, se reintenta con el mismo token.
            if (conectado && reautenticacionPendiente) {
                reautenticacionPendiente = false;
                if (tokenSesion !== "" && pantalla === "Inicio" && !decisionInicioTomada)
                    redcliente.iniciarSesionConToken(servidorHost, servidorPuerto, tokenSesion);
            }
        }
        function onNombreRechazado(mensaje) {
            pantalla = "Inicio";
            mensajeErrorConexion = mensaje;
        }
        function onErrorSala(mensaje) {
            const solo = arrancarAlCrear;
            arrancarAlCrear = false;
            pantalla = solo ? "CrearSala" : "Salas";
            if (ventana.mesasCerradas) {
                // Contra bots no hace falta el servidor; y «Elige mesa» ya cuenta lo que pasa.
                if (solo && soportaLocal) { Qt.callLater(formularioSala.confirmar); return; }
                if (!solo && !viendoGuardadas) return;
            }
            mensajeErrorConexion = mensaje;
        }
        function onNombreAsignado(nombre) {
            nombreJugador = nombre;
        }
        function onCierreServidor(segundos) {
            ventana.cierreServidorA = segundos < 0 ? 0 : Date.now() / 1000 + segundos;
        }
        function onSalasActualizadas(salasCsv) {
            ventana.refrescandoSalas = false;
            // Igual que la última vez: no rehacer las mesas (parpadearían y se perdería el sitio).
            if (salasCsv === ventana._salasCsv) return;
            ventana._salasCsv = salasCsv;
            salasDisponibles.clear();
            if (salasCsv.length === 0) return;
            var salas = salasCsv.split(";");
            for (var i = 0; i < salas.length; i++) {
                var campos = salas[i].split(":");
                salasDisponibles.append({
                    id: campos[0],
                    conectados: parseInt(campos[1]),
                    esperados: parseInt(campos[2]),
                    nombre: campos.slice(3).join(":")
                });
            }
        }
        function onGuardadasActualizadas(guardadasCsv) {
            ventana.refrescandoGuardadas = false;
            guardadasDisponibles.clear();
            if (guardadasCsv.length === 0) return;
            var guardadas = guardadasCsv.split(";");
            for (var i = 0; i < guardadas.length; i++) {
                var campos = guardadas[i].split(":");
                guardadasDisponibles.append({
                    archivo: campos[0],
                    humanos: parseInt(campos[1]),
                    bots: parseInt(campos[2]),
                    fecha: campos.slice(3).join(":")
                });
            }
        }
        function onRankingActualizado(rankingCsv, acabadosCsv, temporadaCsv) {
            var filas = [];
            // Acabados (fase 2 del material): llegan en una lista aparte, por
            // accountId -- ver CONSULTAR_RANKING en el servidor. "" con un
            // servidor anterior, y entonces todo sigue al marco.
            var acabadosPorCuenta = ({});
            if (acabadosCsv) {
                var filasAcabado = acabadosCsv.split(";");
                for (var k = 0; k < filasAcabado.length; k++) {
                    var ca = filasAcabado[k].split(":");
                    acabadosPorCuenta[ca[0]] = ca;
                }
            }
            if (rankingCsv.length > 0) {
                var partes = rankingCsv.split(";");
                for (var i = 0; i < partes.length; i++) {
                    var campos = partes[i].split(":");
                    // accountId antepuesto (Cerrar Social v1) -- abre el
                    // perfil público de cada fila. "elo" es la Fase 3. Los
                    // 7 campos de loadout son el podio de Ranking (Fase
                    // M3 del port a móvil, 2026-09-01) -- mismo formato
                    // exacto que escritorio.
                    filas.push({
                        accountId: parseInt(campos[0]),
                        partidasJugadas: parseInt(campos[1]),
                        partidasGanadas: parseInt(campos[2]),
                        elo: parseInt(campos[3]),
                        tieneMarcoBasico: campos[4] === "1",
                        textura: campos[5],
                        efecto: campos[6],
                        decoracionLateral1: campos[7],
                        decoracionLateral2: campos[8],
                        decoracionSuperior: campos[9],
                        acabadoLateral1: acabadosPorCuenta[campos[0]] ? acabadosPorCuenta[campos[0]][1] || "" : "",
                        acabadoLateral2: acabadosPorCuenta[campos[0]] ? acabadosPorCuenta[campos[0]][2] || "" : "",
                        acabadoSuperior: acabadosPorCuenta[campos[0]] ? acabadosPorCuenta[campos[0]][3] || "" : "",
                        titulo: campos[10],
                        username: campos.slice(11).join(":")
                    });
                }
            }
            ventana.rankingCrudo = filas;
            // La temporada ya viene en su orden: primero quien opta al podio.
            ventana.rankingTemporada = (temporadaCsv || "").split(";").filter(function(f) { return f !== ""; }).map(function(f) {
                var c = f.split(":");
                return { accountId: parseInt(c[0]), puesto: parseInt(c[1]), elo: parseInt(c[2]),
                         partidasJugadas: parseInt(c[3]), rivales: parseInt(c[4]), partidasGanadas: parseInt(c[5]),
                         tieneMarcoBasico: c[6] === "1", textura: c[7], efecto: c[8],
                         decoracionLateral1: c[9], decoracionLateral2: c[10], decoracionSuperior: c[11],
                         acabadoLateral1: c[12], acabadoLateral2: c[13], acabadoSuperior: c[14],
                         titulo: c[15], username: c.slice(16).join(":") };
            });
            ventana.reordenarRanking();
        }
        // redcliente.estadisticasCuenta es una Q_PROPERTY (QVariantMap), no
        // parámetros de la señal -- ver el comentario largo junto a
        // consultarEstadisticas() en NetworkClient.hpp (bug real de Android
        // con señales de muchos parámetros).
        // Respuesta a sincronizarXpOffline(). "acreditado" puede ser MENOR que
        // "reclamado": el servidor acota el XP ganado sin conexión a lo plausible
        // para el tiempo transcurrido (ver AccountManager::sincronizarXpOffline()).
        // Se confirma con lo ACREDITADO y se refrescan las estadísticas para que
        // el nivel de la pantalla refleje ya lo nuevo.
        function onXpOfflineSincronizado(acreditado, reclamado, mensaje) {
            modoJuego.confirmarXpOfflineSincronizado(acreditado);
            if (acreditado > 0) {
                redcliente.consultarEstadisticas(servidorHost, servidorPuerto, tokenSesion);
            }
            mensajeErrorConexion = mensaje;
        }
        // Respuesta a sincronizarProgresoOffline() -- victoria básica (marco
        // de Hierro)/logros/contador ganados sin conexión. Se confirma con
        // lo que el servidor dice que aplicó de verdad, y se refrescan
        // estadísticas Y logros para que el marco/logro se vea de inmediato
        // al reconectar, sin tener que reabrir sesión.
        function onProgresoOfflineSincronizado(marcoBasicoOtorgado, logrosDesbloqueados, boteSinShowdownAcreditado, mensaje) {
            modoJuego.confirmarProgresoOfflineSincronizado(logrosDesbloqueados, boteSinShowdownAcreditado);
            // Las manos mostradas (contadores de Cuenta > Perfil) no viajan de vuelta:
            // se descuenta lo enviado y se refrescan las estadísticas.
            var hubo_manos = manosMostradasEnCurso !== "";
            modoJuego.confirmarManosMostradasSincronizadas(manosMostradasEnCurso);
            manosMostradasEnCurso = "";
            if (marcoBasicoOtorgado || logrosDesbloqueados.length > 0 || hubo_manos) {
                redcliente.consultarEstadisticas(servidorHost, servidorPuerto, tokenSesion);
                redcliente.consultarLogros(servidorHost, servidorPuerto, tokenSesion);
            }
            if (mensaje !== "") mensajeErrorConexion = mensaje;
        }
        function onEstadisticasCuentaCambiaron() {
            var m = redcliente.estadisticasCuenta;
            if (m.manosJugadas === undefined) return;  // sin cuenta (invitado): mapa vacío
            ventana.statsLeidas = true;
            ventana.statsManosJugadas = m.manosJugadas;
            ventana.statsManosGanadas = m.manosGanadas;
            ventana.statsPartidasJugadas = m.partidasJugadas;
            ventana.statsPartidasGanadas = m.partidasGanadas;
            ventana.statsTieneMarcoBasico = m.tieneMarcoBasico;
            ventana.statsXpTotal = m.xpTotal;
            ventana.statsVecesGanoSinShowdown = m.vecesGanoSinShowdown;
            ventana.statsRachaManosGanadas = m.rachaManosGanadas;
            ventana.statsRachaFaroles = m.rachaFaroles;
            ventana.statsVecesRetirado = m.vecesRetirado;
            ventana.statsVecesAbandonada = m.vecesAbandonada;
            ventana.statsRachaActual = m.rachaActual;
            ventana.statsRachaMaxima = m.rachaMaxima;
            ventana.statsMayorBote = m.mayorBote;
            ventana.statsMejorManoNombre = m.mejorManoNombre;
            ventana.statsMejorManoFecha = m.mejorManoFecha;
            ventana.statsVecesCartaAlta = m.vecesCartaAlta;
            ventana.statsVecesPareja = m.vecesPareja;
            ventana.statsVecesDoblePareja = m.vecesDoblePareja;
            ventana.statsVecesTrio = m.vecesTrio;
            ventana.statsVecesEscalera = m.vecesEscalera;
            ventana.statsVecesColor = m.vecesColor;
            ventana.statsVecesFullHouse = m.vecesFullHouse;
            ventana.statsVecesPoker = m.vecesPoker;
            ventana.statsVecesEscaleraColor = m.vecesEscaleraColor;
            ventana.statsVecesEscaleraReal = m.vecesEscaleraReal;
            ventana.statsTreboles = m.treboles;
            ventana.statsCodigoDesde = m.codigoRecuperacionEn === undefined ? -1 : m.codigoRecuperacionEn;
            ventana.statsEsAdmin = m.esAdmin;
            if (m.username && ventana.tokenSesion !== "" && ventana.pantalla !== "Partida" && ventana.pantalla !== "Lobby") ventana.nombreJugador = m.username;
            ventana.mostrarAviso(m.aviso || "");
        }
        function onGuardadaRenombrada(mensaje) {
            if (mensaje.length > 0) mensajeErrorConexion = mensaje;
            redcliente.listarGuardadas(servidorHost, servidorPuerto);
        }
        function onGuardadaBorrada(mensaje) {
            if (mensaje.length > 0) mensajeErrorConexion = mensaje;
            redcliente.listarGuardadas(servidorHost, servidorPuerto);
        }
        function onAvisoRecompra(puedeRecomprar) {
            puedoRecomprar = puedeRecomprar;
            recompraSolicitada = false;
        }
        function onReconectando(segundosRestantes) {
            reconectandoAhora = true;
            segundosReconexion = segundosRestantes;
            ventana.animacionesMesaActivas = false;
        }
        function onReconectado() {
            reconectandoAhora = false;
        }
        // El servidor manda el estado completo tras reconectar: se descarta lo transitorio
        // que quedara de antes de caerse (un showdown abierto, un turno que ya pasó...) y
        // la pantalla se reconstruye con lo que llega a continuación. Sin esto, se volvía
        // a la partida con el showdown de antes tapando la mesa y sin poder hacer nada.
        function onResincronizado() {
            // No se anima el estado que llega de golpe: hasta la próxima mano nueva.
            ventana.animacionesMesaActivas = false;
            mesaJuego.reiniciarSinAnimar();
            mesaJuego.eliminados = [];
            ventana.puedeMostrarMisCartas = false;
            ventana.colaEliminados = [];
            mejoresPorJugador = ({});
            detallesBotes = ({});
            showdownAbierto = false;
            votoAbierto = false;
            votoExtensionAbierto = false;
            esperandoManosExtra = false;
            soyYoQuienElige = false;
            tuTurno = false;
            revealsShowdown = [];
            resumenBotes = [];
            cartasMesa = [];
            miCarta1 = "";
            miCarta2 = "";
            puedoRecomprar = false;
            recompraSolicitada = false;
        }
        function onReconexionFallida(motivo) {
            reconectandoAhora = false;
            // Mismo motivo que onAbandonaste/onFinDePartida/
            // onPartidaGuardada: sin esto, un showdown/voto que seguía
            // abierto cuando se cayó la conexión se quedaba tapando la
            // pantalla de Inicio para siempre (bug real reportado, parte
            // del softlock de reconexión) -- incluye el arranque en frío
            // (intentarRecuperarSesion) que puede caer aquí sin haber
            // tenido nunca noticia del estado real de la mano.
            showdownAbierto = false;
            votoAbierto = false;
            votoExtensionAbierto = false;
            esperandoManosExtra = false;
            soyYoQuienElige = false;
            pantalla = "Inicio";
            // Con motivo, el servidor dijo por qué (p. ej. la partida terminó
            // mientras estabas fuera); sin él, se agotó el minuto de reintentos.
            // 20s y no los 5s de siempre: es el único aviso de por qué te
            // sacó a Inicio (partida ya inexistente, minuto agotado), y en
            // 5s pasaba sin que se llegara a leer (reportado 2026-09-18).
            timerErrorConexion.interval = 20000;
            mensajeErrorConexion = motivo ? motivo : "error_conexion_perdida";
        }
    }

    // El paño en penumbra detrás de las páginas (la Portada, Inicio y la mesa traen el suyo).
    FondoPagina {
        anchors.fill: parent
        visible: ["Inicio", "Portada", "Partida"].concat(ventana.tokenSesion !== "" ? ["Tienda"] : []).indexOf(ventana.pantalla) === -1
    }

    // ── Entrar: Inicio, Login y Registro ─────────────────────────────────
    PantallaInicio {
        visible: ventana.pantalla === "Inicio"
        anchors.fill: parent
        comprobando: ventana.comprobandoConexion
        conectado: ventana.conectadoAlServidor
        permiteLocal: soportaLocal
        cuentaGuardada: modoJuego.hayIdentidadCacheada ? modoJuego.usernameCacheado : ""
        mensajeError: ventana.mensajeErrorConexion !== "" ? ventana.resolverMensajeServidor(ventana.mensajeErrorConexion) : ""
        version: versionChecker.versionActual
        versionNueva: versionChecker.hayVersionNueva ? versionChecker.versionRemota : ""
        onEntrar: { ventana.mensajeErrorLogin = ""; ventana.pantalla = "Login"; }
        onCrearCuenta: { ventana.mensajeErrorLogin = ""; ventana.pantalla = "Registro"; }
        onEntrarInvitado: {
            // Una reautenticación silenciosa todavía en vuelo no debe acabar mandando
            // un token real "jugando de invitado" (ver decisionInicioTomada).
            ventana.decisionInicioTomada = true;
            ventana.tokenSesion = "";
            ventana.asegurarNombre();
            ventana.mensajeErrorConexion = "";
            ventana.pantalla = "Portada";
        }
        onJugarSinConexion: (conCuenta) => ventana.entrarSinConexion(conCuenta)
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
        navegador: ventana.navegador
        onSalir: { ventana.saliendoExplicitamente = true; Qt.quit(); }
    }
    PantallaAcceso {
        id: pantallaAcceso
        readonly property var modos: ({ Login: "entrar", Registro: "crear", Recuperar: "recuperar", Codigo: "codigo" })
        visible: modos[ventana.pantalla] !== undefined
        anchors.fill: parent
        Binding on modo { when: pantallaAcceso.visible; value: pantallaAcceso.modos[ventana.pantalla]; restoreMode: Binding.RestoreNone }
        enviando: ventana.enviandoLogin
        mensajeError: ventana.mensajeErrorLogin !== "" ? ventana.resolverMensajeServidor(ventana.mensajeErrorLogin) : ""
        codigoNuevo: ventana.codigoRecuperacionNuevo
        nombre: ventana.nombreJugador
        guardarImagen: ventana.guardarImagen
        onFallo: (clave) => ventana.mensajeErrorLogin = clave
        onIrAModo: (cual) => ventana.pantalla = Object.keys(modos).find((p) => modos[p] === cual)
        onCodigoVisto: ventana.pantalla = "Portada"
        onAtras: { ventana.mensajeErrorLogin = ""; ventana.atras(); }
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
        // Entrar a propósito: la respuesta ya no es "tardía" y se atiende.
        function pedir() { ventana.decisionInicioTomada = false; ventana.enviandoLogin = true; }
        onIniciarSesion: (usuario, clave) => { pedir(); redcliente.iniciarSesion(ventana.servidorHost, ventana.servidorPuerto, usuario, clave); }
        onCrearCuenta: (usuario, clave) => { pedir(); redcliente.registrar(ventana.servidorHost, ventana.servidorPuerto, usuario, clave); }
        onRecuperar: (usuario, codigo, clave) => { pedir(); redcliente.recuperarPassword(ventana.servidorHost, ventana.servidorPuerto, usuario, codigo, clave); }
    }

    // ── Portada ──────────────────────────────────────────────────────────
    Portada {
        id: portada
        visible: ventana.pantalla === "Portada"
        animar: ventana.nivelAnimaciones > 0
        anchors.fill: parent
        tapete: ventana.miTapete
        tapeteBorde: ventana.miTapeteBorde
        fotoTapete: ventana.miTapete === "tapete_foto" ? ventana.fotoMiaMesa : ""
        nombre: ventana.nombreJugador
        nivel: ventana.progresoNivelActual.nivel
        treboles: ventana.hayCuenta && !ventana.cargandoCuenta ? ventana.statsTreboles : -1
        conCuenta: ventana.hayCuenta
        cargando: ventana.cargandoCuenta
        onRepartiendoChanged: modoJuego.setEscenaOcupada(repartiendo)
        conRed: !ventana.sesionOffline
        accountId: ventana.miAccountId
        marco: ventana.hayCuenta ? Tema.marcoPorPartidasGanadas(ventana.statsPartidasGanadas, ventana.statsTieneMarcoBasico) : ""
        loadout: ventana.hayCuenta ? redcliente.loadoutMarco : ({})
        guardada: guardadasDisponibles.count > 0 ? guardadasDisponibles.get(0) : null
        salasConSitio: ventana.salasConSitio
        rachaDia: ventana.rachaDias
        rachaCobrada: ventana.rachaCobrada
        amigos: modeloAmigosConChat
        amigosEnLinea: ventana.amigosEnLinea
        retosDisponibles: torneosHabilitados && !ventana.retoDiarioCobrado
        retoHoy: ventana.retoDeHoy
        retoGanado: ventana.retoDeHoy.pendiente
        avisoAmigos: ventana.solicitudesPendientes > 0
        avisoCuenta: ventana.hayCuenta && ventana.statsCodigoDesde === 0
        avisoLogros: ventana.logrosPorReclamar > 0
        temporada: ventana.hayTemporada ? ventana.temporada : null
        ahora: ventana.ahora
        onVerTemporada: { pantallaTemporada.verActual(); ventana.irA("Temporada"); }
        onSeguir: ventana.reanudar(guardadasDisponibles.get(0).archivo)
        onJugarConBots: { ventana.salaConBots = true; ventana.mensajeErrorConexion = ""; ventana.pantalla = "CrearSala"; }
        onVerSalas: ventana.irA("Salas")
        onCrearMesa: if (ventana.mesasCerradas) ventana.irA("Salas"); else { ventana.salaConBots = false; ventana.mensajeErrorConexion = ""; ventana.pantalla = "CrearSala"; }
        onCobrarRacha: ventana.cobrarRacha()
        onJugarRetoHoy: ventana.iniciarReto(ventana.retoDeHoy, ventana.retoDeHoy.guardado)
        onCobrarRetoHoy: ventana.cobrarRetoDeHoy()
        onSeccion: (nombre) => ventana.irA(nombre)
        onAbrirAjustes: ventana.ajustesAbiertos = true
        onCrearCuenta: { ventana.mensajeErrorLogin = ""; ventana.pantalla = "Registro"; }
    }

    // ── Pantalla Salas (PantallaSalas.qml): aquí solo el cableado ────────
    PantallaSalas {
        cerrado: ventana.mesasCerradas
        permiteLocal: soportaLocal
        onJugarConBots: { ventana.salaConBots = true; ventana.mensajeErrorConexion = ""; ventana.pantalla = "CrearSala"; }
        visible: ventana.pantalla === "Salas"
        anchors.fill: parent
        salas: salasDisponibles
        guardadas: guardadasDisponibles
        offline: ventana.sesionOffline
        viendoGuardadas: ventana.viendoGuardadas
        refrescandoSalas: ventana.refrescandoSalas
        refrescandoGuardadas: ventana.refrescandoGuardadas
        mensajeError: ventana.mensajeErrorConexion !== ""
                      ? ventana.resolverMensajeServidor(ventana.mensajeErrorConexion) : ""

        onCrearSalaPedido: {
            ventana.salaConBots = false;
            ventana.mensajeErrorConexion = "";
            ventana.pantalla = "CrearSala";
        }
        onVerGuardadasPedido: (ver) => {
            ventana.viendoGuardadas = ver;
            if (ver) redcliente.listarGuardadas(ventana.servidorHost, ventana.servidorPuerto);
        }
        onAtras: ventana.atras()
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
        onRefrescarSalasPedido: {
            ventana.refrescandoSalas = true;
            redcliente.refrescarSalas(ventana.servidorHost, ventana.servidorPuerto);
        }
        onRefrescarGuardadasPedido: {
            ventana.refrescandoGuardadas = true;
            redcliente.listarGuardadas(ventana.servidorHost, ventana.servidorPuerto);
        }
        onAbrirSalaPedido: (salaId, nombre, conectados, esperados) =>
            popupSala.abrir(salaId, nombre, conectados, esperados)
        onReanudarPedido: (archivo) => ventana.reanudar(archivo)
        onRenombrarGuardadaPedido: (archivo) => {
            ventana.archivoARenombrar = archivo;
            campoRenombrar.abrir(archivo.replace(/\.pok$/, ""));
        }
        onBorrarGuardadaPedido: (archivo) => redcliente.borrarGuardada(
            ventana.servidorHost, ventana.servidorPuerto, archivo)
        onUnirsePorCodigoPedido: (codigo) => ventana.unirse("", codigo)
    }

    // ── Pantalla Ranking (PantallaRanking.qml) ───────────────────────────
    PantallaRanking {
        id: pantallaRanking
        visible: ventana.pantalla === "Ranking"
        anchors.fill: parent
        podio: ventana.rankingPodio
        resto: rankingModel
        orden: ventana.ordenRankingActual
        temporada: ventana.hayTemporada ? ventana.temporada : null
        conCuenta: ventana.hayCuenta
        ahora: ventana.ahora
        onVerTemporada: { pantallaTemporada.verActual(); ventana.irA("Temporada"); }
        yo: ventana.nombreJugador
        tituloDe: (codigo) => {
            const objeto = codigo !== "" ? ventana.objetoTiendaPorCodigo(codigo) : null;
            return objeto ? objeto.nombre : "";
        }
        onOrdenElegido: (indice) => { ventana.ordenRankingActual = indice; ventana.reordenarRanking(); }
        onVerPerfil: (accountId) => popupPerfilJugador.abrir(accountId)
        onAtras: ventana.atras()
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }

    // ── La vitrina de la temporada (PantallaTemporada.qml) ───────────────
    PantallaTemporada {
        id: pantallaTemporada
        visible: ventana.pantalla === "Temporada"
        anchors.fill: parent
        // Datos vivos: mientras la pantalla no se ve se queda con los últimos. Con un enlace
        // normal, cada respuesta del servidor la rehacía entera a escondidas (200 ms en un
        // móvil) y se notaba como un tirón en la que sí se ve. Lo mismo en Retos, Cuenta y Tienda.
        Binding on temporada { when: ventana.pantalla === "Temporada"; value: ventana.temporada; restoreMode: Binding.RestoreNone }
        ahora: ventana.ahora
        conCuenta: ventana.hayCuenta
        Binding on catalogo { when: ventana.pantalla === "Temporada"; value: ventana.tiendaCrudo; restoreMode: Binding.RestoreNone }
        Binding on retos { when: ventana.pantalla === "Temporada"; value: ventana.retosTemporada; restoreMode: Binding.RestoreNone }
        nombreJugador: ventana.nombreJugador
        accountId: ventana.miAccountId
        marco: ventana.marcoPropio
        loadout: redcliente.loadoutMarco || ({})
        treboles: ventana.hayCuenta ? ventana.statsTreboles : -1
        onVista: (id) => redcliente.marcarTemporadaVista(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, id)
        onPonerseTodo: (tema, puesto) => ventana.ponerseElPodio(tema, puesto)
        onSeccion: (nombre, pestana) => {
            ventana.irA(nombre);
            if (nombre === "Tienda") ventana.pestanaTiendaActual = pestana;
            if (nombre === "Torneos") pantallaRetos.verTemporada = true;
        }
        onAtras: ventana.atras()
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }

    // ── Pantalla Retos (PantallaRetos.qml) ───────────────────────────────
    PantallaRetos {
        id: pantallaRetos
        visible: ventana.pantalla === "Torneos" && torneosHabilitados
        anchors.fill: parent
        Binding on escalera { when: ventana.pantalla === "Torneos"; value: ventana.escaleraRetos; restoreMode: Binding.RestoreNone }
        Binding on escaleraTemporada { when: ventana.pantalla === "Torneos"; value: ventana.retosTemporada; restoreMode: Binding.RestoreNone }
        temaTemporada: ventana.hayTemporada ? ventana.temporada.tema : ""
        quedaTemporada: ventana.hayTemporada ? Temporadas.queda(ventana.temporada.termina, ventana.ahora) : ""
        diario: ventana.retoDeHoy
        diarioCobrado: ventana.retoDiarioCobrado
        nombreManana: ventana.retosDiarios[(ventana.retoDiarioDeHoyIndice(1))].nombre
        rachaDias: ventana.rachaDias
        rachaCobrada: ventana.rachaCobrada
        puedeReclamar: ventana.conectadoAlServidor && ventana.tokenSesion !== ""
        permiteLocal: soportaLocal
        treboles: ventana.hayCuenta ? ventana.statsTreboles : -1
        mensaje: ventana.mensajeTorneos !== "" ? Idioma.t(ventana.mensajeTorneos) : ""
        colorRareza: ventana.colorRareza
        onJugar: (reto, continuar) => ventana.iniciarReto(reto, continuar)
        onReclamar: (codigo) => ventana.reclamarReto(codigo)
        onReclamarDiario: ventana.cobrarRetoDeHoy()
        onCobrarRacha: ventana.cobrarRacha()
        onAtras: ventana.atras()
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }
    BarraSuperior {
        id: barraTorneos
        visible: ventana.pantalla === "Torneos" && !torneosHabilitados
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        textoCentro: Idioma.t("titulo_torneos")
        onAtras: ventana.atras()
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }
    // Compilado sin retos (POKER_TORNEOS=OFF).
    Proximamente {
        visible: barraTorneos.visible
        anchors.top: barraTorneos.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        titulo: Idioma.t("titulo_torneos")
        descripcion: Idioma.t("torneos_proximamente_descripcion")
    }

    // ── Amigos (PantallaAmigos.qml) ──────────────────────────────────────
    PantallaAmigos {
        visible: ventana.pantalla === "Social" && ventana.tokenSesion !== ""
        anchors.fill: parent
        pestana: ventana.pestanaSocialActual
        amigos: modeloAmigosConChat
        encontrados: modeloBusqueda
        recientes: modeloRecientes
        solicitudes: modeloSolicitudes
        bloqueados: modeloBloqueados
        onDesbloquear: (accountId, username) => ventana.accionPersona("desbloquear", accountId, username)
        pendientes: ventana.solicitudesPendientes
        mensaje: ventana.mensajeErrorSocial !== "" ? ventana.resolverMensajeServidor(ventana.mensajeErrorSocial) : ""
        onPestanaElegida: (indice) => ventana.abrirPestanaSocial(indice)
        onChatear: (accountId, username, estado) => popupChatDirecto.abrir(accountId, username, estado)
        onVerPerfil: (accountId) => popupPerfilJugador.abrir(accountId)
        onBuscar: (texto) => { ventana.mensajeErrorSocial = ""; redcliente.buscarJugadores(ventana.servidorHost, ventana.servidorPuerto, texto); }
        onPedirAmistad: (username) => {
            ventana.pendienteSolicitudUsername = username;
            redcliente.enviarSolicitudAmistad(ventana.servidorHost, ventana.servidorPuerto, username);
        }
        onResponder: (solicitudId, aceptar) => redcliente.responderSolicitud(ventana.servidorHost, ventana.servidorPuerto, solicitudId, aceptar)
        onAtras: ventana.atras()
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }

    // ── Sin cuenta: Tienda, Amigos y Cuenta comparten la misma página ────
    PantallaSinCuenta {
        readonly property string donde: ventana.pantalla
        visible: (donde === "Social" && ventana.tokenSesion === "")
                 || (donde === "Cuenta" && !ventana.hayCuenta)
                 || (donde === "Tienda" && ventana.tokenSesion === "")
        anchors.fill: parent
        titulo: Idioma.t(donde === "Social" ? "portada_amigos" : donde === "Cuenta" ? "titulo_cuenta" : "titulo_tienda")
        texto: Idioma.t(donde === "Social" ? "social_invitado_aviso" : donde === "Cuenta" ? "cuenta_invitado_aviso_movil" : "tienda_invitado_aviso")
        onEntrar: { ventana.mensajeErrorLogin = ""; ventana.pantalla = "Login"; }
        onCrearCuenta: { ventana.mensajeErrorLogin = ""; ventana.pantalla = "Registro"; }
        onAtras: ventana.atras()
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }

    // ── Pantalla Cuenta (PantallaCuenta.qml) ─────────────────────────────
    PantallaCuenta {
        visible: ventana.pantalla === "Cuenta" && ventana.hayCuenta
        anchors.fill: parent
        nombre: ventana.nombreJugador
        accountId: ventana.miAccountId
        marco: ventana.marcoPropio
        loadout: redcliente.loadoutMarco
        readonly property var infoTitulo: ventana.objetoTiendaPorCodigo(redcliente.loadoutMarco.titulo || "")
        titulo: infoTitulo ? infoTitulo.nombre : ""
        colorTitulo: ventana.colorRareza(infoTitulo ? infoTitulo.rareza : "")
        treboles: ventana.statsTreboles
        nivel: ventana.progresoNivelActual
        offline: ventana.sesionOffline
        subiendoFoto: ventana.subiendoFotoPerfil
        mensaje: ventana.errorFotoPerfil !== "" ? ventana.errorFotoPerfil : ventana.mensajeLogros !== "" ? Idioma.t(ventana.mensajeLogros) : ""
        pestana: ventana.pestanaCuentaActual
        Binding on numeros {
            when: ventana.pantalla === "Cuenta"
            restoreMode: Binding.RestoreNone
            value: [
                { etiqueta: Idioma.t("stat_partidas_ganadas"), valor: Idioma.num(ventana.statsPartidasGanadas) + " / " + Idioma.num(ventana.statsPartidasJugadas) },
                { etiqueta: Idioma.t("stat_ratio_victorias"), valor: Math.round(100 * ventana.statsPartidasGanadas / Math.max(1, ventana.statsPartidasJugadas)) + " %" },
                { etiqueta: Idioma.t("stat_mayor_bote_ganado"), valor: Idioma.num(ventana.statsMayorBote), ficha: true },
                { etiqueta: Idioma.t("stat_manos_ganadas"), valor: Idioma.num(ventana.statsManosGanadas) + " / " + Idioma.num(ventana.statsManosJugadas) },
                { etiqueta: Idioma.tf("cuenta_racha_mejor", [ventana.statsRachaMaxima]), valor: ventana.statsRachaActual },
                { etiqueta: ventana.statsMejorManoFecha > 0 ? Idioma.t("stat_mejor_mano") + " · " + ventana.formatearFechaCorta(ventana.statsMejorManoFecha) : Idioma.t("stat_mejor_mano"),
                  valor: ventana.statsMejorManoFecha > 0 ? ventana.comboLocalizado(ventana.statsMejorManoNombre) : "—" }
            ]
        }
        Binding on combinaciones {
            when: ventana.pantalla === "Cuenta"
            restoreMode: Binding.RestoreNone
            value: [
                { etiqueta: Idioma.t("combo_escalera_real"), valor: ventana.statsVecesEscaleraReal },
                { etiqueta: Idioma.t("combo_escalera_color"), valor: ventana.statsVecesEscaleraColor },
                { etiqueta: Idioma.t("combo_poker"), valor: ventana.statsVecesPoker },
                { etiqueta: Idioma.t("combo_full_house"), valor: ventana.statsVecesFullHouse },
                { etiqueta: Idioma.t("combo_color"), valor: ventana.statsVecesColor },
                { etiqueta: Idioma.t("combo_escalera"), valor: ventana.statsVecesEscalera },
                { etiqueta: Idioma.t("combo_trio"), valor: ventana.statsVecesTrio },
                { etiqueta: Idioma.t("combo_doble_pareja"), valor: ventana.statsVecesDoblePareja },
                { etiqueta: Idioma.t("combo_pareja"), valor: ventana.statsVecesPareja },
                { etiqueta: Idioma.t("combo_carta_alta"), valor: ventana.statsVecesCartaAlta }
            ]
        }
        ganadas: ventana.statsPartidasGanadas
        marcoBasico: ventana.statsTieneMarcoBasico
        proximoUmbral: ventana.proximoUmbralMarco(ventana.statsPartidasGanadas, ventana.statsTieneMarcoBasico)
        proximoMarco: ventana.nombreProximoMarco(ventana.statsPartidasGanadas, ventana.statsTieneMarcoBasico)
        Binding on logros { when: ventana.pantalla === "Cuenta"; value: logrosModel; restoreMode: Binding.RestoreNone }
        logrosHechos: (ventana.logrosRev, ventana.logrosDesbloqueados())
        avisoLogros: ventana.logrosPorReclamar > 0
        colorRareza: ventana.colorRareza
        progresoLogro: ventana.progresoLogro
        onPestanaElegida: (indice) => ventana.pestanaCuentaActual = indice
        onPersonalizar: { ventana.irA("Tienda"); ventana.tiendaSoloMio = true; }
        onCambiarFoto: ventana.elegirFoto(false)
        onCambiarDatos: popupDatosCuenta.open()
        avisoDatos: ventana.statsCodigoDesde === 0
        esAdmin: !ventana.sesionOffline && redcliente.estadisticasCuenta.esAdmin === true
        avisoAdmin: redcliente.estadisticasCuenta.denuncias > 0
        onAbrirAdmin: popupFuncionalidadesAdmin.abrir()
        onCerrarSesion: redcliente.cerrarSesion(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion)
        onReclamarLogro: (codigo) => redcliente.reclamarLogro(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, codigo)
        onAtras: ventana.atras()
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }
    PopupDatosCuenta {
        id: popupDatosCuenta
        usuario: ventana.nombreJugador
        codigoDesde: ventana.statsCodigoDesde
        guardarImagen: ventana.guardarImagen
        mensajeError: ventana.mensajeErrorLogin !== "" ? ventana.resolverMensajeServidor(ventana.mensajeErrorLogin) : ""
        onFallo: (clave) => ventana.mensajeErrorLogin = clave
        onCambiarNombre: (nombre) => redcliente.cambiarNombreUsuario(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, nombre)
        onCambiarClave: (actual, nueva) => redcliente.cambiarPassword(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, actual, nueva)
        onBorrarCuenta: (clave) => confirmar.preguntar(Idioma.t("borrar_titulo"), Idioma.t("borrar_texto"), Idioma.t("borrar_boton"),
            () => redcliente.borrarCuenta(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, clave))
        onCrearCodigo: (clave) => redcliente.crearCodigoRecuperacion(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, clave)
    }
    // Foto de avatar y foto de mesa: elegir archivo, recortar y subir.
    // En la web el selector lo pone la página: el de Qt congela el juego (PaginaWeb.hpp).
    property bool fotoParaMesa: false
    function elegirFoto(paraMesa) {
        fotoParaMesa = paraMesa;
        ponerErrorFoto("");
        if (navegador) navegador.elegirFoto();
        else dialogoFoto.open();
    }
    function ponerErrorFoto(clave) {
        var texto = clave === "" ? "" : Idioma.t(clave);
        if (fotoParaMesa) errorFotoMesa = texto; else errorFotoPerfil = texto;
    }
    function ajustarFoto(archivo) {
        var copia = fotoHelper.preparar(archivo).toString();
        if (copia === "") ponerErrorFoto("error_imagen_invalida");
        else if (fotoParaMesa) popupRecorteFotoMesa.abrirCon(copia, "pastilla");
        else popupRecorteFoto.abrirCon(copia);
    }
    Connections {
        target: ventana.navegador
        function onFotoElegida(archivo) { ventana.ajustarFoto(archivo); }
        function onFotoFallida() { ventana.ponerErrorFoto("error_imagen_invalida"); }
    }
    FileDialog {
        id: dialogoFoto
        title: Idioma.t(ventana.fotoParaMesa ? "boton_subir_foto_mesa" : "boton_subir_foto")
        nameFilters: [Idioma.t("filtro_imagenes") + " (*.png *.jpg *.jpeg)"]
        onAccepted: ventana.ajustarFoto(dialogoFoto.selectedFile)
    }
    PopupRecorteFoto {
        id: popupRecorteFoto
        onConfirmado: (cropX, cropY, cropW, cropH) => {
            const base64 = fotoHelper.recortarRectYCodificar(popupRecorteFoto.archivo, cropX, cropY, cropW, cropH, 256, 256, 80);
            if (base64 === "") {
                ventana.errorFotoPerfil = Idioma.t("error_imagen_invalida");
                return;
            }
            ventana.subiendoFotoPerfil = true;
            redcliente.subirFotoPerfil(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, base64);
        }
    }
    PopupFotoMesa {
        id: popupFotoMesa
        onActivar: (slot) => redcliente.activarFotoMesa(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, slot)
    onSubir: (slot) => {
    ventana.huecoFotoMesaPendiente = slot;
    ventana.elegirFoto(true);
    }
        onEquipar: redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, "tapete", "tapete_foto", "")
        onQuitar: redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, "tapete", "")
    }
    PopupRecorteFoto {
        id: popupRecorteFotoMesa
        onConfirmado: (cropX, cropY, cropW, cropH) => {
            const base64 = fotoHelper.recortarRectYCodificar(popupRecorteFotoMesa.archivo, cropX, cropY, cropW, cropH, 1536, 768, 85);
            if (base64 === "") {
                ventana.errorFotoMesa = Idioma.t("error_imagen_invalida");
                return;
            }
            ventana.subiendoFotoMesa = true;
            redcliente.subirFotoMesa(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, base64, ventana.huecoFotoMesaPendiente);
        }
    }

    // ── Pantalla Tienda ──────────────────────────────────────────────────
    // Catálogo y personalización son la misma pantalla (Escaparate.qml).
    Escaparate {
        visible: ventana.pantalla === "Tienda" && ventana.tokenSesion !== ""
        anchors.fill: parent
        Binding on filas { when: ventana.pantalla === "Tienda"; value: ventana.calcularFilasTienda(); restoreMode: Binding.RestoreNone }
        seccion: ventana.pestanaTiendaActual
        soloMio: ventana.tiendaSoloMio
        busqueda: ventana.busquedaTienda
        nivel: ventana.progresoNivelActual.nivel
        treboles: ventana.statsTreboles
        mensaje: ventana.mensajeTienda !== "" ? ventana.resolverMensajeServidor(ventana.mensajeTienda) : ventana.errorFotoMesa
        nota: ventana.subiendoFotoMesa ? Idioma.t("texto_subiendo_foto") : ""
        verCodigos: ventana.statsEsAdmin === true
        rutaIcono: ventana.rutaIconoObjetoTienda
        colorRareza: ventana.colorRareza
        nombreJugador: ventana.nombreJugador
        accountId: ventana.miAccountId
        marco: ventana.marcoPropio
        loadout: redcliente.loadoutMarco
        fotoMesa: ventana.fotoMiaMesa
        cartaBaraja: ventana.infoCartaSeleccionada()
        quedaTemporada: ventana.hayTemporada ? Temporadas.queda(ventana.temporada.termina, ventana.ahora) : ""
        onSeccionElegida: (indice) => { ventana.pestanaTiendaActual = indice; ventana.mensajeTienda = ""; }
        onSoloMioElegido: (si) => ventana.tiendaSoloMio = si
        onBuscar: (texto) => ventana.busquedaTienda = texto
        onComprar: (codigo) => redcliente.comprarObjeto(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, codigo)
        onPoner: (codigo, categoria) => ventana.ponerObjeto(codigo, categoria)
        onQuitar: (codigo, categoria) => ventana.quitarObjeto(codigo, categoria)
        onElegirCarta: popupSeleccionCarta.open()
        onAtras: ventana.atras()
    }

    PopupTapete {
        id: popupTapete
        onElegido: (codigo, variante) =>
            redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, popupTapete.slot, codigo, variante)
        onQuitado: redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, popupTapete.slot, "")
    }

    PopupPalo {
        id: popupPalo
        onElegido: (codigo, palo) =>
            redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, "decoracion_superior", codigo, palo)
    }

    PopupColorFicha {
        id: popupColorFicha
        onElegido: (codigo, color) =>
            redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, "efecto", codigo, color)
    }

    PopupSonidos {
        id: popupSonidos
        volumen: ventana.volumenSonidos
        sonidosSilenciados: ventana.sonidosSilenciados
        onVolumenCambiado: (valor) => ventana.volumenSonidos = valor
        onGrupoAlternado: (grupo) => ventana.alternarGrupoSonido(grupo)
        onProbarSonido: ventana.sonar("ganar", {})
    }

    PopupAcabado {
        id: popupAcabado
        onAcabadoElegido: (slot, codigo, acabado) =>
            redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, slot, codigo, acabado)
        onQuitado: (slot) => redcliente.equiparObjeto(servidorHost, servidorPuerto, tokenSesion, slot, "")
    }
    PopupSeleccionCarta {
        id: popupSeleccionCarta
        cartas: ventana.tiendaCrudo.filter(function(o) { return o.codigo.indexOf("carta_") === 0; })
        decoracionLateral1: redcliente.loadoutMarco.decoracionLateral1 || ""
        decoracionLateral2: redcliente.loadoutMarco.decoracionLateral2 || ""
        seleccionActual: ventana.cartaSeleccionada
        onCartaElegida: (codigo) => ventana.cartaSeleccionada = codigo
    }

    // ── Pantalla CrearSala (rediseño 2026-10-04) ───────────────────────────
    // A pantalla completa: sin barra superior ni riel. Ver FormularioSala.qml.
    FormularioSala {
        id: formularioSala
        visible: ventana.pantalla === "CrearSala"
        anchors.fill: parent
        sesionOffline: ventana.sesionOffline || (ventana.mesasCerradas && ventana.salaConBots && soportaLocal)
        conBots: ventana.salaConBots
        mensajeError: ventana.mensajeErrorConexion !== "" ? resolverMensajeServidor(ventana.mensajeErrorConexion) : ""
        onCancelar: ventana.pantalla = "Portada"
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
        onConfirmar: {
            ventana.asegurarNombre();
            // Sin conexión, el mismo formulario arranca una partida LOCAL.
            if (formularioSala.sesionOffline) {
                // Con sesión y las mesas cerradas: como un reto (ver iniciarReto()).
                if (!ventana.sesionOffline) {
                    modoJuego.activarModoLocal();
                    redcliente.setAcumularXpOffline(tokenSesion !== "");
                }
                ventana.modoOfflineActivo = true;
                redcliente.iniciarPartidaLocal(
                    ventana.nombreJugador,
                    formularioSala.numBots,
                    formularioSala.manos,
                    formularioSala.ciega,
                    formularioSala.saldo,
                    formularioSala.limite,
                    formularioSala.minRaise,
                    formularioSala.monteFijo,
                    formularioSala.dificultad,
                    formularioSala.recompra,
                    formularioSala.preguntarExtension);
                return;
            }
            var solo = ventana.salaConBots;
            ventana.arrancarAlCrear = solo;
            redcliente.crearSala(
                ventana.servidorHost, ventana.servidorPuerto, ventana.nombreJugador,
                formularioSala.nombreSala,
                solo ? false : formularioSala.publica,
                solo ? formularioSala.numBots + 1 : formularioSala.tamano,
                formularioSala.manos,
                formularioSala.ciega,
                formularioSala.saldo,
                formularioSala.limite,
                formularioSala.minRaise,
                formularioSala.monteFijo,
                formularioSala.dificultad,
                formularioSala.recompra,
                solo ? true : formularioSala.rellenar,
                solo ? false : formularioSala.abierta,
                formularioSala.preguntarExtension,
                formularioSala.temporizador,
                formularioSala.botsIA
            );
        }
    }

    // ── Pantalla Lobby (PantallaLobby.qml) ──────────────────────────────
    PantallaLobby {
        visible: ventana.pantalla === "Lobby"
        anchors.fill: parent
        anfitrion: ventana.hostActual
        soyAnfitrion: ventana.soyHost
        observando: redcliente.esEspectador
        yo: ventana.nombreJugador
        marcoPropio: ventana.marcoPropio
        miAccountId: ventana.miAccountId
        loadoutPropio: ventana.hayCuenta ? redcliente.loadoutMarco : ({})
        conectados: jugadoresConectados
        listos: ventana.listosActuales
        esperados: ventana.esperadosActuales
        faltan: ventana.faltanPorLlegar
        codigo: ventana.codigoSalaPropia
        // Un invitado no tiene amigos que invitar.
        puedeInvitar: ventana.tokenSesion !== "" && ventana.salaIdPropia !== ""
        enCola: ventana.listaEsperando
        aviso: ventana.mensajeEnEspera !== "" ? ventana.resolverMensajeServidor(ventana.mensajeEnEspera) : ""
        mensajes: mensajesChatSala
        chatActivo: ventana.chatActive
        onEmpezar: redcliente.empezarPartida()
        onInvitar: popupInvitarAmigos.abrir()
        // abandonar() manda LEAVE y evita el aviso de "reconectando".
        onSalir: { redcliente.abandonar(); ventana.irA("Salas"); }
        onEnviarChat: (texto) => redcliente.enviarChat(texto, "sala")
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }

    // ── Pantalla Partida ─────────────────────────────────────────────────
    // La mesa ocupa la pantalla entera; encima, lo que puedes hacer
    // (AccionesPartida) y el menú con el panel deslizante (ControlesPartida).
    Item {
        id: pantallaPartida
        visible: ventana.pantalla === "Partida"
        anchors.fill: parent

        Mesa {
            id: mesaJuego
            anchors.fill: parent
            anchors.rightMargin: controlesPartida.hueco
            extraDerecha: controlesPartida.hueco
            jugadores: jugadoresPartida
            cartasMesa: ventana.cartasMesa
            bote: ventana.boteActual
            turnoNombre: ventana.turnoNombre
            miNombreJugador: ventana.nombreJugador
            onVerJugador: (accountId) => popupPerfilJugador.abrir(accountId)
            fraccionTiempo: ventana.fraccionTiempoRestante
            inicioTurnoMs: ventana.inicioTurnoMs
            plazoTurnoMs: ventana.timeoutMsActual
            tuTurno: ventana.tuTurno
            miEstado: ventana.estadoPropio
            miJugada: ventana.comboLocalizado(ventana.comboActual)
            retirados: ventana.retirados
            dealerNombre: ventana.dealerNombre
            sbNombre: ventana.sbNombre
            bbNombre: ventana.bbNombre
            soloVsBots: ventana.soloVsBots
            miReversoSkin: redcliente.loadoutMarco.reversoCarta || ""
            tapete: ventana.tapeteMesaActivo
            tapeteBorde: ventana.tapeteBordeMesaActivo
            fotoTapete: ventana.fotoTapeteMesaActiva
            miCarta1: ventana.miCarta1
            miCarta2: ventana.miCarta2
            cartasOcultas: ventana.cartasOcultas
            onAlternarCartasOcultas: ventana.cartasOcultas = !ventana.cartasOcultas
            // Solo se animan eventos nuevos y con el nivel "completas".
            animar: ventana.animarMesa
            // Sonidos de la mesa (ver ventana.sonar).
            onRepartoIniciado: function(cartas, duracionMs) {
                ventana.sonar("reparto", { n: cartas, duracion: duracionMs });
            }
            onCartasRecogidas: function(cartas, duracionMs) {
                ventana.sonar("recogida", { n: cartas, duracion: duracionMs });
            }
            onComunitariasRepartidas: function(cuantas, inicioMs, duracionMs) {
                ventana.sonar(cuantas === 3 ? "flop" : "comunitaria",
                              { n: cuantas > 1 ? cuantas : undefined, duracion: duracionMs, inicio: inicioMs });
            }
            onFichasLanzadas: function(fichas, cantidad, inicioMs, duracionMs) {
                ventana.sonar("fichas", { factor: fichas / 8, duracion: duracionMs, inicio: inicioMs,
                                          vol: 0.55 + 0.45 * fichas / 8 });
            }
            onCobroLanzado: function(fichas, cantidad, inicioMs, duracionMs) {
                ventana.sonar("cobro", { factor: fichas / 8, duracion: duracionMs, inicio: inicioMs,
                                         vol: 0.55 + 0.45 * fichas / 8 });
            }
            onFoldLanzado: function(nombre) { ventana.sonar("fold", {}); }
            onAllInAnunciado: function(nombre, cantidad, grande) {
                ventana.sonar("allin", grande ? { vol: 1.0 } : { factor: 0.5, vol: 0.7 });
            }
            onGanadorAnunciado: function(nombre, esPropio, premio, participo) {
                if (esPropio) ventana.sonar("ganar", {});
                else if (participo) ventana.sonar("perder", {});
            }
            onEliminadoAnunciado: function(nombre, esPropio) {
                ventana.sonar("eliminado", esPropio ? {} : { vol: 0.6 });
            }
        }

        AccionesPartida {
            id: accionesPartida
            anchors.fill: mesaJuego
            atajos: !ventana.ajustesAbiertos && EstadoOverlays.popupActivo === null
            visible: !redcliente.esEspectador
            u: mesaJuego.u
            tuTurno: ventana.tuTurno
            enMano: mesaJuego.misCartasVisibles === 2 && !mesaJuego.meRetire && ventana.turnoNombre !== ""
            aPagar: ventana.aPagarParaIgualar
            saldo: ventana.miSaldoActual
            minSubida: ventana.minSubidaActual
            maxSubida: ventana.maxSubidaActual
            bote: ventana.boteActual
            ciega: ventana.ciegaActual
            apuestaCalle: mesaJuego.apuestaDeCalle(ventana.nombreJugador, ventana.miApuestaActual)
            confirmarAllIn: ventana.confirmarAllIn
            votoAbierto: ventana.votoAbierto
            votoSegundos: ventana.votoRestanteSegundos
            votoConPlazo: !ventana.modoOfflineActivo && ventana.votoPlazoSegundos > 0
            // Una partida suelta en el dispositivo con la sesión abierta no saldría en «Guardadas» (las del servidor).
            soyHost: ventana.soyHost && !(ventana.modoOfflineActivo && !ventana.sesionOffline && ventana.retoEnCurso === "")
            // "Mostrar cartas": solo si te retiraste o ganaste sin showdown Y tu mano no está ya revelada.
            puedeMostrarCartas: ventana.puedeMostrarMisCartas && !mesaJuego.muestras[ventana.nombreJugador]
            puedoRecomprar: ventana.puedoRecomprar
            recompraSolicitada: ventana.recompraSolicitada
            onAccion: (tipo, cantidad) => {
                redcliente.enviarAccion(tipo, cantidad);
                ventana.tuTurno = false;
                ventana.turnoNombre = "";
            }
            onRecomprar: {
                redcliente.pedirRecompra();
                ventana.recompraSolicitada = true;
            }
            // El grupo se cierra con el acuse del servidor (onVotoConfirmado), no antes.
            onSeguir: redcliente.votar()
            onAbandonar: {
                // 5 = MIN_MANOS_PARA_STATS en NetworkObserver.cpp (servidor) -- si cambia ahí, cambiar aquí también.
                if (ventana.tokenSesion !== "" && ventana.manoActual >= 5) confirmar.preguntar(Idioma.t("titulo_confirmar_abandono"), Idioma.t("texto_confirmar_abandono_descripcion"),
                                                                                                       Idioma.t("boton_abandonar"), ventana.abandonarPartida);
                else ventana.abandonarPartida();
            }
            onGuardar: {
                redcliente.guardarYSalir();
                ventana.votoAbierto = false;
            }
            onMostrarCartas: {
                ventana.puedeMostrarMisCartas = false;
                redcliente.mostrarCartas();
            }
        }
        ControlesPartida {
            id: controlesPartida
            cierraEn: ventana.mesasCerradas && !ventana.modoOfflineActivo ? ventana.minutosCierre : -1
            anchors.fill: parent
            acoplado: true
            Component.onCompleted: panelAbierto = ventana.panelPartidaAbierto
            onPanelAbiertoChanged: ventana.panelPartidaAbierto = panelAbierto
            Connections {  // lo guardado puede llegar después de crearse esto
                target: ventana
                function onPanelPartidaAbiertoChanged() { controlesPartida.panelAbierto = ventana.panelPartidaAbierto; }
            }
            u: mesaJuego.u
            manoActual: ventana.manoActual
            objetivoManos: ventana.objetivoManos
            ciega: ventana.ciegaActual
            conectado: !ventana.reconectandoAhora
            espectador: redcliente.esEspectador
            cartasOcultas: ventana.cartasOcultas
            panel.modeloHistorial: historial
            panel.modeloChat: mensajesChatPartida
            panel.miNombre: ventana.nombreJugador
            panel.soloLectura: redcliente.esEspectador
            panel.comboActual: ventana.comboLocalizado(ventana.comboActual)
            panel.comboProbable: ventana.comboLocalizado(ventana.comboProbable)
            panel.comboMaxima: ventana.comboLocalizado(ventana.comboMaxima)
            panel.cartasOcultas: ventana.cartasOcultas
            panel.aPagar: ventana.aPagarParaIgualar
            panel.bote: ventana.boteActual
            panel.tuTurno: ventana.tuTurno
            onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
            onAbrirChuleta: chuleta.open()
            onAlternarCartasOcultas: ventana.cartasOcultas = !ventana.cartasOcultas
            onDejarDeObservar: {
                redcliente.abandonar();
                ventana.pantalla = "Salas";
            }
        }

        PanelExtension {
            anchors.centerIn: mesaJuego
            votando: ventana.votoExtensionAbierto
            eligiendo: ventana.esperandoManosExtra
            eligesTu: ventana.soyYoQuienElige
            mensajeVoto: ventana.resolverMensajeServidor(ventana.votoExtensionMensaje)
            mensajeManos: ventana.resolverMensajeServidor(ventana.manosExtraMensaje)
            onVotado: (si) => { redcliente.votarExtension(si); ventana.votoExtensionAbierto = false; }
            onManosElegidas: (cuantas) => {
                redcliente.elegirManosExtra(cuantas);
                ventana.esperandoManosExtra = false;
                ventana.soyYoQuienElige = false;
            }
        }
    }

    // ── Pantalla Fin (PantallaFin.qml) ───────────────────────────────────
    PantallaFin {
        visible: ventana.pantalla === "Fin"
        anchors.fill: parent
        guardada: ventana.partidaGuardada
        notaGuardada: ventana.notaGuardada
        ganador: ventana.ganadorFinal
        datosGanador: ventana.pantalla === "Fin" ? ventana.cosmeticosDe(ventana.ganadorFinal) : ({})
        fichas: ventana.saldoFinal
        porLimite: ventana.finPorLimite
        manos: ventana.manosDisputadasFinal
        mejorMano: ventana.mejorManoFinal !== "" ? ventana.comboLocalizado(ventana.mejorManoFinal) : ""
        mejorManoDe: ventana.mejorManoJugadorFinal
        eliminaciones: ventana.eliminacionesFinal
        yo: ventana.nombreJugador
        onVolver: {
            ventana.codigoSalaPropia = "";
            ventana.salaIdPropia = "";
            ventana.pantalla = "Portada";
        }
        onAbrirAjustes: ventana.ajustesAbiertos = !ventana.ajustesAbiertos
    }

    // Al cambiar de pantalla, la nueva se destapa: un velo del color del fondo que se
    // retira. Vale para todas sin que cada una tenga su transición.
    Rectangle {
        id: velo
        anchors.fill: parent
        color: Tema.colorFondo
        opacity: 0
        visible: opacity > 0
        NumberAnimation { id: animVelo; target: velo; property: "opacity"; from: 0.85; to: 0; duration: 230; easing.type: Easing.OutCubic }
        EsperaFotogramas { id: esperaVelo; onListo: animVelo.restart() }
        Connections { target: ventana; function onPantallaChanged() { animVelo.stop(); velo.opacity = 0.85; esperaVelo.empezar(); } }
    }

    PanelAjustes {
        anchors.fill: parent
        conVentana: true
        conPantallaCompleta: ventana.navegador === null || ventana.navegador.admiteCompleta
        tamano: Math.round(Tema.zoomManual * 100)
        pantallaCompleta: ventana.navegador !== null ? ventana.navegador.completa : ventana.visibility === Window.FullScreen
        teclaPantallaCompleta: atajoPantallaCompleta.nativeText
        onCambiarTamano: (paso) => paso > 0 ? Tema.subirZoom() : Tema.bajarZoom()
        onAlternarPantallaCompleta: ventana.alternarPantallaCompleta()
        abierto: ventana.ajustesAbiertos
        mesa: ventana.pantalla !== "Partida" ? [] : [
            { etiqueta: Idioma.t("ajustes_ciega_actual"), valor: Math.round(ventana.ciegaActual / 2) + " / " + ventana.ciegaActual },
            { etiqueta: Idioma.t("ajustes_mano"), valor: ventana.manoActual + " / " + ventana.objetivoManos },
            { etiqueta: Idioma.t("ajustes_tipo_limite"),
              valor: [Idioma.t("limite_sin_limite"), Idioma.t("limite_limite_bote"), Idioma.t("limite_limite_fijo")][ventana.tipoLimiteActual] || "—" },
            { etiqueta: Idioma.t("ajustes_permite_recompra"), valor: Idioma.t(ventana.permitirRecompraActual ? "texto_si" : "texto_no") },
            { etiqueta: Idioma.t("ajustes_rellena_bots"), valor: Idioma.t(ventana.rellenarConBotsActual ? "texto_si" : "texto_no") },
            { etiqueta: Idioma.t("ajustes_pregunta_extender"), valor: Idioma.t(ventana.preguntarExtensionActual ? "texto_si" : "texto_no") }
        ].concat(ventana.codigoSalaPropia !== "" ? [{ etiqueta: Idioma.t("ajustes_codigo_invitacion"), valor: ventana.codigoSalaPropia }] : [])
        sonido: ventana.sonidoActivado
        animaciones: ventana.nivelAnimaciones
        confirmarAllIn: ventana.confirmarAllIn
        tengoTapete: ventana.miTapete !== ""
        verMiTapete: ventana.verMiTapete
        version: versionChecker.versionActual
        versionNueva: versionChecker.hayVersionNueva ? versionChecker.versionRemota : ""
        onCerrar: ventana.ajustesAbiertos = false
        onAlternarSonido: ventana.sonidoActivado = !ventana.sonidoActivado
        onAbrirSonidos: popupSonidos.abrir()
        // Sin animaciones, el modo local tampoco espera entre fases.
        onElegirAnimaciones: (nivel) => { ventana.nivelAnimaciones = nivel; modoJuego.setPausasAnimacion(nivel > 0); }
        onAlternarConfirmar: ventana.confirmarAllIn = !ventana.confirmarAllIn
        onAlternarTapete: ventana.verMiTapete = !ventana.verMiTapete
        // Descarga directa del fichero de esta plataforma (VersionChecker::urlDescarga()).
        onDescargar: Qt.openUrlExternally(versionChecker.urlDescarga)
    }

    // z alto: gana a cualquier otro aviso (enfrentamiento, voto) que siguiera abierto.
    VeloReconexion {
        anchors.fill: parent
        visible: ventana.reconectandoAhora
        segundos: ventana.segundosReconexion
        z: 100
    }

    // ── Cerrar Social v1: perfil público, invitar a sala, banner ──────────
    // Instancias únicas a nivel de ventana raíz -- mismo motivo que en
    // escritorio (ver Main.qml de qml/): el perfil se abre desde varias
    // pantallas (Social, Ranking), y el banner puede llegar en cualquier
    // pantalla de menú.
    PopupSala {
        id: popupSala
        onUnirse: (id) => ventana.unirse(id, "")
        onObservar: (id) => ventana.observar(id)
    }
    PopupPerfilJugador {
        id: popupPerfilJugador
        esAmigo: (ventana.relacionesRev, ventana.estaEn(modeloAmigos, accountId))
        bloqueado: (ventana.relacionesRev, ventana.estaEn(modeloBloqueados, accountId))
        soyYo: accountId === ventana.miAccountId || ventana.tokenSesion === ""
        onAccionPersona: (accion, id, nombre) => ventana.accionPersona(accion, id, nombre)
        servidorHost: ventana.servidorHost
        servidorPuerto: ventana.servidorPuerto
        tiendaCrudo: ventana.tiendaCrudo
    }
    // Overlay, no un panel embebido en una pestaña -- se abre desde
    // cualquier fila de Amigos, ver el comentario largo en
    // VistaChatDirecto.qml.
    VistaChatDirecto {
        id: popupChatDirecto
        onAccionPersona: (accion, id, nombre) => ventana.accionPersona(accion, id, nombre)
        miUsername: ventana.nombreJugador
        servidorHost: ventana.servidorHost
        servidorPuerto: ventana.servidorPuerto
    }
    PopupDenuncia {
        id: popupDenuncia
        onEnviar: (accountId, que, motivo, nota, bloquear) =>
            redcliente.denunciar(ventana.servidorHost, ventana.servidorPuerto, ventana.tokenSesion, accountId, que, motivo, nota, bloquear)
    }
    PopupConfirmar { id: confirmar }
    PopupConfirmar { id: avisoCuenta; botonNo: ""; peligro: false }
    PopupInvitarAmigos {
        id: popupInvitarAmigos
        servidorHost: ventana.servidorHost
        servidorPuerto: ventana.servidorPuerto
        salaId: ventana.salaIdPropia
        listaAmigos: modeloAmigos
    }
    PopupFuncionalidadesAdmin {
        id: popupFuncionalidadesAdmin
        pendientes: redcliente.estadisticasCuenta.denuncias || 0
        temporada: ventana.temporada
        servidorHost: ventana.servidorHost
        servidorPuerto: ventana.servidorPuerto
        tokenSesion: ventana.tokenSesion
    }
    BannerInvitacionSala {
        id: bannerInvitacionSala
        onUnirse: (salaId, codigo) => {
            redcliente.unirseASala(ventana.servidorHost, ventana.servidorPuerto,
                                    ventana.nombreJugador, salaId, codigo);
        }
    }
    BannerVersionNueva {
        id: bannerVersionNueva
    }

    ChuletaFlotante {
        id: chuleta
        parent: Overlay.overlay
    }

    CampoEmergente {
        id: campoRenombrar
        parent: Overlay.overlay
        etiqueta: Idioma.t("etiqueta_nuevo_nombre")
        onAceptado: (texto) => redcliente.renombrarGuardada(
            ventana.servidorHost, ventana.servidorPuerto,
            ventana.archivoARenombrar, texto)
    }
}
