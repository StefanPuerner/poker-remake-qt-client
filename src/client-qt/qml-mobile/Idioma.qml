// Idioma.qml (móvil) — mismo papel que src/client-qt/qml/Idioma.qml
// (escritorio, ver el comentario largo ahí para el porqué de cada cosa).
// Copia gemela a propósito -- mismo criterio que Tema.qml, "nada se
// hereda automáticamente" entre los dos árboles QML. Si tocas uno, toca
// el otro.
//
// Cómo se elige: property "actual" persistida (ver Settings en Main.qml,
// mismo patrón de sincronización manual que Tema.temaActual -- un alias
// directo a la propiedad de un singleton no funciona, ver el comentario
// de "tema" en Main.qml). Al primer arranque (nada guardado todavía) se
// detecta el idioma del sistema -- si no es de los tres, cae a español.
//
// Cómo se traduce una cadena NUEVA: añadir su clave a "textos" con las
// tres traducciones y llamar a Idioma.t("esa_clave") donde antes hubiera
// un literal. Una clave que falte en la tabla se devuelve TAL CUAL (nunca
// una cadena vacía ni un error) -- así queda un aviso legible de que
// falta traducir, en vez de romper nada, mientras se sigue convirtiendo
// el resto de la app poco a poco (ver el estado real, pantalla a
// pantalla, en docs/plan-idiomas.md -- hoy NO está toda traducida).
pragma Singleton
import QtQuick

QtObject {
    id: idioma

    property string actual: "es"  // "es" | "en" | "de"

    readonly property var idiomasDisponibles: ["es", "en", "de"]
    readonly property var nombreIdioma: ({
        "es": "Español", "en": "English", "de": "Deutsch"
    })

    // Qt.locale().name es "es_ES"/"en_US"/"de_DE" -- los dos primeros
    // caracteres bastan. Cualquier otro idioma del sistema cae a español,
    // no a inglés -- es el idioma nativo del proyecto y el que más se
    // conoce ya de sobra por dentro.
    function idiomaDelSistema() {
        var codigo = Qt.locale().name.substring(0, 2);
        return idiomasDisponibles.indexOf(codigo) !== -1 ? codigo : "es";
    }

    function t(clave) {
        var entrada = idioma.textos[clave];
        if (!entrada) return clave;
        return entrada[idioma.actual] || entrada.es || clave;
    }
    /// Segundos desde 1970 -> "6 ene 2027, 14:00".
    function fechaHora(segundos) {
        return new Date(Number(segundos) * 1000).toLocaleString(Qt.locale(idioma.actual), "d MMM yyyy, HH:mm");
    }
    // Cantidades con separador de miles: "1.240" (es, de) o "1,240" (en). Siempre
    // con esto en fichas y Tréboles: "12400" de un vistazo se confunde con "1240".
    function num(n) {
        var v = Math.round(Number(n) || 0);
        // A mano y no con una expresión regular: la de "cada tres cifras" pone el
        // separador DOS veces en Qt 6.7 (la versión del APK): "4,,000".
        var cifras = String(Math.abs(v)), s = "";
        for (var i = 0; i < cifras.length; i++) {
            if (i > 0 && (cifras.length - i) % 3 === 0) s += idioma.actual === "en" ? "," : ".";
            s += cifras[i];
        }
        return v < 0 ? "-" + s : s;
    }
    // Como t(), sustituyendo "{0}", "{1}"... por @p valores -- para textos
    // con una parte variable (un nombre, una cantidad).
    function tf(clave, valores) {
        var s = idioma.t(clave);
        for (var i = 0; i < valores.length; i++) {
            s = s.replace("{" + i + "}", valores[i]);
        }
        return s;
    }

    // "Ana", "Ana y Luis", "Ana, Luis y Eva".
    function lista(nombres) {
        if (nombres.length < 2) return nombres.join("");
        return tf("lista_union", [nombres.slice(0, -1).join(", "), nombres[nombres.length - 1]]);
    }

    // Qué está haciendo un amigo (ver NetworkClient::listarAmigos()). Un estado que no se
    // conozca es de un servidor más nuevo: está en línea, que es lo que importa.
    readonly property var clavesPresencia: ({
        "EN_PARTIDA": "portada_amigo_jugando", "EN_RETO": "portada_amigo_reto",
        "CON_BOTS": "portada_amigo_bots", "DESCONECTADO": "estado_desconectado", "": "estado_desconectado"
    })
    function presencia(estado) { return t(clavesPresencia[estado] || "portada_amigo_menu"); }
    function enLinea(estado) { return estado !== "" && estado !== "DESCONECTADO"; }

    // ── Textos del motor ─────────────────────────────────────────────────
    // El motor (en local y en el servidor) nombra las jugadas y las acciones
    // con textos fijos. Se traducen aquí, al pintar: así ni el protocolo ni los
    // clientes ya instalados se enteran, y cambiar de idioma con la partida
    // abierta retraduce también lo que ya estaba en el historial.
    readonly property var clavesCombo: ({
        "Carta Alta": "combo_carta_alta", "Pareja": "combo_pareja",
        "Doble Pareja": "combo_doble_pareja", "Trio": "combo_trio",
        "Escalera": "combo_escalera", "Color": "combo_color",
        "Full House": "combo_full_house", "Poker": "combo_poker",
        "Escalera Color": "combo_escalera_color", "Escalera Real": "combo_escalera_real",
        // Antes del flop: qué tipo de mano de salida es (HandPredictor.cpp)
        "Pocket pair": "combo_pre_pareja", "Suited connector": "combo_pre_conectadas_palo",
        "Suited 1-gap": "combo_pre_hueco_palo", "Suited": "combo_pre_mismo_palo",
        "Connectors": "combo_pre_conectadas", "Offsuit": "combo_pre_distinto_palo"
    })
    function combo(nombre) {
        var clave = clavesCombo[nombre];
        return clave ? t(clave) : nombre;  // "" u otro texto inesperado: tal cual
    }

    // "TS,5D" -> "10♠ 5♦"
    function cartasLegibles(csv) {
        var palos = { "S": "♠", "H": "♥", "D": "♦", "C": "♣" };
        return csv.split(",").map(function(c) {
            return c.slice(0, -1).replace("T", "10") + (palos[c.slice(-1)] || "");
        }).join(" ");
    }

    // Una línea del historial de la partida, tal como la emiten NetworkClient y
    // LocalGameObserver. Lo que no se reconozca se devuelve sin tocar.
    function lineaHistorial(linea) {
        var m;
        if ((m = /^: (FOLD|CHECK|CALL|RAISE|ALL_IN)(?: (\d+))?$/.exec(linea)))
            return tf("historial_" + m[1].toLowerCase(), [m[2] || ""]).replace(/\s+$/, "");
        if ((m = /^: ((?:[2-9TJQKA][SHDC],?)+)  (.*)$/.exec(linea)))
            return ": " + cartasLegibles(m[1]) + " · " + combo(m[2]);
        if ((m = /^: \+(\d+)  \((.*)\)$/.exec(linea)))
            return ": +" + m[1] + " · " + combo(m[2]);
        if ((m = /^: ciega (pequeña|grande) \((\d+)\)$/.exec(linea)))
            return tf(m[1] === "grande" ? "historial_ciega_grande" : "historial_ciega_pequena", [m[2]]);
        if ((m = /^── Mano (\d+) · Ciega (\d+)\/(\d+) ──$/.exec(linea)))
            return tf("historial_mano", [m[1], m[2], m[3]]);
        if ((m = /^── Bote principal \((\d+)\)$/.exec(linea)))
            return tf("historial_bote", [m[1]]);
        if ((m = /^── Side pot (\d+) \((\d+)\)$/.exec(linea)))
            return tf("historial_bote_secundario", [m[1], m[2]]);
        if ((m = /^☠ (.*) se ha quedado sin fichas$/.exec(linea)))
            return tf("historial_sin_fichas", [m[1].split(",").join(", ")]);
        return linea;
    }

    readonly property var textos: ({
        // ── Inicio ───────────────────────────────────────────────────────
        "app_subtitulo": {
            es: "MESA PRIVADA · TEXAS HOLD'EM",
            en: "PRIVATE TABLE · TEXAS HOLD'EM",
            de: "PRIVATER TISCH · TEXAS HOLD'EM"
        },
        "conexion_comprobando": {
            es: "Comprobando conexión…", en: "Checking connection…", de: "Verbindung wird geprüft…"
        },
        "conexion_conectado": {
            es: "Conectado al servidor", en: "Connected to the server", de: "Mit dem Server verbunden"
        },
        "conexion_sin_conexion": {
            es: "Sin conexión con el servidor", en: "No connection to the server",
            de: "Keine Verbindung zum Server"
        },
        "boton_iniciar_sesion": { es: "Iniciar sesión", en: "Log in", de: "Anmelden" },
        "boton_crear_cuenta": { es: "Crear cuenta", en: "Create account", de: "Konto erstellen" },
        "boton_entrar_invitado": {
            es: "Entrar como invitado", en: "Continue as guest", de: "Als Gast fortfahren"
        },
        "boton_jugar_sin_conexion": { es: "Jugar sin conexión", en: "Play offline", de: "Offline spielen" },
        "boton_jugar_como_invitado": {
            es: "Jugar como invitado", en: "Play as guest", de: "Als Gast spielen"
        },
        "boton_salir": { es: "Salir", en: "Quit", de: "Beenden" },
        "offline_como_usuario": {
            es: "Como {0} · sin Tréboles ni Elo", en: "As {0} · no Clovers or Elo",
            de: "Als {0} · keine Kleeblätter oder Elo"
        },
        "offline_sin_cuenta_cacheada": {
            es: "Inicia sesión al menos una vez con el servidor disponible para poder jugar sin conexión con tu cuenta.",
            en: "Log in at least once while the server is available to be able to play offline with your account.",
            de: "Melde dich mindestens einmal an, während der Server erreichbar ist, um offline mit deinem Konto spielen zu können."
        },

        // ── Login / Registro ────────────────────────────────────────────────
        "boton_entrar": { es: "Entrar", en: "Log in", de: "Anmelden" },
        "boton_entrando": { es: "Entrando…", en: "Logging in…", de: "Anmeldung läuft…" },
        // ── Rediseño royal (docs/plan-interfaz-royal.md) ─────────────────────
        "mesa_retirado": { es: "Retirado", en: "Folded", de: "Gepasst" },
        "mesa_eliminado": { es: "Sin fichas", en: "Out of chips", de: "Ohne Chips" },
        "mesa_te_toca": { es: "Te toca", en: "Your turn", de: "Du bist dran" },
        "mesa_juega": { es: "Juega {0}", en: "{0} to act", de: "{0} ist dran" },
        "mesa_tus_fichas": { es: "Tus fichas", en: "Your chips", de: "Deine Chips" },
        "mesa_bote": { es: "Bote {0}", en: "Pot {0}", de: "Pot {0}" },
        "mesa_mano_de": { es: "Mano {0} de {1}", en: "Hand {0} of {1}", de: "Hand {0} von {1}" },
        "mesa_mano": { es: "Mano {0}", en: "Hand {0}", de: "Hand {0}" },
        "mesa_se_guarda": { es: "Se guarda en {0} min", en: "Saves in {0} min", de: "Sichert in {0} Min." },
        "mesa_se_guarda_ya": { es: "Se guarda tras esta mano", en: "Saves after this hand", de: "Sichert nach dieser Hand" },
        "salas_actualizando": { es: "Estamos actualizando el servidor. Las mesas vuelven en unos minutos.", en: "We're updating the server. Tables will be back in a few minutes.", de: "Wir aktualisieren den Server. Die Tische sind in ein paar Minuten zurück." },
        "salas_mientras_bots": { es: "Jugar contra bots", en: "Play against bots", de: "Gegen Bots spielen" },
        "fin_por_reinicio": { es: "El servidor se está actualizando. En un par de minutos podréis seguir donde lo habéis dejado: la partida os espera en «Guardadas».", en: "The server is being updated. In a couple of minutes you can pick up where you left off: the game is waiting for you under “Saved”.", de: "Der Server wird aktualisiert. In ein paar Minuten könnt ihr weitermachen: Die Partie wartet unter „Gespeichert“." },
        "fin_por_reinicio_invitado": { es: "El servidor se está actualizando. Vuelve en un par de minutos.", en: "The server is being updated. Come back in a couple of minutes.", de: "Der Server wird aktualisiert. Komm in ein paar Minuten wieder." },
        "mesa_ciegas": { es: "Ciegas {0}/{1}", en: "Blinds {0}/{1}", de: "Blinds {0}/{1}" },
        "accion_igualar": { es: "Igualar {0}", en: "Call {0}", de: "Mitgehen {0}" },
        "accion_subir_a": { es: "Subir a {0}", en: "Raise to {0}", de: "Erhöhen auf {0}" },
        "accion_apostar": { es: "Apostar {0}", en: "Bet {0}", de: "Setzen {0}" },
        "accion_todo": { es: "Todo {0}", en: "All-in {0}", de: "All-in {0}" },
        "accion_confirmar_todo": { es: "¿Todo? Pulsa otra vez", en: "All-in? Tap again", de: "All-in? Nochmal" },
        "ficha_medio": { es: "½", en: "½", de: "½" },
        "ficha_tres_cuartos": { es: "¾", en: "¾", de: "¾" },
        "ficha_bote": { es: "Bote", en: "Pot", de: "Pot" },
        "ficha_todo": { es: "Todo", en: "All", de: "Alles" },
        "voz_medio": { es: "Media apuesta del bote", en: "Half the pot", de: "Halber Pot" },
        "voz_tres_cuartos": { es: "Tres cuartos del bote", en: "Three quarters of the pot", de: "Dreiviertel des Pots" },
        "voz_bote": { es: "El bote entero", en: "The whole pot", de: "Der ganze Pot" },
        "voz_todo": { es: "Todas tus fichas", en: "All your chips", de: "Alle deine Chips" },
        "previa_pasar_retirar": { es: "Pasar o retirarme", en: "Check or fold", de: "Schieben oder passen" },
        "previa_pasar": { es: "Pasar", en: "Check", de: "Schieben" },
        "previa_igualar": { es: "Igualar lo que sea", en: "Call any", de: "Alles mitgehen" },
        "fin_siguiente_mano": { es: "Siguiente mano", en: "Next hand", de: "Nächste Hand" },
        "fin_esperando": { es: "Esperando al resto", en: "Waiting for others", de: "Warten auf andere" },
        "fin_abandonar": { es: "Abandonar", en: "Leave", de: "Verlassen" },
        "fin_guardar": { es: "Guardar y salir", en: "Save and exit", de: "Speichern und raus" },
        "fin_ensenar": { es: "Enseñar cartas", en: "Show cards", de: "Karten zeigen" },
        "tab_jugada": { es: "Jugada", en: "Hand", de: "Blatt" },
        "jugada_tienes": { es: "Tienes", en: "You have", de: "Du hast" },
        "jugada_probable": { es: "Lo más probable", en: "Most likely", de: "Am wahrscheinlichsten" },
        "jugada_maxima": { es: "Lo máximo", en: "Best possible", de: "Maximum" },
        "jugada_igualar_cuesta": { es: "Igualar cuesta", en: "Calling costs", de: "Mitgehen kostet" },
        "jugada_para_ganar": { es: "{0} para ganar {1}", en: "{0} to win {1}", de: "{0} um {1} zu gewinnen" },
        "jugada_necesitas": { es: "Compensa si ganas", en: "Worth it if you win", de: "Lohnt sich bei" },
        "jugada_una_de": { es: "1 de cada {0} veces", en: "1 in {0} times", de: "1 von {0} Mal" },
        "menu_partida": { es: "Partida", en: "Game", de: "Spiel" },
        "menu_ayuda": { es: "Ranking de manos", en: "Hand rankings", de: "Blattwerte" },
        "menu_ocultar_cartas": { es: "Ocultar mis cartas", en: "Hide my cards", de: "Karten verdecken" },
        "menu_ver_cartas": { es: "Ver mis cartas", en: "Show my cards", de: "Karten zeigen" },
        "menu_ajustes": { es: "Ajustes", en: "Settings", de: "Einstellungen" },
        "panel_abrir": { es: "Historial y chat", en: "History and chat", de: "Verlauf und Chat" },
        "cerrar": { es: "Cerrar", en: "Close", de: "Schließen" },
        "chat_vacio": { es: "Todavía nadie ha escrito", en: "No messages yet", de: "Noch keine Nachrichten" },
        "portada_seguir": { es: "Seguir", en: "Resume", de: "Weiter" },
        "portada_seguir_detalle": { es: "{0} humanos y {1} bots", en: "{0} players and {1} bots", de: "{0} Spieler und {1} Bots" },
        "portada_bots": { es: "Con bots", en: "With bots", de: "Mit Bots" },
        "portada_bots_detalle": { es: "Tú solo, a tu ritmo", en: "On your own, at your pace", de: "Allein, in deinem Tempo" },
        "portada_salas": { es: "Salas", en: "Rooms", de: "Räume" },
        "portada_salas_ninguna": { es: "Ninguna abierta ahora", en: "None open right now", de: "Gerade keine offen" },
        "portada_salas_una": { es: "1 mesa con sitio", en: "1 table with seats", de: "1 Tisch mit Platz" },
        "portada_salas_varias": { es: "{0} mesas con sitio", en: "{0} tables with seats", de: "{0} Tische mit Platz" },
        "portada_tu_mesa": { es: "Tu mesa", en: "Your table", de: "Dein Tisch" },
        "portada_tu_mesa_detalle": { es: "Crea una e invita", en: "Create one and invite", de: "Erstellen und einladen" },
        "portada_retos": { es: "Retos", en: "Challenges", de: "Herausforderungen" },
        "portada_retos_detalle": { es: "Escalera, diario y racha", en: "Ladder, daily and streak", de: "Leiter, täglich, Serie" },
        "portada_ranking": { es: "Ranking", en: "Ranking", de: "Rangliste" },
        "portada_tienda": { es: "Tienda", en: "Shop", de: "Shop" },
        "portada_amigos": { es: "Amigos", en: "Friends", de: "Freunde" },
        "portada_logros": { es: "Logros", en: "Achievements", de: "Erfolge" },
        "portada_perfil": { es: "Tu perfil", en: "Your profile", de: "Dein Profil" },
        "portada_nivel": { es: "Nivel {0}", en: "Level {0}", de: "Stufe {0}" },
        "portada_invitado": { es: "Invitado", en: "Guest", de: "Gast" },
        "portada_crear_cuenta": { es: "Crea tu cuenta", en: "Create an account", de: "Konto erstellen" },
        "portada_amigos_linea": { es: "Amigos en línea", en: "Friends online", de: "Freunde online" },
        "portada_sin_amigos": { es: "Nadie por ahora", en: "Nobody right now", de: "Gerade niemand" },
        "portada_porque_cuenta": { es: "Con cuenta guardas nivel, Tréboles y amigos", en: "An account keeps your level, Clovers and friends", de: "Ein Konto speichert Stufe, Kleeblätter und Freunde" },
        "portada_amigo_jugando": { es: "En una mesa", en: "At a table", de: "An einem Tisch" },
        "portada_amigo_menu": { es: "En el menú", en: "In the menu", de: "Im Menü" },
        "portada_amigo_reto": { es: "En un reto", en: "In a challenge", de: "Herausforderung" },
        "portada_amigo_bots": { es: "Contra bots", en: "Against bots", de: "Gegen Bots" },
        "tirar_actualizando": { es: "Actualizando", en: "Refreshing", de: "Wird aktualisiert" },
        "tirar_suelta": { es: "Suelta para actualizar", en: "Release to refresh", de: "Loslassen zum Aktualisieren" },
        "tirar_desliza": { es: "Desliza para actualizar", en: "Pull to refresh", de: "Ziehen zum Aktualisieren" },
        "boton_volver_portada": { es: "Volver al inicio", en: "Back to home", de: "Zur Startseite" },
        "inicio_version_nueva": { es: "hay una nueva: v{0}", en: "new version: v{0}", de: "neue Version: v{0}" },
        "retos_hoy": { es: "El reto de hoy", en: "Today's challenge", de: "Heutige Herausforderung" },
        "retos_manana": { es: "Mañana: {0}", en: "Tomorrow: {0}", de: "Morgen: {0}" },
        "retos_hecho_manana": { es: "Hecho por hoy. Mañana: {0}", en: "Done for today. Tomorrow: {0}", de: "Für heute erledigt. Morgen: {0}" },
        "retos_repetir": { es: "Repetir", en: "Replay", de: "Nochmal" },
        "cuenta_foto": { es: "Cambiar foto", en: "Change photo", de: "Foto ändern" },
        "cuenta_datos": { es: "Nombre y acceso", en: "Name and login", de: "Name und Zugang" },
        "acceso_nombre": { es: "Nombre", en: "Name", de: "Name" },
        "acceso_codigo": { es: "Código", en: "Code", de: "Code" },
        "acceso_nota_nombre": { es: "Es como te ven los demás y con lo que inicias sesión.", en: "It's how others see you and what you log in with.", de: "So sehen dich die anderen, und damit meldest du dich an." },
        "acceso_nota_clave": { es: "Al cambiarla se cierra la sesión en tus otros dispositivos.", en: "Changing it logs you out on your other devices.", de: "Beim Ändern wirst du auf deinen anderen Geräten abgemeldet." },
        "acceso_nota_sin_codigo": { es: "Aún no tienes código de recuperación: es lo que te deja volver a entrar si olvidas la contraseña.", en: "You don't have a recovery code yet: it lets you back in if you forget your password.", de: "Du hast noch keinen Wiederherstellungscode: Damit kommst du wieder rein, wenn du dein Passwort vergisst." },
        "acceso_nota_codigo": { es: "Tienes uno del {0}. Si lo has perdido, crea otro: el anterior dejará de valer.", en: "You have one from {0}. If you lost it, create another: the old one will stop working.", de: "Du hast einen vom {0}. Falls verloren, erstelle einen neuen: Der alte gilt dann nicht mehr." },
        "acceso_nombre_hecho": { es: "Nombre cambiado.", en: "Name changed.", de: "Name geändert." },
        "acceso_clave_hecho": { es: "Contraseña cambiada.", en: "Password changed.", de: "Passwort geändert." },
        "boton_crear_codigo": { es: "Crear código", en: "Create code", de: "Code erstellen" },
        "boton_crear_otro_codigo": { es: "Crear otro código", en: "Create another code", de: "Neuen Code erstellen" },
        "codigo_recuperacion": { es: "Código de recuperación", en: "Recovery code", de: "Wiederherstellungscode" },
        "titulo_codigo": { es: "Tu código de recuperación", en: "Your recovery code", de: "Dein Wiederherstellungscode" },
        "codigo_explicacion": { es: "Con él vuelves a entrar si olvidas la contraseña. Guárdalo fuera del juego: no se vuelve a enseñar.", en: "It lets you back in if you forget your password. Keep it outside the game: it won't be shown again.", de: "Damit kommst du wieder rein, wenn du dein Passwort vergisst. Bewahre ihn außerhalb des Spiels auf: Er wird nicht noch einmal angezeigt." },
        "boton_codigo_guardado": { es: "Ya lo he guardado", en: "I've saved it", de: "Ich habe ihn gespeichert" },
        "boton_guardar_imagen": { es: "Guardar imagen", en: "Save image", de: "Bild speichern" },
        "texto_imagen_guardada": { es: "Guardada", en: "Saved", de: "Gespeichert" },
        "error_guardar_imagen": { es: "No se ha podido guardar: haz una captura.", en: "Couldn't save it: take a screenshot.", de: "Speichern nicht möglich: Mach einen Screenshot." },
        "titulo_recuperar": { es: "Recuperar tu cuenta", en: "Recover your account", de: "Konto wiederherstellen" },
        "recuperar_ayuda": { es: "El código es el que guardaste al crear la cuenta. Si no lo tienes, pide uno a quien lleva el servidor.", en: "Use the code you saved when you created the account. If you don't have it, ask whoever runs the server for one.", de: "Den Code hast du beim Erstellen des Kontos bekommen. Verloren? Frag den Serverbetreiber." },
        "boton_recuperar": { es: "Cambiar contraseña y entrar", en: "Change password and log in", de: "Passwort ändern und anmelden" },
        "enlace_olvide_clave": { es: "Olvidé la contraseña", en: "Forgot password", de: "Passwort vergessen" },
        "enlace_volver_a_entrar": { es: "Volver a iniciar sesión", en: "Back to log in", de: "Zurück zur Anmeldung" },
        "error_falta_codigo": { es: "Escribe tu código de recuperación.", en: "Enter your recovery code.", de: "Gib deinen Wiederherstellungscode ein." },
        "error_falta_password_nueva": { es: "Escribe la contraseña nueva.", en: "Enter the new password.", de: "Gib das neue Passwort ein." },
        "error_recuperar_incorrecto": { es: "El usuario o el código no coinciden. Tras varios fallos, espera un minuto.", en: "The username or code is incorrect. After several failed tries, wait a minute.", de: "Benutzername oder Code ist falsch. Warte nach mehreren Fehlversuchen eine Minute." },
        "admin_jugador": { es: "Un jugador", en: "A player", de: "Ein Spieler" },
        "admin_servidor": { es: "Servidor", en: "Server", de: "Server" },
        "admin_dar_codigo": { es: "Darle un código para entrar", en: "Give a login code", de: "Zugangscode geben" },
        "admin_codigo_dado": { es: "Pásaselo a {0}: vale una sola vez y caduca en 24 horas.", en: "Pass it on to {0}: it works once and expires in 24 hours.", de: "Gib ihn an {0} weiter: Er gilt einmal und läuft nach 24 Stunden ab." },
        "admin_falta_usuario": { es: "Escribe el nombre del jugador.", en: "Enter the player's name.", de: "Gib den Spielernamen ein." },
        "cuenta_numeros": { es: "Tus números", en: "Your numbers", de: "Deine Zahlen" },
        "cuenta_marcos": { es: "Marcos", en: "Frames", de: "Rahmen" },
        "cuenta_una_victoria": { es: "1 victoria", en: "1 win", de: "1 Sieg" },
        "cuenta_victorias": { es: "{0} victorias", en: "{0} wins", de: "{0} Siege" },
        "cuenta_faltan_victorias": { es: "Te faltan {0} victorias para el marco: {1}", en: "{0} more wins for the next frame: {1}", de: "Noch {0} Siege bis zum Rahmen: {1}" },
        "cuenta_racha_mejor": { es: "Racha (mejor: {0})", en: "Streak (best: {0})", de: "Serie (beste: {0})" },
        "cuenta_reclamar_xp": { es: "+{0} XP", en: "+{0} XP", de: "+{0} XP" },
        "ranking_victorias": { es: "Victorias", en: "Wins", de: "Siege" },
        "ranking_ratio": { es: "Ratio", en: "Ratio", de: "Quote" },
        "ranking_de_partidas": { es: "{0} de {1} partidas", en: "{0} of {1} games", de: "{0} von {1} Partien" },
        "podio_libre": { es: "Libre", en: "Open", de: "Frei" },
        "ranking_solo_podio": { es: "De momento solo hay podio. Juega una partida oficial para entrar.", en: "Only the podium so far. Play a ranked game to get in.", de: "Bisher nur das Podium. Spiel eine gewertete Partie, um dabei zu sein." },
        "amigos_anadir": { es: "Añadir", en: "Add", de: "Hinzufügen" },
        "ya_amigos": { es: "Ya sois amigos", en: "Already friends", de: "Schon befreundet" },
        "amigos_ninguno": { es: "Aún no tienes amigos aquí. Búscalos por su nombre o añade a gente de tus últimas mesas.", en: "No friends here yet. Look them up by name or add someone you just played with.", de: "Noch keine Freunde hier. Such sie per Name oder füg jemanden vom letzten Tisch hinzu." },
        "amigos_encontrados": { es: "Encontrados", en: "Found", de: "Gefunden" },
        "amigos_recientes": { es: "Con quienes has jugado", en: "People you've played with", de: "Mit denen du gespielt hast" },
        "amigos_no_encontrado": { es: "No hay nadie con ese nombre.", en: "Nobody by that name.", de: "Niemand mit diesem Namen." },
        "amigos_sin_recientes": { es: "Escribe un nombre arriba. Aquí saldrá también la gente de tus últimas mesas.", en: "Type a name above. People from your last tables will show up here too.", de: "Gib oben einen Namen ein. Hier erscheinen auch die Leute von deinen letzten Tischen." },
        "ajustes_titulo": { es: "Ajustes", en: "Settings", de: "Einstellungen" },
        "ajustes_tema": { es: "Color", en: "Color", de: "Farbe" },
        "ajustes_mesa": { es: "En la mesa", en: "At the table", de: "Am Tisch" },
        "ajustes_esta_mesa": { es: "Esta mesa", en: "This table", de: "Dieser Tisch" },
        "ajustes_animaciones": { es: "Animaciones", en: "Animations", de: "Animationen" },
        "animaciones_ninguna": { es: "Ninguna", en: "None", de: "Keine" },
        "ajustes_version": { es: "Versión", en: "Version", de: "Version" },
        "sonidos_titulo": { es: "Sonidos", en: "Sounds", de: "Töne" },
        "chuleta_titulo": { es: "Qué mano gana a cuál", en: "Which hand beats which", de: "Welche Hand gewinnt" },
        "sala_hay_sitio": { es: "Hay {0} de {1} sentados. Queda sitio.", en: "{0} of {1} seated. There's room.", de: "{0} von {1} sitzen schon. Es ist noch Platz." },
        "sala_completa": { es: "Mesa completa: {0} de {1}. Puedes mirar la partida.", en: "Table full: {0} of {1}. You can watch the game.", de: "Tisch voll: {0} von {1}. Du kannst zuschauen." },
        "reconexion_quedan": { es: "Te guardamos el sitio {0} s más.", en: "We'll hold your seat for {0} s more.", de: "Wir halten deinen Platz noch {0} s frei." },
        "lobby_codigo": { es: "Código {0}", en: "Code {0}", de: "Code {0}" },
        "lobby_sentados": { es: "{0} de {1} en la mesa", en: "{0} of {1} at the table", de: "{0} von {1} am Tisch" },
        "lobby_pista_anfitrion": { es: "Empieza sola al llenarse, o cuando tú quieras.", en: "It starts when full, or whenever you like.", de: "Startet, wenn alle da sind, oder wann du willst." },
        "lobby_pista": { es: "Empieza cuando se llene o cuando quiera el anfitrión.", en: "It starts when full or when the host says so.", de: "Startet, wenn alle da sind oder der Gastgeber beginnt." },
        "lobby_preparando": { es: "Preparando la mesa", en: "Setting up the table", de: "Der Tisch wird vorbereitet" },
        "lobby_libre": { es: "Libre", en: "Free", de: "Frei" },
        "fin_gana": { es: "Gana la partida", en: "Wins the game", de: "Gewinnt die Partie" },
        "fin_has_ganado": { es: "¡Has ganado!", en: "You won!", de: "Gewonnen!" },
        "fin_manos": { es: "{0} manos jugadas", en: "{0} hands played", de: "{0} Hände gespielt" },
        "fin_hasta_el_final": { es: "Hasta el final", en: "To the end", de: "Bis zum Schluss" },
        "fin_fuera_en": { es: "Fuera en la mano {0}", en: "Out on hand {0}", de: "Raus in Hand {0}" },
        "fin_mejor_mano": { es: "Mejor mano: {0}, de {1}", en: "Best hand: {0}, by {1}", de: "Beste Hand: {0}, von {1}" },
        "cuenta_numeros_suyos": { es: "Sus números", en: "Their numbers", de: "Zahlen" },
        "perfil_logros": { es: "{0} de {1} logros", en: "{0} of {1} achievements", de: "{0} von {1} Erfolgen" },
        "boton_funcionalidades_admin": {
            es: "Funcionalidades Admin", en: "Admin tools", de: "Admin-Funktionen"
        },
        "titulo_funcionalidades_admin": {
            es: "Funcionalidades Admin", en: "Admin tools", de: "Admin-Funktionen"
        },
        "ayuda_codigos_marco": {
            es: "Marcos: marco_hierro, marco_bronce, marco_plata, marco_oro, marco_platino.",
            en: "Frames: marco_hierro, marco_bronce, marco_plata, marco_oro, marco_platino.",
            de: "Rahmen: marco_hierro, marco_bronce, marco_plata, marco_oro, marco_platino."
        },
        "boton_eliminar_cuentas_prueba": {
            es: "Eliminar cuentas de prueba (admin)", en: "Delete test accounts (admin)",
            de: "Testkonten löschen (Admin)"
        },
        "texto_eliminando_cuentas_prueba": {
            es: "Eliminando...", en: "Deleting...", de: "Lösche..."
        },
        "texto_pantalla_completa": {
            es: "Pantalla completa ({0})", en: "Full screen ({0})", de: "Vollbild ({0})"
        },
        "error_marco_codigo_invalido": {
            es: "Ese marco no existe (usa hierro, bronce, plata, oro o platino).",
            en: "That frame doesn't exist (use hierro, bronce, plata, oro or platino).",
            de: "Diesen Rahmen gibt es nicht (nutze hierro, bronce, plata, oro oder platino)."
        },
        "error_admin_no_habia_cuentas_prueba": {
            es: "No había ninguna cuenta de prueba que eliminar.",
            en: "There were no test accounts to delete.",
            de: "Es gab keine Testkonten zum Löschen."
        },
        "boton_pantalla_completa": { es: "Pantalla completa", en: "Full screen", de: "Vollbild" },
        "ajustes_ventana": { es: "Ventana", en: "Window", de: "Fenster" },
        "atajos_mesa": { es: "Teclas: F retirarse, C igualar o pasar, R subir, 1 a 4 las fichas, Espacio siguiente mano.", en: "Keys: F fold, C call or check, R raise, 1 to 4 the chips, Space next hand.", de: "Tasten: F passen, C mitgehen oder schieben, R erhöhen, 1 bis 4 die Chips, Leertaste nächste Hand." },
        "portada_racha": { es: "Día {0} seguido", en: "Day {0} in a row", de: "Tag {0} in Folge" },
        "portada_recoger": { es: "Recoger {0}", en: "Collect {0}", de: "Abholen {0}" },
        "portada_recogido": { es: "Vuelve mañana", en: "Come back tomorrow", de: "Bis morgen" },
        "portada_reto_hoy": { es: "Reto de hoy: {0}", en: "Today's challenge: {0}", de: "Heute: {0}" },
        "portada_jugar": { es: "Jugar", en: "Play", de: "Spielen" },
        "portada_reclamar": { es: "Reclamar", en: "Claim", de: "Abholen" },
        "salas_elige": { es: "Elige mesa", en: "Pick a table", de: "Tisch wählen" },
        "salas_llena": { es: "Llena", en: "Full", de: "Voll" },
        "salas_queda_uno": { es: "Queda 1 sitio", en: "1 seat left", de: "1 Platz frei" },
        "salas_quedan": { es: "Quedan {0} sitios", en: "{0} seats left", de: "{0} Plätze frei" },
        "salas_crear": { es: "Crear mesa", en: "Create table", de: "Tisch erstellen" },
        "salas_codigo": { es: "Tengo un código", en: "I have a code", de: "Ich habe einen Code" },
        "salas_guardadas": { es: "Guardadas", en: "Saved", de: "Gespeichert" },
        "tienda_lo_mio": { es: "En propiedad", en: "Owned", de: "Im Besitz" },
        "tienda_logro": { es: "Logro", en: "Achievement", de: "Erfolg" },
        "tienda_sin_resultados": { es: "Nada con ese nombre", en: "Nothing by that name", de: "Nichts unter diesem Namen" },
        "tienda_otra_carta": { es: "Cambiar carta", en: "Change card", de: "Karte wechseln" },
        "tienda_elegir_carta": { es: "Elegir carta", en: "Choose card", de: "Karte wählen" },
        "tienda_puesto": { es: "Equipado", en: "Equipped", de: "Ausgerüstet" },
        "tienda_tuyo": { es: "Obtenido", en: "Owned", de: "Vorhanden" },
        "tienda_ponerlo": { es: "Equipar", en: "Equip", de: "Ausrüsten" },
        "tienda_quitarlo": { es: "Desequipar", en: "Unequip", de: "Ablegen" },
        "tienda_comprar_por": { es: "Comprar por {0}", en: "Buy for {0}", de: "Kaufen für {0}" },
        "tienda_desde_nivel": { es: "Se desbloquea en el nivel {0}", en: "Unlocks at level {0}", de: "Ab Stufe {0}" },
        "tienda_te_faltan": { es: "Te faltan {0} Tréboles", en: "You need {0} more Clovers", de: "Dir fehlen {0} Kleeblätter" },
        "tienda_ya_tuyo": { es: "Ya lo tienes", en: "You already own it", de: "Bereits in deinem Besitz" },
        "tienda_asi_mesa": { es: "Así se verá en tu mesa", en: "How it looks on your table", de: "So sieht dein Tisch aus" },
        "tienda_asi_tu": { es: "Así te verán los demás", en: "How others will see you", de: "So sehen dich andere" },

        "boton_volver": { es: "Volver", en: "Back", de: "Zurück" },
        "placeholder_usuario": { es: "Usuario", en: "Username", de: "Benutzername" },
        "placeholder_usuario_min3": {
            es: "Usuario (mín. 3 caracteres)", en: "Username (min. 3 characters)",
            de: "Benutzername (mind. 3 Zeichen)"
        },
        "placeholder_password": { es: "Contraseña", en: "Password", de: "Passwort" },
        "placeholder_password_min8": {
            es: "Contraseña (8+ caracteres)", en: "Password (8+ characters)", de: "Passwort (8+ Zeichen)"
        },
        "placeholder_password_repetir": {
            es: "Repite la contraseña", en: "Repeat the password", de: "Passwort wiederholen"
        },
        "enlace_iniciar_sesion": {
            es: "¿Ya tienes cuenta? Iniciar sesión", en: "Already have an account? Log in",
            de: "Schon ein Konto? Anmelden"
        },
        "error_falta_usuario": {
            es: "Escribe tu nombre de usuario.", en: "Enter your username.",
            de: "Gib deinen Benutzernamen ein."
        },
        "error_falta_password": {
            es: "Escribe tu contraseña.", en: "Enter your password.", de: "Gib dein Passwort ein."
        },
        "error_usuario_corto": {
            es: "El nombre de usuario debe tener al menos 3 caracteres.",
            en: "The username must be at least 3 characters long.",
            de: "Der Benutzername muss mindestens 3 Zeichen lang sein."
        },
        "error_password_corta": {
            es: "La contraseña debe tener al menos 8 caracteres.",
            en: "The password must be at least 8 characters long.",
            de: "Das Passwort muss mindestens 8 Zeichen lang sein."
        },
        "error_passwords_no_coinciden": {
            es: "Las contraseñas no coinciden.", en: "The passwords don't match.",
            de: "Die Passwörter stimmen nicht überein."
        },
        // ── Riel de navegación (RielNavegacion.qml) ─────────────────────────
        "riel_salas": { es: "SALAS", en: "ROOMS", de: "RÄUME" },
        "riel_ranking": { es: "RANKING", en: "RANKING", de: "RANGLISTE" },
        "riel_torneos": { es: "RETOS", en: "CHALLENGES", de: "HERAUSFORDERUNGEN" },
        "riel_social": { es: "SOCIAL", en: "SOCIAL", de: "SOZIAL" },
        "riel_tienda": { es: "TIENDA", en: "SHOP", de: "SHOP" },
        "riel_cuenta": { es: "CUENTA", en: "ACCOUNT", de: "KONTO" },

        // ── Pantalla Salas ───────────────────────────────────────────────────
        "titulo_partida_local": { es: "Partida local", en: "Local game", de: "Lokales Spiel" },
        "titulo_salas_disponibles": {
            es: "Salas disponibles", en: "Available rooms", de: "Verfügbare Räume"
        },
        "titulo_partidas_guardadas": {
            es: "Partidas guardadas", en: "Saved games", de: "Gespeicherte Partien"
        },
        "placeholder_codigo_sala": {
            es: "Código de sala privada", en: "Private room code", de: "Code für privaten Raum"
        },
        "boton_unirse_codigo": { es: "Unirse por código", en: "Join by code", de: "Mit Code beitreten" },
        "tab_salas": { es: "Salas", en: "Rooms", de: "Räume" },
        "boton_partida_local": {
            es: "Nueva partida local", en: "New local game", de: "Neues lokales Spiel"
        },
        "boton_crear_sala": { es: "Crear sala nueva", en: "Create new room", de: "Neuen Raum erstellen" },
        "vacio_sin_salas": {
            es: "No hay salas públicas disponibles ahora mismo.",
            en: "There are no public rooms available right now.",
            de: "Gerade sind keine öffentlichen Räume verfügbar."
        },
        "vacio_sin_guardadas": {
            es: "No hay partidas guardadas en el servidor.",
            en: "There are no saved games on the server.",
            de: "Es gibt keine gespeicherten Partien auf dem Server."
        },
        "boton_unirse": { es: "Unirse", en: "Join", de: "Beitreten" },
        "guardada_detalle": {
            es: "{0} · {1} humano(s), {2} bot(s)", en: "{0} · {1} human(s), {2} bot(s)",
            de: "{0} · {1} Mensch(en), {2} Bot(s)"
        },
        "boton_reanudar": { es: "Reanudar", en: "Resume", de: "Fortsetzen" },
        "boton_confirmar_borrado": { es: "¿Seguro?", en: "Sure?", de: "Sicher?" },
        // Solo usados en qml-mobile/ (escritorio usa "tab_salas" a secas y
        // el emoji "🗑" en vez de texto), pero viven en la tabla común de
        // todas formas -- mismo criterio que el resto de la tabla.
        "tab_salas_publicas": { es: "Salas públicas", en: "Public rooms", de: "Öffentliche Räume" },
        "tab_sala_privada": { es: "Sala privada", en: "Private room", de: "Privater Raum" },
        // Versión abreviada de boton_partida_local/boton_crear_sala -- solo
        // qml-mobile/, ver el comentario junto al botón en Main.qml
        // (rediseño 2026-08-28: "Crear sala nueva" se comía la barra en
        // landscape compacto).
        "boton_partida_local_corto": { es: "+ Partida", en: "+ Game", de: "+ Spiel" },
        "boton_crear_sala_corto": { es: "+ Sala", en: "+ Room", de: "+ Raum" },

        // ── Pantalla Ranking ─────────────────────────────────────────────────
        "titulo_ranking_global": { es: "Ranking global", en: "Global ranking", de: "Globale Rangliste" },
        // Solo escritorio -- móvil quitó este aviso el 2026-09-02 (ver el
        // comentario junto a cabeceraRankingMovil) para ganar altura.
        "ranking_subtitulo": {
            es: "Cuentas con al menos 5 partidas jugadas · ordenado por {0}",
            en: "Accounts with at least 5 games played · sorted by {0}",
            de: "Konten mit mindestens 5 gespielten Partien · sortiert nach {0}"
        },
        "orden_victorias": { es: "victorias", en: "wins", de: "Siege" },
        "orden_ratio": { es: "ratio", en: "ratio", de: "Quote" },
        "orden_elo": { es: "Temporada", en: "Season", de: "Saison" },
        "popup_ranking_titulo": {
            es: "¿Cuándo cuenta una partida?", en: "When does a game count?",
            de: "Wann zählt eine Partie?"
        },
        "popup_ranking_texto1": {
            es: "Para las estadísticas personales (manos y partidas jugadas/ganadas, racha, mayor bote) hacen falta al menos 2 cuentas reales en la mesa y al menos 5 manos jugadas. Jugar en solitario contra bots no cuenta nunca, sea cual sea la duración.",
            en: "For personal statistics (hands and games played/won, streak, biggest pot) you need at least 2 real accounts at the table and at least 5 hands played. Playing solo against bots never counts, no matter how long.",
            de: "Für persönliche Statistiken (gespielte/gewonnene Hände und Partien, Serie, größter Pot) sind mindestens 2 echte Konten am Tisch und mindestens 5 gespielte Hände nötig. Alleine gegen Bots spielen zählt nie, egal wie lange."
        },
        "popup_ranking_texto2": {
            es: "Las combinaciones mostradas en un showdown (mejor mano, contador por tipo) sí cuentan siempre, sin ese requisito.",
            en: "Hands shown at a showdown (best hand, counter by type) always count, without that requirement.",
            de: "Beim Showdown gezeigte Kombinationen (beste Hand, Zähler nach Typ) zählen immer, ohne diese Voraussetzung."
        },
        "popup_ranking_texto3": {
            es: "Para aparecer en este ranking hace falta además al menos 5 partidas jugadas de las que sí cuentan.",
            en: "To appear in this ranking you also need at least 5 played games that count.",
            de: "Um in dieser Rangliste zu erscheinen, sind außerdem mindestens 5 zählende gespielte Partien nötig."
        },
        "popup_ranking_texto4": {
            es: "\"Victorias\" y \"Ratio\" son de siempre y no se reinician. La pestaña Temporada va por puntos: todos empiezan cada temporada con 1.000 y suben o bajan según a quién superas en cada partida oficial. En \"Cómo se gana\" está todo explicado.",
            en: "\"Wins\" and \"Ratio\" are all-time and never reset. The Season tab goes by points: everyone starts each season with 1,000 and moves up or down depending on who you finish ahead of in each ranked game. \"How to win\" explains it all.",
            de: "\"Siege\" und \"Quote\" gelten für immer und werden nie zurückgesetzt. Der Reiter Saison geht nach Punkten: Alle beginnen jede Saison mit 1.000 und steigen oder fallen, je nachdem, wen sie in jeder gewerteten Partie hinter sich lassen. Unter \"So gewinnst du\" steht alles erklärt."
        },
        "tab_mas_victorias": { es: "Más victorias", en: "Most wins", de: "Meiste Siege" },
        "tab_mejor_ratio": { es: "Mejor ratio", en: "Best ratio", de: "Beste Quote" },
        "vacio_ranking": {
            es: "Todavía no hay cuentas con partidas suficientes para aparecer en el ranking.",
            en: "There are no accounts yet with enough games to appear in the ranking.",
            de: "Es gibt noch keine Konten mit genug Partien, um in der Rangliste zu erscheinen."
        },
        "header_jugador": { es: "JUGADOR", en: "PLAYER", de: "SPIELER" },
        "header_elo": { es: "ELO", en: "ELO", de: "ELO" },
        "header_ganadas": { es: "GANADAS", en: "WINS", de: "SIEGE" },
        "header_partidas": { es: "PARTIDAS", en: "GAMES", de: "PARTIEN" },
        "header_ratio": { es: "RATIO", en: "RATIO", de: "QUOTE" },
        "podio_stat_elo": { es: "{0} puntos", en: "{0} points", de: "{0} Punkte" },
        "podio_stat_ratio": {
            es: "{0}% de ratio", en: "{0}% ratio", de: "{0}% Quote"
        },
        "podio_stat_victorias": { es: "{0} victorias", en: "{0} wins", de: "{0} Siege" },
        "sufijo_tu": { es: " (tú)", en: " (you)", de: " (du)" },

        // ── Pantalla Torneos (placeholder + escalera Solitario) ─────────────
        "titulo_torneos": { es: "Retos", en: "Challenges", de: "Herausforderungen" },
        "torneos_proximamente_descripcion": {
            es: "Organiza partidas por eliminatorias para un grupo fijo de jugadores -- como crear una sala, pero con llave de torneo.",
            en: "Organize elimination games for a fixed group of players -- like creating a room, but with a tournament bracket.",
            de: "Organisiere K.-o.-Partien für eine feste Gruppe von Spielern -- wie das Erstellen eines Raums, aber mit einem Turnierbaum."
        },
        "titulo_torneos_solitario": {
            es: "Torneos Solitario", en: "Solo Challenges", de: "Solo-Herausforderungen"
        },
        "torneos_solitario_subtitulo": {
            es: "Una escalera de 5 retos contra bots, cada uno más difícil que el anterior. Jugar no necesita conexión -- reclamar la recompensa, sí.",
            en: "A ladder of 5 challenges against bots, each harder than the last. Playing needs no connection -- claiming the reward does.",
            de: "Eine Leiter aus 5 Herausforderungen gegen Bots, jede schwerer als die vorherige. Spielen braucht keine Verbindung -- die Belohnung einlösen schon."
        },
        // Insignia + aviso de "todavía en obras" -- pedido explícito del
        // usuario (2026-09-15): dejar claro que esta sección concreta puede
        // cambiar bastante antes de llegar a la 1.0, para poder activarla
        // en el repo público (POKER_TORNEOS) sin prometer más de lo que hay.
        "etiqueta_experimental": { es: "Experimental", en: "Experimental", de: "Experimentell" },
        "torneos_solitario_aviso_experimental": {
            es: "Sección experimental: los retos, recompensas y reglas de esta escalera pueden cambiar bastante antes de la versión final.",
            en: "Experimental section: this ladder's challenges, rewards and rules may change a lot before the final version.",
            de: "Experimenteller Bereich: Herausforderungen, Belohnungen und Regeln dieser Leiter können sich vor der finalen Version noch stark ändern."
        },
        // Solo sale en un build SIN hilos (hoy: el kit wasm_singlethread, que ya no
        // es el de producción -- ver docs/plan-cliente-web.md). El motor local corre
        // en un std::thread, así que sin hilos los retos no se pueden JUGAR; reclamar
        // sí, que eso va contra el servidor. Lo gobierna `soportaLocal`.
        "retos_solo_en_la_app": {
            es: "En la versión web no se pueden jugar los retos: necesitan el motor local. Sí puedes reclamar aquí lo que tengas pendiente, o jugarlos en la aplicación.",
            en: "Challenges can't be played in the web version: they need the local engine. You can still claim what you have pending here, or play them in the app.",
            de: "In der Web-Version lassen sich die Herausforderungen nicht spielen: Sie brauchen die lokale Engine. Ausstehende Belohnungen kannst du hier trotzdem einlösen, oder sie in der App spielen."
        },
        "marca_completado": { es: "✓ Completado", en: "✓ Completed", de: "✓ Abgeschlossen" },
        // Reward row del rediseño de tarjetas (2026-09-16, "menos texto,
        // que se entienda visualmente") -- sustituye a la vieja
        // "reto_recompensa" (una frase completa por tarjeta). Ahora es
        // "Recompensas:" + icono+número de Tréboles/XP + el sufijo del
        // título (el único que SÍ va escrito, pedido explícito del
        // usuario -- los demás son icono, no texto).
        "etiqueta_recompensas_reto": { es: "Recompensas:", en: "Rewards:", de: "Belohnungen:" },
        "sufijo_mas_titulo": { es: "+ título", en: "+ title", de: "+ Titel" },
        // Pedido explícito 2026-09-16: nada de icono para XP (un rayo
        // recuerda a "energía", no a experiencia) -- las letras tal
        // cual, en Torneos y en cualquier sitio que use XP a partir de
        // ahora.
        "etiqueta_xp_valor": { es: "{0} XP", en: "{0} XP", de: "{0} XP" },
        "etiqueta_mas_decoracion": { es: "+ {0}", en: "+ {0}", de: "+ {0}" },
        "boton_reclamar_recompensa": {
            es: "Reclamar recompensa", en: "Claim reward", de: "Belohnung einlösen"
        },
        "boton_reclamar_necesita_conexion": {
            es: "Necesitas conexión para reclamar", en: "You need a connection to claim",
            de: "Du brauchst eine Verbindung zum Einlösen"
        },
        "boton_jugar": { es: "Jugar", en: "Play", de: "Spielen" },
        "enlace_jugar_de_nuevo": { es: "Jugar de nuevo", en: "Play again", de: "Nochmal spielen" },
        "boton_continuar_reto": { es: "Continuar", en: "Continue", de: "Fortsetzen" },
        "boton_reclamar_logro": { es: "Reclamar", en: "Claim", de: "Abholen" },
        "etiqueta_logro_por_reclamar": { es: "¡Conseguido! Reclama tu recompensa (+%1 XP)", en: "Achieved! Claim your reward (+%1 XP)", de: "Geschafft! Hol dir deine Belohnung (+%1 XP)" },
        "error_logro_no_disponible": { es: "Este logro ya no se puede reclamar.", en: "This achievement can no longer be claimed.", de: "Diese Errungenschaft kann nicht mehr abgeholt werden." },
        "error_logro_no_existe": { es: "Logro desconocido.", en: "Unknown achievement.", de: "Unbekannte Errungenschaft." },
        "enlace_empezar_de_nuevo": { es: "Empezar de nuevo", en: "Start over", de: "Neu beginnen" },
        "reto_solitario_1_nombre": {
            es: "Reto 1 · Primeros pasos", en: "Challenge 1 · First steps",
            de: "Herausforderung 1 · Erste Schritte"
        },
        "reto_solitario_1_descripcion": {
            es: "2 bots, dificultad fácil, hasta que alguien se quede con todas las fichas.",
            en: "2 bots, easy difficulty, until someone takes all the chips.",
            de: "2 Bots, leichter Schwierigkeitsgrad, bis jemand alle Chips hat."
        },
        "reto_solitario_2_nombre": {
            es: "Reto 2 · Mesa concurrida", en: "Challenge 2 · Crowded table",
            de: "Herausforderung 2 · Voller Tisch"
        },
        "reto_solitario_2_descripcion": {
            es: "5 bots, dificultad fácil, hasta que alguien se quede con todas las fichas.",
            en: "5 bots, easy difficulty, until someone takes all the chips.",
            de: "5 Bots, leichter Schwierigkeitsgrad, bis jemand alle Chips hat."
        },
        "reto_solitario_3_nombre": {
            es: "Reto 3 · Cara a cara", en: "Challenge 3 · Face to face",
            de: "Herausforderung 3 · Von Angesicht zu Angesicht"
        },
        "reto_solitario_3_descripcion": {
            es: "1 solo bot, dificultad experta -- mano a mano, sin nadie más en la mesa.",
            en: "Just 1 bot, expert difficulty -- heads-up, no one else at the table.",
            de: "Nur 1 Bot, Experten-Schwierigkeitsgrad -- eins gegen eins, sonst niemand am Tisch."
        },
        "reto_solitario_4_nombre": {
            es: "Reto 4 · Contrarreloj", en: "Challenge 4 · Against the clock",
            de: "Herausforderung 4 · Gegen die Uhr"
        },
        "reto_solitario_4_descripcion": {
            es: "3 bots, dificultad normal, solo 12 manos -- gana quien más fichas tenga al final.",
            en: "3 bots, normal difficulty, only 12 hands -- whoever has the most chips at the end wins.",
            de: "3 Bots, normaler Schwierigkeitsgrad, nur 12 Hände -- wer am Ende die meisten Chips hat, gewinnt."
        },
        "reto_solitario_5_nombre": {
            es: "Reto 5 · La gran mesa", en: "Challenge 5 · The big table",
            de: "Herausforderung 5 · Der große Tisch"
        },
        "reto_solitario_5_descripcion": {
            es: "5 bots, dificultad experta -- el peldaño final de la escalera.",
            en: "5 bots, expert difficulty -- the final rung of the ladder.",
            de: "5 Bots, Experten-Schwierigkeitsgrad -- die letzte Sprosse der Leiter."
        },

        // ── Retos > Diario y Racha (docs/plan-retos-diario-racha.md, 2026-09-22) ──────
        "tab_retos_escalera": { es: "Escalera", en: "Ladder", de: "Leiter" },
        "tab_retos_diario": { es: "Diario", en: "Daily", de: "Täglich" },
        "tab_retos_racha": { es: "Racha", en: "Streak", de: "Serie" },
        "reto_diario_subtitulo": {
            es: "Cada día toca uno distinto del pool -- gánalo y reclama antes de que acabe el día.",
            en: "A different one from the pool comes up each day -- win it and claim before the day ends.",
            de: "Jeden Tag kommt eine andere Herausforderung aus dem Pool dran -- gewinne sie und hol dir die Belohnung, bevor der Tag endet."
        },
        "etiqueta_reto_de_hoy": { es: "De hoy", en: "Today's", de: "Heute" },
        "reto_diario_mesa_rapida_nombre": { es: "Mesa rápida", en: "Quick table", de: "Schneller Tisch" },
        "reto_diario_mesa_rapida_descripcion": {
            es: "2 bots, dificultad fácil, 10 manos.",
            en: "2 bots, easy difficulty, 10 hands.",
            de: "2 Bots, leichter Schwierigkeitsgrad, 10 Hände."
        },
        "reto_diario_cara_a_cara_nombre": { es: "Cara a cara", en: "Face to face", de: "Von Angesicht zu Angesicht" },
        "reto_diario_cara_a_cara_descripcion": {
            es: "1 solo bot, dificultad normal, 10 manos.",
            en: "Just 1 bot, normal difficulty, 10 hands.",
            de: "Nur 1 Bot, normaler Schwierigkeitsgrad, 10 Hände."
        },
        "reto_diario_duelo_nombre": { es: "Duelo", en: "Duel", de: "Duell" },
        "reto_diario_duelo_descripcion": {
            es: "1 solo bot, dificultad experta -- mano a mano hasta que alguien se quede con todas las fichas.",
            en: "Just 1 bot, expert difficulty -- heads-up until someone takes all the chips.",
            de: "Nur 1 Bot, Experten-Schwierigkeitsgrad -- eins gegen eins, bis jemand alle Chips hat."
        },
        "reto_diario_mesa_llena_nombre": { es: "Mesa llena", en: "Full table", de: "Voller Tisch" },
        "reto_diario_mesa_llena_descripcion": {
            es: "5 bots, dificultad fácil, 12 manos.",
            en: "5 bots, easy difficulty, 12 hands.",
            de: "5 Bots, leichter Schwierigkeitsgrad, 12 Hände."
        },
        "reto_diario_gran_mesa_nombre": { es: "Mesa grande", en: "Big table", de: "Großer Tisch" },
        "reto_diario_gran_mesa_descripcion": {
            es: "5 bots, dificultad normal -- hasta que alguien se quede con todas las fichas.",
            en: "5 bots, normal difficulty -- until someone takes all the chips.",
            de: "5 Bots, normaler Schwierigkeitsgrad -- bis jemand alle Chips hat."
        },
        "reto_diario_contra_expertos_nombre": { es: "Contra expertos", en: "Against experts", de: "Gegen Experten" },
        "reto_diario_contra_expertos_descripcion": {
            es: "3 bots, dificultad experta, 12 manos.",
            en: "3 bots, expert difficulty, 12 hands.",
            de: "3 Bots, Experten-Schwierigkeitsgrad, 12 Hände."
        },
        "reto_diario_maraton_nombre": { es: "Maratón", en: "Marathon", de: "Marathon" },
        "reto_diario_maraton_descripcion": {
            es: "4 bots, dificultad normal, 15 manos.",
            en: "4 bots, normal difficulty, 15 hands.",
            de: "4 Bots, normaler Schwierigkeitsgrad, 15 Hände."
        },
        "racha_subtitulo": {
            es: "Reclama cada día: si fallas uno, vuelves al día 1.",
            en: "Claim every day: miss one and you're back to day 1.",
            de: "Hol dir die Belohnung jeden Tag: verpasst du einen, geht es bei Tag 1 wieder los."
        },
        "etiqueta_racha_dia": { es: "Día {0}", en: "Day {0}", de: "Tag {0}" },
        "boton_reclamar_hoy": { es: "Reclamar hoy", en: "Claim today", de: "Heute abholen" },
        "etiqueta_racha_ya_reclamada": {
            es: "Ya reclamado hoy -- vuelve mañana.",
            en: "Already claimed today -- come back tomorrow.",
            de: "Heute schon abgeholt -- komm morgen wieder."
        },
        "error_reto_diario_no_es_el_de_hoy": {
            es: "Ese reto no es el de hoy -- solo se puede jugar el destacado.",
            en: "That challenge isn't today's -- only the featured one can be played.",
            de: "Diese Herausforderung ist nicht die heutige -- nur die hervorgehobene ist spielbar."
        },
        "error_reto_diario_ya_reclamado_hoy": {
            es: "Ya reclamaste el reto de hoy -- vuelve mañana.",
            en: "You've already claimed today's challenge -- come back tomorrow.",
            de: "Du hast die heutige Herausforderung schon abgeholt -- komm morgen wieder."
        },
        "error_racha_ya_reclamada_hoy": {
            es: "Ya reclamaste la racha de hoy -- vuelve mañana.",
            en: "You've already claimed today's streak -- come back tomorrow.",
            de: "Du hast die heutige Serie schon abgeholt -- komm morgen wieder."
        },
        "logro_jugador_constante_nombre": { es: "Jugador constante", en: "Steady player", de: "Beständiger Spieler" },
        "logro_jugador_constante_descripcion": {
            es: "Completa el calendario de 7 días de Retos > Racha sin fallar ninguno.",
            en: "Complete the 7-day Challenges > Streak calendar without missing a day.",
            de: "Schließe den 7-Tage-Kalender von Herausforderungen > Serie ohne Lücke ab."
        },
        "objeto_titulo_jugador_constante_nombre": { es: "Jugador constante", en: "Steady player", de: "Beständiger Spieler" },

        // ── Pantalla Social ──────────────────────────────────────────────────
        "titulo_social": { es: "Social", en: "Social", de: "Sozial" },
        "social_invitado_aviso": {
            es: "Estás jugando como invitado. Inicia sesión o crea una cuenta para añadir amigos y ver quién está conectado.",
            en: "You're playing as a guest. Log in or create an account to add friends and see who's online.",
            de: "Du spielst als Gast. Melde dich an oder erstelle ein Konto, um Freunde hinzuzufügen und zu sehen, wer online ist."
        },
        "tab_amigos": { es: "Amigos", en: "Friends", de: "Freunde" },
        "tab_buscar_jugadores": { es: "Buscar jugadores", en: "Find players", de: "Spieler suchen" },
        "tab_jugadores_recientes": { es: "Jugadores Recientes", en: "Recent Players", de: "Kürzliche Spieler" },
        "tab_solicitudes": { es: "Solicitudes", en: "Requests", de: "Anfragen" },
        // Etiquetas abreviadas -- solo qml-mobile/, ver el comentario junto
        // a tabsSocialMovil en Main.qml (landscape móvil deja menos ancho
        // por segmento).
        "tab_buscar_corto": { es: "Buscar", en: "Search", de: "Suchen" },
        "tab_recientes_corto": { es: "Recientes", en: "Recent", de: "Kürzlich" },
        "vacio_amigos": {
            es: "Todavía no tienes amigos añadidos. Búscalos en \"{0}\" o mira \"{1}\".",
            en: "You haven't added any friends yet. Search for them in \"{0}\" or check \"{1}\".",
            de: "Du hast noch keine Freunde hinzugefügt. Suche sie unter \"{0}\" oder schau bei \"{1}\" nach."
        },
        "prefijo_tu_dos_puntos": { es: "Tú: ", en: "You: ", de: "Du: " },
        "placeholder_toca_chatear": { es: "Toca para chatear", en: "Tap to chat", de: "Zum Chatten tippen" },
        "estado_desconectado": { es: "Desconectado", en: "Offline", de: "Offline" },
        "chat_elige_conversacion": {
            es: "Elige una conversación de la lista", en: "Pick a conversation from the list",
            de: "Wähle eine Unterhaltung aus der Liste"
        },
        "placeholder_nombre_usuario": { es: "Nombre de usuario", en: "Username", de: "Benutzername" },
        "boton_buscar": { es: "Buscar", en: "Search", de: "Suchen" },
        "vacio_buscar_jugadores": {
            es: "Busca por nombre de usuario para mandar una solicitud de amistad.",
            en: "Search by username to send a friend request.",
            de: "Suche nach Benutzername, um eine Freundschaftsanfrage zu senden."
        },
        "estado_solicitud_enviada": { es: "Enviada", en: "Sent", de: "Gesendet" },
        "boton_enviar_solicitud": { es: "Enviar solicitud", en: "Send request", de: "Anfrage senden" },
        "vacio_jugadores_recientes": {
            es: "Todavía no has compartido mesa con nadie en las últimas 24h.",
            en: "You haven't shared a table with anyone in the last 24h.",
            de: "Du hast in den letzten 24 Stunden mit niemandem an einem Tisch gesessen."
        },
        "vacio_solicitudes": {
            es: "No tienes solicitudes de amistad pendientes.",
            en: "You have no pending friend requests.",
            de: "Du hast keine ausstehenden Freundschaftsanfragen."
        },
        "boton_rechazar": { es: "Rechazar", en: "Decline", de: "Ablehnen" },
        "boton_aceptar": { es: "Aceptar", en: "Accept", de: "Annehmen" },
        // Solo qml-mobile/ -- la "caja falsa" de búsqueda y el
        // CampoEmergente que abre (ver cajaBusquedaSocialMovil en Main.qml).
        "placeholder_buscar_username_movil": {
            es: "Buscar por nombre de usuario", en: "Search by username", de: "Nach Benutzername suchen"
        },
        "etiqueta_buscar_jugadores_movil": {
            es: "Buscar jugadores por nombre de usuario", en: "Find players by username",
            de: "Spieler nach Benutzername suchen"
        },

        // ── ChatBox.qml (chat de sala y chat directo, los dos árboles) ──────
        "yo_chat": { es: "Tú", en: "You", de: "Du" },
        "placeholder_mensaje_chat": {
            es: "Escribe un mensaje...", en: "Type a message...", de: "Nachricht schreiben..."
        },
        "boton_enviar": { es: "Enviar", en: "Send", de: "Senden" },

        // ── Pantalla Tienda ──────────────────────────────────────────────────
        "titulo_tienda": { es: "Tienda", en: "Shop", de: "Shop" },
        "tab_marco": { es: "Marco", en: "Frame", de: "Rahmen" },
        // Fase 1 de "segunda ola de cosméticos" (2026-09-17).
        "tab_mesa": { es: "Mesa", en: "Table", de: "Tisch" },
        "tab_perfil": { es: "Perfil", en: "Profile", de: "Profil" },
        "tienda_invitado_aviso": {
            es: "Inicia sesión para entrar en la tienda.", en: "Log in to enter the shop.",
            de: "Melde dich an, um den Shop zu betreten."
        },
        "placeholder_buscar_tienda": {
            es: "Buscar en la tienda...", en: "Search the shop...", de: "Im Shop suchen..."
        },
        // Solo qml-mobile/ -- el CampoEmergente que abre el botón de lupa
        // (sin puntos suspensivos, ver cabeceraTiendaMovil en Main.qml).
        "etiqueta_buscar_tienda_movil": {
            es: "Buscar en la tienda", en: "Search the shop", de: "Im Shop suchen"
        },
        "sufijo_equipado": { es: " · Equipado", en: " · Equipped", de: " · Ausgerüstet" },
        "etiqueta_nivel": { es: "· nivel {0}", en: "· level {0}", de: "· Stufe {0}" },
        "etiqueta_logro": { es: "Logro: {0}", en: "Achievement: {0}", de: "Erfolg: {0}" },
        "texto_se_consigue_con_logro": {
            es: "Se consigue con un logro", en: "Obtained through an achievement",
            de: "Wird durch einen Erfolg freigeschaltet"
        },
        "boton_comprar": { es: "Comprar", en: "Buy", de: "Kaufen" },
        "boton_comprado": { es: "Comprado", en: "Owned", de: "Erworben" },
        // Mismo estado final visiblemente inactivo que "boton_comprado",
        // pero para objetos que vinieron de un logro (nunca se compraron) --
        // pedido explícito 2026-09-17.
        "boton_obtenido": { es: "Obtenido", en: "Obtained", de: "Erhalten" },
        "boton_quitar_izq": { es: "Quitar izq.", en: "Remove left", de: "Links entfernen" },
        "boton_a_la_izq": { es: "A la izq.", en: "To the left", de: "Nach links" },
        "boton_quitar_der": { es: "Quitar der.", en: "Remove right", de: "Rechts entfernen" },
        "boton_a_la_der": { es: "A la der.", en: "To the right", de: "Nach rechts" },
        "titulo_vista_previa": { es: "VISTA PREVIA", en: "PREVIEW", de: "VORSCHAU" },
        "vista_previa_sin_marco": {
            es: "Así se verá con tu primer marco, Hierro. Gana una partida para desbloquear los accesorios.",
            en: "This is how it'll look with your first frame, Iron. Win a game to unlock accessories.",
            de: "So sieht es mit deinem ersten Rahmen aus, Eisen. Gewinne eine Partie, um Zubehör freizuschalten."
        },

        // ── PopupAcabado.qml (elegir metal al equipar, los dos árboles) ─────
        "popup_deco_lado": { es: "¿En qué lado?", en: "Which side?", de: "Welche Seite?" },
        "lado_izquierda": { es: "Izquierda", en: "Left", de: "Links" },
        "lado_derecha": { es: "Derecha", en: "Right", de: "Rechts" },
        "lado_ambos": { es: "Ambos lados", en: "Both sides", de: "Beide Seiten" },
        "popup_acabado_titulo": { es: "Elige el acabado", en: "Choose the finish", de: "Wähle das Finish" },
        "popup_acabado_descripcion": {
            es: "Los metales de los marcos que ya has conseguido. Con el de tu marco, la decoración sube con él cuando tu marco suba.",
            en: "The metals of the frames you've already earned. With your frame's own metal, the decoration upgrades with it when your frame does.",
            de: "Die Metalle der Rahmen, die du bereits erhalten hast. Mit dem Metall deines eigenen Rahmens steigt die Dekoration mit ihm auf."
        },
        "etiqueta_tu_marco": { es: "tu marco", en: "your frame", de: "dein Rahmen" },
        "boton_modificar": { es: "Modificar", en: "Change", de: "Ändern" },
        "boton_cerrar": { es: "Cerrar", en: "Close", de: "Schließen" },
        "boton_cancelar": { es: "Cancelar", en: "Cancel", de: "Abbrechen" },
        "boton_equipar": { es: "Equipar", en: "Equip", de: "Ausrüsten" },

        // ── PopupSeleccionCarta.qml (elegir carta de la baraja, escritorio) ──
        "popup_carta_titulo": { es: "Elige una carta", en: "Choose a card", de: "Wähle eine Karte" },
        "popup_carta_descripcion": {
            es: "Toca una carta para elegirla -- se verá en la previsualización. Comprar o equipar la que elijas se hace desde la propia tarjeta de la Tienda.",
            en: "Tap a card to choose it -- it'll show in the preview. Buying or equipping the one you choose is done from the shop card itself.",
            de: "Tippe auf eine Karte, um sie auszuwählen -- sie erscheint in der Vorschau. Die gewählte Karte wird über die Shop-Karte selbst gekauft oder ausgerüstet."
        },
        "palo_treboles": { es: "Tréboles", en: "Clubs", de: "Kreuz" },
        "palo_diamantes": { es: "Diamantes", en: "Diamonds", de: "Karo" },
        "palo_corazones": { es: "Corazones", en: "Hearts", de: "Herz" },
        "palo_picas": { es: "Picas", en: "Spades", de: "Pik" },

        // ── Pantalla Cuenta ──────────────────────────────────────────────────
        "titulo_cuenta": { es: "Cuenta", en: "Account", de: "Konto" },
        "cuenta_invitado_aviso": {
            es: "Estás jugando como invitado. Inicia sesión o crea una cuenta para ver tu perfil, tus estadísticas y gestionarla.",
            en: "You're playing as a guest. Log in or create an account to see your profile, your stats, and manage it.",
            de: "Du spielst als Gast. Melde dich an oder erstelle ein Konto, um dein Profil und deine Statistiken zu sehen und zu verwalten."
        },
        "tab_progreso": { es: "Progreso", en: "Progress", de: "Fortschritt" },
        "tab_logros": { es: "Logros", en: "Achievements", de: "Erfolge" },
        "tab_personalizar": { es: "Personalizar", en: "Customize", de: "Anpassen" },
        "cuenta_offline_aviso": {
            es: "Sin conexión · datos de tu última sesión con el servidor, solo lectura.",
            en: "Offline · data from your last session with the server, read-only.",
            de: "Offline · Daten aus deiner letzten Sitzung mit dem Server, nur lesbar."
        },
        "titulo_estadisticas": { es: "ESTADÍSTICAS", en: "STATISTICS", de: "STATISTIKEN" },
        "stat_partidas_jugadas": { es: "Partidas jugadas", en: "Games played", de: "Gespielte Partien" },
        "stat_partidas_oficiales_ganadas": {
            es: "Partidas oficiales ganadas", en: "Official games won", de: "Gewonnene offizielle Partien"
        },
        "sufijo_stat_partidas_ganadas": {
            es: "{0} partidas oficiales ganadas", en: "{0} official games won",
            de: "{0} offizielle Partien gewonnen"
        },
        "stat_ratio_victorias": { es: "Ratio de victorias", en: "Win ratio", de: "Gewinnquote" },
        "stat_racha_actual": { es: "Racha actual", en: "Current streak", de: "Aktuelle Serie" },
        "stat_mejor_racha": { es: "Mejor racha", en: "Best streak", de: "Beste Serie" },
        "stat_manos_jugadas": { es: "Manos jugadas", en: "Hands played", de: "Gespielte Hände" },
        "stat_manos_ganadas": { es: "Manos ganadas", en: "Hands won", de: "Gewonnene Hände" },
        "stat_mayor_bote_ganado": { es: "Mayor bote ganado", en: "Biggest pot won", de: "Größter gewonnener Pot" },
        "stat_mejor_mano": { es: "Mejor mano", en: "Best hand", de: "Beste Hand" },
        "titulo_combinaciones_mostradas": {
            es: "Combinaciones que has enseñado", en: "Hands you have shown", de: "Gezeigte Hände"
        },
        "combo_carta_alta": { es: "Carta alta", en: "High Card", de: "Höchste Karte" },
        "combo_pareja": { es: "Pareja", en: "Pair", de: "Ein Paar" },
        "combo_doble_pareja": { es: "Doble pareja", en: "Two Pair", de: "Zwei Paare" },
        "combo_trio": { es: "Trío", en: "Three of a Kind", de: "Drilling" },
        "combo_escalera": { es: "Escalera", en: "Straight", de: "Straße" },
        "combo_color": { es: "Color", en: "Flush", de: "Flush" },
        "combo_full_house": { es: "Full House", en: "Full House", de: "Full House" },
        "combo_poker": { es: "Póker", en: "Four of a Kind", de: "Vierling" },
        "combo_escalera_color": { es: "Escalera de color", en: "Straight Flush", de: "Straight Flush" },
        "combo_escalera_real": { es: "Escalera real", en: "Royal Flush", de: "Royal Flush" },
        "combo_pre_pareja": { es: "Pareja de mano", en: "Pocket pair", de: "Taschenpaar" },
        "combo_pre_conectadas_palo": { es: "Conectadas del mismo palo", en: "Suited connectors", de: "Suited Connectors" },
        "combo_pre_hueco_palo": { es: "Mismo palo, con hueco", en: "Suited one-gapper", de: "Suited mit Lücke" },
        "combo_pre_mismo_palo": { es: "Mismo palo", en: "Suited", de: "Gleiche Farbe" },
        "combo_pre_conectadas": { es: "Conectadas", en: "Connectors", de: "Connectors" },
        "combo_pre_distinto_palo": { es: "Distinto palo", en: "Offsuit", de: "Verschiedene Farben" },
        "historial_fold": { es: " se retira", en: " folds", de: " steigt aus" },
        "historial_check": { es: " pasa", en: " checks", de: " schiebt" },
        "historial_call": { es: " iguala {0}", en: " calls {0}", de: " geht mit {0} mit" },
        "historial_raise": { es: " sube, pone {0}", en: " raises, puts in {0}", de: " erhöht, setzt {0}" },
        "historial_all_in": { es: " va all-in {0}", en: " goes all-in {0}", de: " geht All-in {0}" },
        "historial_ciega_pequena": { es: " pone la ciega pequeña ({0})", en: " posts the small blind ({0})", de: " setzt den Small Blind ({0})" },
        "historial_ciega_grande": { es: " pone la ciega grande ({0})", en: " posts the big blind ({0})", de: " setzt den Big Blind ({0})" },
        "historial_mano": { es: "Mano {0} · Ciega {1}/{2}", en: "Hand {0} · Blind {1}/{2}", de: "Hand {0} · Blind {1}/{2}" },
        "historial_bote": { es: "Bote principal ({0})", en: "Main pot ({0})", de: "Hauptpot ({0})" },
        "historial_bote_secundario": { es: "Bote secundario {0} ({1})", en: "Side pot {0} ({1})", de: "Side Pot {0} ({1})" },
        "historial_sin_fichas": { es: "{0} se queda sin fichas", en: "{0} is out of chips", de: "{0} hat keine Chips mehr" },
        "vacio_partidas_oficiales": {
            es: "Todavía no tienes partidas oficiales registradas.",
            en: "You don't have any official games recorded yet.",
            de: "Du hast noch keine offiziellen Partien aufgezeichnet."
        },
        "boton_cambiar_username": {
            es: "Cambiar nombre de usuario", en: "Change username", de: "Benutzernamen ändern"
        },
        "placeholder_nuevo_username": {
            es: "Nuevo nombre de usuario", en: "New username", de: "Neuer Benutzername"
        },
        "boton_confirmar": { es: "Confirmar", en: "Confirm", de: "Bestätigen" },
        "boton_cambiar_password": { es: "Cambiar contraseña", en: "Change password", de: "Passwort ändern" },
        "placeholder_password_actual": {
            es: "Contraseña actual", en: "Current password", de: "Aktuelles Passwort"
        },
        "placeholder_password_nueva": {
            es: "Contraseña nueva (mín. 8)", en: "New password (min. 8)",
            de: "Neues Passwort (mind. 8)"
        },
        "error_falta_password_actual": {
            es: "Escribe tu contraseña actual.", en: "Enter your current password.",
            de: "Gib dein aktuelles Passwort ein."
        },
        "error_password_nueva_corta": {
            es: "La contraseña nueva debe tener al menos 8 caracteres.",
            en: "The new password must be at least 8 characters long.",
            de: "Das neue Passwort muss mindestens 8 Zeichen lang sein."
        },
        "boton_cerrar_sesion": { es: "Cerrar sesión", en: "Log out", de: "Abmelden" },
        "boton_exportar_estadisticas": {
            es: "Exportar estadísticas (admin)", en: "Export statistics (admin)",
            de: "Statistiken exportieren (Admin)"
        },
        "texto_exportando": { es: "Exportando...", en: "Exporting...", de: "Exportiere..." },
        "admin_titulo_conceder": {
            es: "Conceder marco/logro/objeto (admin)", en: "Grant frame/achievement/item (admin)",
            de: "Rahmen/Erfolg/Objekt gewähren (Admin)"
        },
        "placeholder_username_destino": {
            es: "Nombre del jugador", en: "Player name", de: "Name des Spielers"
        },
        "placeholder_codigo_logro_objeto": {
            es: "Código (marco, logro u objeto de tienda)",
            en: "Code (frame, achievement or shop item)",
            de: "Code (Rahmen, Erfolg oder Shop-Objekt)"
        },
        "boton_conceder": { es: "Conceder", en: "Grant", de: "Gewähren" },
        "error_admin_rellena_campos": {
            es: "Rellena username y código.", en: "Fill in username and code.",
            de: "Fülle Benutzername und Code aus."
        },
        "texto_concediendo": { es: "Concediendo...", en: "Granting...", de: "Gewähre..." },
        "boton_fabricar_cuentas_prueba": {
            es: "Fabricar 15 cuentas de prueba (admin)", en: "Create 15 test accounts (admin)",
            de: "15 Testkonten erstellen (Admin)"
        },
        "texto_fabricando": { es: "Fabricando...", en: "Creating...", de: "Erstelle..." },
        // Pedido explícito 2026-09-16 -- "necesito poder asignar marcos,
        // por ejemplo el de hierro que no se le dio a mi amigo". Reutiliza
        // el mismo campo de username que "Conceder logro/objeto" de
        // arriba.
        "boton_conceder_marco_hierro": {
            es: "Conceder marco Hierro (admin)", en: "Grant Iron frame (admin)",
            de: "Rahmen Eisen gewähren (Admin)"
        },
        "error_admin_rellena_username": {
            es: "Rellena el username.", en: "Fill in the username.", de: "Fülle den Benutzernamen aus."
        },
        "marca_hierro_concedido": {
            es: "Marco Hierro concedido.", en: "Iron frame granted.", de: "Rahmen Eisen gewährt."
        },
        "progreso_invitado_aviso": {
            es: "Inicia sesión para ver tu progreso hacia el siguiente marco de avatar.",
            en: "Log in to see your progress toward the next avatar frame.",
            de: "Melde dich an, um deinen Fortschritt zum nächsten Avatar-Rahmen zu sehen."
        },
        "etiqueta_xp_siguiente_nivel": {
            es: "{0} / {1} XP para el siguiente nivel", en: "{0} / {1} XP to the next level",
            de: "{0} / {1} XP bis zur nächsten Stufe"
        },
        "etiqueta_marco_actual": { es: "Marco actual: {0}", en: "Current frame: {0}", de: "Aktueller Rahmen: {0}" },
        "etiqueta_siguiente_marco": {
            es: "Siguiente marco: {0}", en: "Next frame: {0}", de: "Nächster Rahmen: {0}"
        },
        "etiqueta_victorias_progreso": {
            es: "{0} / {1} victorias", en: "{0} / {1} wins", de: "{0} / {1} Siege"
        },
        "texto_marco_maximo": {
            es: "Has desbloqueado el marco más alto: {0}.", en: "You've unlocked the highest frame: {0}.",
            de: "Du hast den höchsten Rahmen freigeschaltet: {0}."
        },
        "texto_ganar_partidas_para_avanzar": {
            es: "Gana partidas oficiales (con otras personas reales) para avanzar de marco.",
            en: "Win official games (with other real people) to advance your frame.",
            de: "Gewinne offizielle Partien (mit anderen echten Personen), um deinen Rahmen zu verbessern."
        },
        "titulo_todos_los_marcos": { es: "Todos los marcos", en: "All frames", de: "Alle Rahmen" },
        "texto_conseguido": { es: "Conseguido", en: "Unlocked", de: "Freigeschaltet" },
        "marco_hierro": { es: "Hierro", en: "Iron", de: "Eisen" },
        "marco_bronce": { es: "Bronce", en: "Bronze", de: "Bronze" },
        "marco_plata": { es: "Plata", en: "Silver", de: "Silber" },
        "marco_oro": { es: "Oro", en: "Gold", de: "Gold" },
        "marco_platino": { es: "Platino", en: "Platinum", de: "Platin" },
        "marco_ninguno": { es: "Sin marco", en: "No frame", de: "Kein Rahmen" },
        "logros_invitado_aviso": {
            es: "Inicia sesión para ver tus logros.", en: "Log in to see your achievements.",
            de: "Melde dich an, um deine Erfolge zu sehen."
        },
        "etiqueta_logros_desbloqueados": {
            es: "{0} / {1} desbloqueados", en: "{0} / {1} unlocked", de: "{0} / {1} freigeschaltet"
        },
        "etiqueta_logro_desbloqueado_fecha": {
            es: "Desbloqueado el {0} · +{1} XP", en: "Unlocked on {0} · +{1} XP",
            de: "Freigeschaltet am {0} · +{1} XP"
        },
        "texto_logro_puntual": { es: "Puntual", en: "One-time", de: "Einmalig" },
        "personalizar_invitado_aviso": {
            es: "Inicia sesión para personalizar tu avatar.", en: "Log in to customize your avatar.",
            de: "Melde dich an, um deinen Avatar anzupassen."
        },
        "tab_texturas": { es: "Texturas", en: "Textures", de: "Texturen" },
        "tab_efectos": { es: "Efectos", en: "Effects", de: "Effekte" },
        "tab_decoraciones": { es: "Decoraciones", en: "Decorations", de: "Dekorationen" },
        "tab_titulos": { es: "Títulos", en: "Titles", de: "Titel" },
        // Fase 1 de "segunda ola de cosméticos" (2026-09-17).
        "tab_reversos": { es: "Reversos", en: "Card backs", de: "Kartenrückseiten" },
        "vacio_personalizar": {
            es: "Todavía no tienes nada de esto -- consíguelo en la Tienda.",
            en: "You don't have any of these yet -- get them in the Shop.",
            de: "Davon hast du noch nichts -- hol es dir im Shop."
        },
        "boton_quitar": { es: "Quitar", en: "Remove", de: "Entfernen" },
        // Solo qml-mobile/: aviso de invitado con redacción propia (no
        // menciona "estadísticas", el resto del texto de Cuenta sí las
        // separa por pestaña) y etiquetas más cortas que caben mejor en
        // una pantalla estrecha.
        "cuenta_invitado_aviso_movil": {
            es: "Estás jugando como invitado. Inicia sesión o crea una cuenta para ver tu perfil, tu progreso y tus logros.",
            en: "You're playing as a guest. Log in or create an account to see your profile, your progress, and your achievements.",
            de: "Du spielst als Gast. Melde dich an oder erstelle ein Konto, um dein Profil, deinen Fortschritt und deine Erfolge zu sehen."
        },
        "etiqueta_password_nueva_movil": {
            es: "Contraseña nueva", en: "New password", de: "Neues Passwort"
        },
        "etiqueta_siguiente_marco_corto": {
            es: "Siguiente: {0}", en: "Next: {0}", de: "Nächster: {0}"
        },
        "titulo_tu_avatar": { es: "TU AVATAR", en: "YOUR AVATAR", de: "DEIN AVATAR" },
        "titulo_tu_mesa": { es: "TU MESA", en: "YOUR TABLE", de: "DEIN TISCH" },

        // ── Cajón de Ajustes ─────────────────────────────────────────────────
        "titulo_ajustes": { es: "AJUSTES", en: "SETTINGS", de: "EINSTELLUNGEN" },
        "titulo_tema_color": { es: "TEMA DE COLOR", en: "COLOR THEME", de: "FARBTHEMA" },
        "tema_verde_clasico": { es: "Verde clásico", en: "Classic Green", de: "Klassisches Grün" },
        "tema_azul_medianoche": { es: "Azul medianoche", en: "Midnight Blue", de: "Mitternachtsblau" },
        "tema_burdeos": { es: "Burdeos", en: "Burgundy", de: "Burgund" },
        "tema_grafito": { es: "Grafito", en: "Graphite", de: "Graphit" },
        "tema_porcelana_dorada": { es: "Porcelana dorada", en: "Golden Porcelain", de: "Goldenes Porzellan" },
        "tema_taberna_real": { es: "Taberna real", en: "Royal Tavern", de: "Königliche Taverne" },
        "titulo_mesa_actual": { es: "MESA ACTUAL", en: "CURRENT TABLE", de: "AKTUELLER TISCH" },
        "ajustes_ciega_actual": { es: "Ciega actual", en: "Current blind", de: "Aktuelles Blind" },
        "ajustes_mano": { es: "Mano", en: "Hand", de: "Hand" },
        "ajustes_tipo_limite": { es: "Tipo de límite", en: "Limit type", de: "Limit-Typ" },
        "ajustes_permite_recompra": { es: "Permite recompra", en: "Allows rebuy", de: "Erlaubt Rebuy" },
        "ajustes_rellena_bots": { es: "Rellena con bots", en: "Fills with bots", de: "Füllt mit Bots auf" },
        "ajustes_pregunta_extender": {
            es: "Pregunta al extender", en: "Asks when extending", de: "Fragt beim Verlängern"
        },
        "ajustes_codigo_invitacion": {
            es: "Código de invitación", en: "Invite code", de: "Einladungscode"
        },
        "limite_sin_limite": { es: "Sin límite", en: "No limit", de: "No Limit" },
        "limite_limite_bote": { es: "Límite bote", en: "Pot limit", de: "Pot Limit" },
        "limite_limite_fijo": { es: "Límite fijo", en: "Fixed limit", de: "Fixed Limit" },
        "texto_si": { es: "Sí", en: "Yes", de: "Ja" },
        "texto_no": { es: "No", en: "No", de: "Nein" },
        "titulo_cliente": { es: "CLIENTE", en: "CLIENT", de: "CLIENT" },
        "titulo_idioma": { es: "Idioma", en: "Language", de: "Sprache" },
        "texto_sonido_notificaciones": {
            es: "Sonido de notificaciones", en: "Notification sound", de: "Benachrichtigungston"
        },
        "texto_confirmar_allin": {
            es: "Confirmar antes de ALL-IN", en: "Confirm before ALL-IN", de: "Vor ALL-IN bestätigen"
        },
        "texto_tamano_interfaz": {
            es: "Tamaño de la interfaz", en: "Interface size", de: "Oberflächengröße"
        },
        "titulo_version": { es: "VERSIÓN", en: "VERSION", de: "VERSION" },
        "etiqueta_version_instalada": {
            es: "Instalada: v{0}", en: "Installed: v{0}", de: "Installiert: v{0}"
        },
        "etiqueta_version_nueva_disponible": {
            es: " · hay una nueva: v{0}", en: " · a new one is available: v{0}",
            de: " · eine neue ist verfügbar: v{0}"
        },
        "boton_descargar_version": {
            es: "Descargar la última versión", en: "Download the latest version",
            de: "Neueste Version herunterladen"
        },
        "boton_ver_version_github": {
            es: "Ver la última versión en GitHub", en: "View the latest version on GitHub",
            de: "Neueste Version auf GitHub ansehen"
        },

        // ── Pantalla Lobby (sala de espera) ──────────────────────────────────
        "titulo_sala_de": { es: "Sala de {0}", en: "{0}'s Room", de: "{0}s Raum" },
        "titulo_sala_espera": { es: "Sala de espera", en: "Waiting Room", de: "Warteraum" },
        "etiqueta_listos": { es: "{0} / {1} listos", en: "{0} / {1} ready", de: "{0} / {1} bereit" },
        "etiqueta_codigo_invitar": {
            es: "Código para invitar: {0}", en: "Invite code: {0}", de: "Einladungscode: {0}"
        },
        "texto_copiado": { es: "Copiado", en: "Copied", de: "Kopiert" },
        "boton_copiar": { es: "Copiar", en: "Copy", de: "Kopieren" },
        "etiqueta_nombres_esperados": {
            es: "Nombres esperados: {0}", en: "Expected names: {0}", de: "Erwartete Namen: {0}"
        },
        "boton_empezar_ahora": { es: "Empezar ahora", en: "Start now", de: "Jetzt starten" },
        "boton_invitar_amigos": { es: "Invitar amigos", en: "Invite friends", de: "Freunde einladen" },
        "boton_abandonar_sala": { es: "Abandonar sala", en: "Leave room", de: "Raum verlassen" },
        "etiqueta_esperando_sentarse": {
            es: "Esperando a sentarse: {0}", en: "Waiting to sit down: {0}", de: "Warten auf Platznahme: {0}"
        },

        // ── Pantalla Partida (Mesa) ──────────────────────────────────────────
        "etiqueta_estado_mesa": {
            es: "{0} · Mano {1} · Ciega {2}/{3}",
            en: "{0} · Hand {1} · Blind {2}/{3}",
            de: "{0} · Hand {1} · Blind {2}/{3}"
        },
        "titulo_ranking_manos": { es: "Ranking de manos", en: "Hand ranking", de: "Handrangliste" },
        "etiqueta_combo_actual": { es: "ACTUAL", en: "CURRENT", de: "AKTUELL" },
        "etiqueta_combo_probable": { es: "PROBABLE", en: "LIKELY", de: "WAHRSCHEINLICH" },
        "etiqueta_combo_maxima": { es: "MÁXIMA", en: "BEST POSSIBLE", de: "MAXIMAL" },
        "boton_retirarse": { es: "Retirarse", en: "Fold", de: "Aussteigen" },
        "boton_igualar": { es: "Igualar · {0}", en: "Call · {0}", de: "Mitgehen · {0}" },
        "boton_pasar": { es: "Pasar", en: "Check", de: "Schieben" },
        "boton_subir": { es: "Subir", en: "Raise", de: "Erhöhen" },
        "texto_all": { es: "ALL", en: "ALL", de: "ALL" },
        "texto_sin_fichas": {
            es: "Te has quedado sin fichas", en: "You've run out of chips", de: "Du hast keine Chips mehr"
        },
        "texto_recompra_enviada": { es: "Recompra enviada…", en: "Rebuy sent…", de: "Rebuy gesendet…" },
        "boton_recomprar": { es: "Recomprar", en: "Rebuy", de: "Rebuy" },
        "texto_ventana_pequena": {
            es: "La ventana es demasiado pequeña para mostrar la partida correctamente.\nAgrándala para continuar.",
            en: "The window is too small to display the game correctly.\nMake it bigger to continue.",
            de: "Das Fenster ist zu klein, um die Partie korrekt anzuzeigen.\nVergrößere es, um fortzufahren."
        },
        "texto_conexion_perdida": {
            es: "Conexión perdida — reconectando...", en: "Connection lost — reconnecting...",
            de: "Verbindung verloren — Wiederverbindung..."
        },
        "etiqueta_segundos_restantes": {
            es: "{0}s restantes", en: "{0}s remaining", de: "Noch {0}s"
        },
        "titulo_showdown": { es: "SHOWDOWN", en: "SHOWDOWN", de: "SHOWDOWN" },
        "etiqueta_bote_total": { es: "Bote: {0}", en: "Pot: {0}", de: "Pot: {0}" },
        "banda_allin": { es: "¡ALL-IN!   {0}", en: "ALL-IN!   {0}", de: "ALL-IN!   {0}" },
        "banda_ganas": { es: "¡GANAS!   +{0}", en: "YOU WIN!   +{0}", de: "DU GEWINNST!   +{0}" },
        "banda_gana_otro": { es: "{0} gana   +{1}", en: "{0} wins   +{1}", de: "{0} gewinnt   +{1}" },
        "banda_empatas": { es: "¡EMPATE con {0}!   +{1}", en: "TIE with {0}!   +{1}", de: "GLEICHSTAND mit {0}!   +{1}" },
        "banda_empatas_varios": { es: "¡EMPATE entre {0}!   +{1}", en: "{0}-WAY TIE!   +{1}", de: "GLEICHSTAND zu {0}!   +{1}" },
        "banda_empate": { es: "EMPATE: {0}   +{1} cada uno", en: "TIE: {0}   +{1} each", de: "GLEICHSTAND: {0}   je +{1}" },
        "banda_empate_varios": { es: "EMPATE entre {0}   +{1} cada uno", en: "{0}-WAY TIE   +{1} each", de: "GLEICHSTAND zu {0}   je +{1}" },
        "lista_union": { es: "{0} y {1}", en: "{0} and {1}", de: "{0} und {1}" },
        "banda_eliminado": { es: "{0} eliminado", en: "{0} eliminated", de: "{0} ausgeschieden" },
        "bote_etiqueta_principal": { es: "Principal {0}", en: "Main {0}", de: "Haupt {0}" },
        "bote_etiqueta_side": { es: "Side {0} {1}", en: "Side {0} {1}", de: "Side {0} {1}" },
        "bote_detalle_principal": { es: "Bote principal  ·  {0}", en: "Main pot  ·  {0}", de: "Hauptpot  ·  {0}" },
        "bote_detalle_side": { es: "Side pot {0}  ·  {1}", en: "Side pot {0}  ·  {1}", de: "Side Pot {0}  ·  {1}" },
        "bote_puso": { es: "puso {0}", en: "put in {0}", de: "setzte {0}" },
        "bote_gana": { es: "Gana {0}  (+{1})", en: "{0} wins  (+{1})", de: "{0} gewinnt  (+{1})" },
        "bote_empate": { es: "Empate: {0}  (+{1} cada uno)", en: "Tie: {0}  (+{1} each)", de: "Gleichstand: {0}  (je +{1})" },
        "ajustes_sonidos_titulo": { es: "SONIDOS", en: "SOUNDS", de: "TÖNE" },
        "ajustes_sonidos_activar": { es: "Activar sonidos", en: "Enable sounds", de: "Töne aktivieren" },
        "boton_ajustes_sonido": { es: "Ajustes de sonido", en: "Sound settings", de: "Toneinstellungen" },
        "ajustes_sonidos_diagnostico": {
            es: "Sonidos: {0} cargados, {1} con error, {2} reproducidos",
            en: "Sounds: {0} loaded, {1} failed, {2} played",
            de: "Sounds: {0} geladen, {1} fehlerhaft, {2} abgespielt"
        },
        "ajustes_sonidos_probar": { es: "Probar", en: "Test", de: "Testen" },
        "ajustes_sonidos_volumen": { es: "Volumen", en: "Volume", de: "Lautstärke" },
        "sonido_grupo_cartas": { es: "Cartas (repartir, comunitarias)", en: "Cards (dealing, community)", de: "Karten (Geben, Gemeinschaftskarten)" },
        "sonido_grupo_fichas": { es: "Fichas (apuestas, cobro)", en: "Chips (bets, payout)", de: "Chips (Einsätze, Auszahlung)" },
        "sonido_grupo_allin": { es: "All-in", en: "All-in", de: "All-in" },
        "sonido_grupo_resultado": { es: "Resultado (ganar, perder, eliminado)", en: "Result (win, lose, eliminated)", de: "Ergebnis (Gewinn, Verlust, Ausscheiden)" },
        "sonido_grupo_retirarse": { es: "Retirarse", en: "Folding", de: "Passen" },
        "sonido_grupo_turno": { es: "Aviso de tu turno", en: "Your-turn alert", de: "Signal für deinen Zug" },
        "ajustes_animaciones_titulo": { es: "ANIMACIONES DE LA MESA", en: "TABLE ANIMATIONS", de: "TISCH-ANIMATIONEN" },
        "animaciones_completas": { es: "Completas", en: "Full", de: "Voll" },
        "animaciones_reducidas": { es: "Reducidas", en: "Reduced", de: "Reduziert" },
        "animaciones_desactivadas": { es: "Desactivadas", en: "Off", de: "Aus" },
        "voto_continua_solo": { es: "La partida continúa sola en {0} s", en: "The game continues on its own in {0}s", de: "Das Spiel geht in {0} s automatisch weiter" },
        "boton_mostrar_cartas": { es: "Mostrar cartas", en: "Show cards", de: "Karten zeigen" },
        "etiqueta_bote_principal": { es: "Bote principal", en: "Main pot", de: "Hauptpot" },
        "etiqueta_side_pot": { es: "Side pot {0}", en: "Side pot {0}", de: "Side Pot {0}" },
        "etiqueta_compiten": { es: " — compiten {0}", en: " — competing: {0}", de: " — es kämpfen: {0}" },
        "etiqueta_gano_bote": { es: " · ganó {0} (+{1})", en: " · {0} won (+{1})", de: " · {0} hat gewonnen (+{1})" },
        "titulo_fin_mano": { es: "Fin de la mano", en: "End of hand", de: "Ende der Hand" },
        "boton_si_extender": { es: "Sí, extender", en: "Yes, extend", de: "Ja, verlängern" },
        "boton_no_terminar": { es: "No, terminar aquí", en: "No, end here", de: "Nein, hier beenden" },
        "texto_gano_sin_mostrar": {
            es: "Se llevó el bote sin mostrar cartas", en: "Took the pot without showing cards",
            de: "Hat den Pot gewonnen, ohne Karten zu zeigen"
        },
        "boton_continuar_siguiente_mano": {
            es: "Continuar a la siguiente mano", en: "Continue to the next hand",
            de: "Weiter zur nächsten Hand"
        },
        "boton_abandonar_partida": { es: "Abandonar partida", en: "Leave game", de: "Partie verlassen" },
        "boton_guardar_salir": { es: "Guardar y salir", en: "Save and exit", de: "Speichern und beenden" },
        "titulo_confirmar_abandono": {
            es: "¿Abandonar la partida?", en: "Leave the game?", de: "Partie verlassen?"
        },
        "texto_confirmar_abandono_descripcion": {
            es: "Se contará como partida perdida en tus estadísticas si la partida ya lleva manos suficientes jugadas. Tus fichas se reparten entre el resto.",
            en: "It will count as a loss in your statistics if the game has already played enough hands. Your chips are split among the rest.",
            de: "Es zählt in deinen Statistiken als Niederlage, wenn die Partie schon genug Hände gespielt hat. Deine Chips werden unter den übrigen aufgeteilt."
        },
        "boton_abandonar": { es: "Abandonar", en: "Leave", de: "Verlassen" },
        "tab_historial": { es: "Historial", en: "History", de: "Verlauf" },
        "tab_chat": { es: "Chat", en: "Chat", de: "Chat" },
        // BarraSuperior.qml -- compartida por (casi) todas las pantallas.
        "texto_reconectando_corto": {
            es: "Reconectando… · ", en: "Reconnecting… · ", de: "Verbindung wird wiederhergestellt… · "
        },
        "boton_salir_sesion": { es: "Salir", en: "Exit", de: "Verlassen" },
        // Convivencia: opciones sobre alguien, bloqueados, denuncias y borrar la cuenta.
        "persona_opciones": { es: "Opciones", en: "Options", de: "Optionen" },
        "persona_quitar": { es: "Quitar de amigos", en: "Remove friend", de: "Freund entfernen" },
        "persona_bloquear": { es: "Bloquear", en: "Block", de: "Blockieren" },
        "persona_desbloquear": { es: "Desbloquear", en: "Unblock", de: "Freigeben" },
        "persona_denunciar": { es: "Denunciar", en: "Report", de: "Melden" },
        "persona_bloqueada_hecho": { es: "Has bloqueado a {0}.", en: "You blocked {0}.", de: "Du hast {0} blockiert." },
        "tab_bloqueados": { es: "Bloqueados", en: "Blocked", de: "Blockiert" },
        "bloqueados_nota": { es: "No pueden escribirte, invitarte ni pedirte amistad. No se les avisa.", en: "They can't message you, invite you or send friend requests. They aren't told.", de: "Sie können dir nicht schreiben, dich nicht einladen und keine Anfragen schicken. Sie erfahren es nicht." },
        "bloqueados_ninguno": { es: "No tienes a nadie bloqueado.", en: "You haven't blocked anyone.", de: "Du hast niemanden blockiert." },
        "bloquear_titulo": { es: "¿Bloquear a {0}?", en: "Block {0}?", de: "{0} blockieren?" },
        "bloquear_texto": { es: "No podrá escribirte, invitarte ni pedirte amistad, y no verás lo que diga en la mesa. No se le avisa, y puedes desbloquear a esta persona cuando quieras en Amigos.", en: "They won't be able to message you, invite you or send friend requests, and you won't see what they say at the table. They aren't told, and you can unblock them any time in Friends.", de: "Die Person kann dir nicht schreiben, dich nicht einladen und keine Anfrage schicken, und du siehst nicht, was sie am Tisch sagt. Sie erfährt es nicht; unter Freunde kannst du es jederzeit aufheben." },
        "bloquear_amigo": { es: "Dejaréis de ser amigos.", en: "You will no longer be friends.", de: "Ihr seid dann keine Freunde mehr." },
        "quitar_titulo": { es: "¿Quitar a {0} de tus amigos?", en: "Remove {0} from your friends?", de: "{0} aus deinen Freunden entfernen?" },
        "quitar_texto": { es: "Se borrará también vuestra conversación. Podéis volver a haceros amigos.", en: "Your conversation will be deleted too. You can become friends again.", de: "Eure Unterhaltung wird ebenfalls gelöscht. Ihr könnt wieder Freunde werden." },
        "quitar_boton": { es: "Quitar", en: "Remove", de: "Entfernen" },
        "denuncia_titulo": { es: "Denunciar a {0}", en: "Report {0}", de: "{0} melden" },
        "denuncia_foto": { es: "Su foto", en: "Their photo", de: "Foto" },
        "denuncia_nombre": { es: "Su nombre", en: "Their name", de: "Name" },
        "denuncia_mensajes": { es: "Sus mensajes", en: "Their messages", de: "Nachrichten" },
        "motivo_insultos": { es: "Insultos o acoso", en: "Insults or harassment", de: "Beleidigung oder Belästigung" },
        "motivo_sexual": { es: "Contenido sexual", en: "Sexual content", de: "Sexueller Inhalt" },
        "motivo_odio": { es: "Odio o violencia", en: "Hate or violence", de: "Hass oder Gewalt" },
        "motivo_suplantar": { es: "Se hace pasar por otra persona", en: "Pretends to be someone else", de: "Gibt sich als jemand anderes aus" },
        "motivo_otro": { es: "Otra cosa", en: "Something else", de: "Etwas anderes" },
        "denuncia_nota": { es: "Algo que añadir (opcional)", en: "Anything to add (optional)", de: "Noch etwas (optional)" },
        "denuncia_bloquear": { es: "Bloquear también a {0}", en: "Also block {0}", de: "{0} auch blockieren" },
        "denuncia_enviar": { es: "Enviar denuncia", en: "Send report", de: "Meldung senden" },
        "denuncia_gracias": { es: "Gracias, la revisaremos. No se le dirá quién la ha enviado.", en: "Thanks, we'll review it. They won't be told who sent it.", de: "Danke, wir prüfen das. Die Person erfährt nicht, von wem die Meldung kommt." },
        "boton_entendido": { es: "Entendido", en: "Got it", de: "Verstanden" },
        "acceso_borrar": { es: "Borrar", en: "Delete", de: "Löschen" },
        "acceso_nota_borrar": { es: "Se borra todo: nivel, Tréboles, objetos, fotos, amigos y mensajes. No se puede recuperar.", en: "Everything is deleted: level, Clovers, items, photos, friends and messages. It can't be recovered.", de: "Alles wird gelöscht: Level, Kleeblätter, Gegenstände, Fotos, Freunde und Nachrichten. Es lässt sich nicht wiederherstellen." },
        "boton_borrar_cuenta": { es: "Borrar mi cuenta", en: "Delete my account", de: "Mein Konto löschen" },
        "borrar_titulo": { es: "¿Borrar tu cuenta para siempre?", en: "Delete your account forever?", de: "Konto für immer löschen?" },
        "borrar_texto": { es: "Perderás todo lo conseguido y tu nombre quedará libre para cualquiera.", en: "You will lose everything you've earned, and anyone can take your name.", de: "Du verlierst alles Erreichte, und dein Name wird für andere frei." },
        "borrar_boton": { es: "Borrar para siempre", en: "Delete forever", de: "Für immer löschen" },
        "sancion_suspendida": { es: "Cuenta suspendida hasta el {0}. Motivo: {1}. Mientras tanto puedes jugar sin conexión.", en: "Account suspended until {0}. Reason: {1}. Meanwhile you can play offline.", de: "Konto gesperrt bis {0}. Grund: {1}. Offline kannst du weiterspielen." },
        "sancion_siempre": { es: "Cuenta suspendida para siempre. Motivo: {0}. Puedes seguir jugando sin conexión.", en: "Account suspended permanently. Reason: {0}. You can still play offline.", de: "Konto dauerhaft gesperrt. Grund: {0}. Offline kannst du weiterspielen." },
        "moderacion_titulo": { es: "Aviso sobre tu cuenta", en: "About your account", de: "Hinweis zu deinem Konto" },
        "moderacion_aviso": { es: "Hemos revisado una denuncia sobre ti y tenía razón. Si se repite, suspenderemos tu cuenta.", en: "We reviewed a report about you and it was right. If it happens again, we'll suspend your account.", de: "Wir haben eine Meldung über dich geprüft, sie war berechtigt. Beim nächsten Mal sperren wir dein Konto." },
        "moderacion_foto": { es: "Hemos quitado tu foto. Puedes poner otra, pero si se repite suspenderemos tu cuenta.", en: "We removed your photo. You can set another one, but if it happens again we'll suspend your account.", de: "Wir haben dein Foto entfernt. Du kannst ein anderes wählen; beim nächsten Mal sperren wir dein Konto." },
        "moderacion_nombre": { es: "Hemos cambiado tu nombre: ahora es {0}. Puedes elegir otro en Cuenta.", en: "We changed your name: it's now {0}. You can choose another one in Account.", de: "Wir haben deinen Namen geändert: Er ist jetzt {0}. Unter Konto kannst du einen anderen wählen." },
        "moderacion_motivo": { es: "Motivo: {0}.", en: "Reason: {0}.", de: "Grund: {0}." },
        "error_no_hecho": { es: "No se ha podido hacer", en: "That didn't work", de: "Das hat nicht geklappt" },
        "error_denuncia": { es: "No se ha podido enviar la denuncia.", en: "The report couldn't be sent.", de: "Die Meldung konnte nicht gesendet werden." },
        "error_denuncia_limite": { es: "Has enviado muchas denuncias hoy. Prueba mañana.", en: "You've sent a lot of reports today. Try again tomorrow.", de: "Du hast heute viele Meldungen gesendet. Versuch es morgen wieder." },
        "error_denuncia_sin_foto": { es: "No tiene ninguna foto puesta.", en: "They don't have a photo.", de: "Die Person hat kein Foto." },
        "error_denuncia_no_existe": { es: "Esa denuncia ya está resuelta.", en: "That report is already resolved.", de: "Diese Meldung ist schon erledigt." },
        "error_admin_a_admin": { es: "No se puede suspender a quien administra.", en: "Administrators can't be suspended.", de: "Administratoren können nicht gesperrt werden." },
        "error_borrar_en_partida": { es: "Estás en una partida: termínala o sal de ella antes.", en: "You're in a game: finish or leave it first.", de: "Du bist in einer Partie: Beende oder verlasse sie zuerst." },
        "error_nombre_no_permitido": { es: "Ese nombre no se puede usar. Prueba con otro.", en: "That name isn't allowed. Try another one.", de: "Dieser Name ist nicht erlaubt. Versuch einen anderen." },
        // Bandeja de denuncias (solo administradores, PC).
        "admin_herramientas": { es: "Herramientas", en: "Tools", de: "Werkzeuge" },
        "admin_denuncias": { es: "Denuncias", en: "Reports", de: "Meldungen" },
        "admin_sin_denuncias": { es: "Nada por revisar.", en: "Nothing to review.", de: "Nichts zu prüfen." },
        "admin_denuncia_de": { es: "Denunciado por {0} · {1}", en: "Reported by {0} · {1}", de: "Gemeldet von {0} · {1}" },
        "admin_denuncia_antes": { es: "Sanciones anteriores: {0}", en: "Previous sanctions: {0}", de: "Frühere Maßnahmen: {0}" },
        "admin_descartar": { es: "Descartar", en: "Dismiss", de: "Verwerfen" },
        "admin_avisar": { es: "Avisar", en: "Warn", de: "Verwarnen" },
        "admin_quitar_foto": { es: "Quitar la foto", en: "Remove photo", de: "Foto entfernen" },
        "admin_cambiar_nombre": { es: "Cambiar su nombre", en: "Rename them", de: "Umbenennen" },
        "admin_suspender": { es: "Suspender", en: "Suspend", de: "Sperren" },
        "admin_1_dia": { es: "1 día", en: "1 day", de: "1 Tag" },
        "admin_7_dias": { es: "7 días", en: "7 days", de: "7 Tage" },
        "admin_30_dias": { es: "30 días", en: "30 days", de: "30 Tage" },
        "admin_siempre": { es: "Siempre", en: "Forever", de: "Für immer" },
        "admin_dicho_chat": { es: "A quien denuncia", en: "To whoever reported", de: "An die meldende Person" },
        "admin_dicho_mesa": { es: "En una mesa", en: "At a table", de: "An einem Tisch" },
        "admin_dicho_nada": { es: "No queda ningún mensaje guardado.", en: "No messages are left.", de: "Es sind keine Nachrichten gespeichert." },
        "admin_servidor_pestana": { es: "Servidor", en: "Server", de: "Server" },
        "admin_mesa_detalle": { es: "{0} jugando · mano {1} de {2}", en: "{0} playing · hand {1} of {2}", de: "{0} spielen · Hand {1} von {2}" },
        "admin_mesa_espera": { es: "{0} esperando a empezar", en: "{0} waiting to start", de: "{0} warten auf den Start" },
        "admin_sin_mesas": { es: "Ahora mismo no juega nadie.", en: "Nobody is playing right now.", de: "Gerade spielt niemand." },
        "admin_reinicio": { es: "Reiniciar el servidor", en: "Restart the server", de: "Server neu starten" },
        "admin_reinicio_desde": { es: "En marcha desde el {0}.", en: "Running since {0}.", de: "In Betrieb seit {0}." },
        "admin_reinicio_que_pasa": { es: "No se abren mesas nuevas y las que están jugando terminan tranquilas. Si alguna no ha acabado a la hora límite, se guarda al terminar la mano y podrán seguirla después.", en: "No new tables open and the ones playing finish in peace. Any table still going at the time limit is saved when its hand ends, and can be continued later.", de: "Es öffnen keine neuen Tische, und die laufenden spielen in Ruhe zu Ende. Wer beim Zeitlimit noch spielt, wird nach der Hand gespeichert und kann später weiterspielen." },
        "admin_reinicio_marcha": { es: "Esperando a que acaben", en: "Waiting for them to finish", de: "Warten, bis alle fertig sind" },
        "admin_reinicio_quedan": { es: "Mesas jugando: {0}", en: "Tables playing: {0}", de: "Spielende Tische: {0}" },
        "admin_reinicio_limite": { es: "Como muy tarde a las {0} ({1} min)", en: "At {0} at the latest ({1} min)", de: "Spätestens um {0} ({1} Min.)" },
        "admin_reinicio_guardando": { es: "Cada una se guarda al acabar su mano.", en: "Each one is saved when its hand ends.", de: "Jeder wird nach seiner Hand gespeichert." },
        "admin_reiniciando": { es: "Reiniciando", en: "Restarting", de: "Neustart läuft" },
        "admin_reiniciando_detalle": { es: "Vuelve en unos segundos.", en: "It'll be back in a few seconds.", de: "In ein paar Sekunden wieder da." },
        "admin_servidor_sin_respuesta": { es: "El servidor no contesta aquí. No hay conexión, o su versión es anterior y todavía no se puede reiniciar desde la app.", en: "The server isn't answering here. Either there's no connection, or it runs an older version that can't be restarted from the app yet.", de: "Der Server antwortet hier nicht. Entweder fehlt die Verbindung, oder er läuft mit einer älteren Version, die sich noch nicht aus der App neu starten lässt." },
        "admin_reinicio_esperar": { es: "Esperar como mucho", en: "Wait at most", de: "Höchstens warten" },
        "minutos": { es: "{0} min", en: "{0} min", de: "{0} Min." },
        "admin_reiniciar_al_acabar": { es: "Reiniciar cuando acaben", en: "Restart when they finish", de: "Neu starten, wenn alle fertig sind" },
        "admin_reiniciar": { es: "Reiniciar", en: "Restart", de: "Neu starten" },
        "admin_reinicio_cancelar": { es: "Dejarlo estar", en: "Call it off", de: "Abbrechen" },
        "admin_reinicio_ya": { es: "Guardar y reiniciar ya", en: "Save and restart now", de: "Speichern und jetzt neu starten" },
        "admin_suspendidas": { es: "Suspendidas", en: "Suspended", de: "Gesperrt" },
        "admin_suspender_alguien": { es: "Suspender a alguien", en: "Suspend someone", de: "Jemanden sperren" },
        "admin_suspender_por_nombre": { es: "Por su nombre, sin denuncia", en: "By name, without a report", de: "Per Name, ohne Meldung" },
        "admin_suspendida_hasta": { es: "Suspendida hasta el {0}", en: "Suspended until {0}", de: "Gesperrt bis {0}" },
        "admin_suspendida_siempre": { es: "Suspendida para siempre", en: "Suspended permanently", de: "Dauerhaft gesperrt" },
        "admin_suspendida_desde": { es: "Desde el {0}", en: "Since {0}", de: "Seit {0}" },
        "admin_nuevo_plazo": { es: "Otro plazo, a contar desde hoy", en: "New length, starting today", de: "Neue Dauer, ab heute" },
        "admin_cambiar_plazo": { es: "Cambiar plazo", en: "Change length", de: "Dauer ändern" },
        "admin_levantar": { es: "Levantar la suspensión", en: "Lift the suspension", de: "Sperre aufheben" },
        // PopupPerfilJugador.qml
        "portada_cargando": { es: "Cargando…", en: "Loading…", de: "Wird geladen…" },
        "texto_cargando_perfil": { es: "Cargando perfil...", en: "Loading profile...", de: "Profil wird geladen..." },
        "texto_jugador_no_existe": {
            es: "Ese jugador ya no existe.", en: "That player no longer exists.",
            de: "Dieser Spieler existiert nicht mehr."
        },
        "etiqueta_logros_porcentaje": {
            es: "{0} / {1} logros ({2}%)", en: "{0} / {1} achievements ({2}%)", de: "{0} / {1} Erfolge ({2}%)"
        },
        // Distinto de stat_partidas_oficiales_ganadas (Cuenta) -- este
        // popup de perfil AJENO nunca recibió el cambio de etiqueta
        // pedido para el propio (ver docs/plan-idiomas.md), así que
        // conserva su texto real tal cual, sin renombrarlo de más.
        "stat_partidas_ganadas": { es: "Partidas ganadas", en: "Games won", de: "Gewonnene Partien" },
        "texto_sin_estadisticas_ajenas": {
            es: "Todavía no tiene estadísticas registradas.", en: "Doesn't have any statistics recorded yet.",
            de: "Hat noch keine Statistiken erfasst."
        },
        // PopupInvitarAmigos.qml
        "titulo_invitar_sala": { es: "Invitar a la sala", en: "Invite to the room", de: "In den Raum einladen" },
        "vacio_amigos_conectados": {
            es: "Ninguno de tus amigos está conectado ahora mismo.",
            en: "None of your friends are online right now.",
            de: "Gerade ist keiner deiner Freunde online."
        },
        "boton_invitar": { es: "Invitar", en: "Invite", de: "Einladen" },
        "invitacion_enviada": { es: "Invitación enviada.", en: "Invitation sent.", de: "Einladung gesendet." },
        // BannerInvitacionSala.qml
        "etiqueta_invitacion_sala": {
            es: "{0} te invitó a su sala", en: "{0} invited you to their room", de: "{0} hat dich zu seinem Raum eingeladen"
        },
        "boton_descartar": { es: "Descartar", en: "Dismiss", de: "Verwerfen" },
        // BannerVersionNueva.qml
        "etiqueta_version_nueva_banner": {
            es: "Hay una versión nueva disponible (v{0})", en: "A new version is available (v{0})",
            de: "Eine neue Version ist verfügbar (v{0})"
        },
        "boton_ver": { es: "Ver", en: "View", de: "Ansehen" },
        // Solo qml-mobile/ -- pista de scroll del overlay de showdown.
        "texto_mas_abajo": { es: "más abajo", en: "more below", de: "weiter unten" },
        // CajonPartida.qml -- solo qml-mobile/ (el cajón de pestañas que
        // sustituye la barra de acciones + PanelLateral de escritorio).
        "tab_turno": { es: "Turno", en: "Turn", de: "Zug" },
        "tab_cartas": { es: "Cartas", en: "Cards", de: "Karten" },
        "tab_estimacion": { es: "Estim.", en: "Est.", de: "Sch." },
        "titulo_tus_cartas": { es: "TUS CARTAS", en: "YOUR CARDS", de: "DEINE KARTEN" },
        "etiqueta_turno_de": { es: "Turno de {0}", en: "{0}'s turn", de: "{0} ist am Zug" },
        "etiqueta_ronda_mano": {
            es: "{0} · Mano {1} / {2}", en: "{0} · Hand {1} / {2}", de: "{0} · Hand {1} / {2}"
        },
        // Sin el punto medio de boton_igualar (escritorio) -- versión más
        // compacta para el botón estrecho del cajón móvil.
        "boton_igualar_movil": { es: "Igualar {0}", en: "Call {0}", de: "Mitgehen {0}" },
        "texto_sin_fichas_corto": { es: "Sin fichas", en: "Out of chips", de: "Keine Chips mehr" },
        "texto_enviada_corta": { es: "Enviada…", en: "Sent…", de: "Gesendet…" },
        // SelectorNumerico.qml -- solo qml-mobile/ (stepper de subida/manos extra).
        "etiqueta_valor_exacto": { es: "Valor exacto", en: "Exact value", de: "Genauer Wert" },

        // ── Pantalla Fin (resultado de la partida) ──────────────────────────
        "titulo_partida_guardada": { es: "PARTIDA GUARDADA", en: "GAME SAVED", de: "PARTIE GESPEICHERT" },
        "titulo_partida_finalizada": { es: "PARTIDA FINALIZADA", en: "GAME OVER", de: "PARTIE BEENDET" },
        "etiqueta_ganador": { es: "Ganador", en: "Winner", de: "Gewinner" },
        "etiqueta_fichas": { es: "{0} fichas", en: "{0} chips", de: "{0} Chips" },
        "texto_fin_por_limite": {
            es: "Se alcanzó el límite de manos.", en: "The hand limit was reached.",
            de: "Das Handlimit wurde erreicht."
        },
        "texto_fin_por_eliminacion": {
            es: "El resto de jugadores ha quedado eliminado.", en: "The rest of the players have been eliminated.",
            de: "Die übrigen Spieler wurden eliminiert."
        },
        "etiqueta_manos_disputadas": {
            es: "Manos disputadas: {0}", en: "Hands played: {0}", de: "Gespielte Hände: {0}"
        },
        "titulo_mejor_mano_partida": {
            es: "MEJOR MANO DE LA PARTIDA", en: "BEST HAND OF THE GAME", de: "BESTE HAND DER PARTIE"
        },
        "texto_sigue_en_juego": { es: "Sigue en juego", en: "Still in the game", de: "Noch im Spiel" },
        "etiqueta_mano_numero": { es: "Mano {0}", en: "Hand {0}", de: "Hand {0}" },
        "texto_host_puede_continuar": {
            es: "El Host puede continuar la partida desde sus partidas guardadas.",
            en: "The Host can continue the game from their saved games.",
            de: "Der Host kann die Partie über seine gespeicherten Partien fortsetzen."
        },
        "boton_volver_a_salas": { es: "Volver a salas", en: "Back to rooms", de: "Zurück zu den Räumen" },

        // ── Pantalla CrearSala ───────────────────────────────────────────────
        "titulo_partida_local_seccion": {
            es: "PARTIDA LOCAL", en: "LOCAL GAME", de: "LOKALES SPIEL"
        },
        "etiqueta_numero_bots": {
            es: "Número de bots (rivales)", en: "Number of bots (opponents)", de: "Anzahl Bots (Gegner)"
        },
        "titulo_seccion_sala": { es: "SALA", en: "ROOM", de: "RAUM" },
        "placeholder_nombre_sala": {
            es: "Nombre de la sala", en: "Room name", de: "Raumname"
        },
        "etiqueta_sala_publica": { es: "Sala pública", en: "Public room", de: "Öffentlicher Raum" },
        "etiqueta_tamano_sala": {
            es: "Tamaño de sala (asientos totales, máx. 9)",
            en: "Room size (total seats, max. 9)",
            de: "Raumgröße (Plätze insgesamt, max. 9)"
        },
        "etiqueta_rellenar_bots": {
            es: "Rellenar con bots los asientos vacíos", en: "Fill empty seats with bots",
            de: "Leere Plätze mit Bots auffüllen"
        },
        "texto_ayuda_rellenar_bots": {
            es: "Si faltan humanos al arrancar (o alguien se va con fichas), un bot ocupa el asiento en vez de perderlo o repartir sus fichas.",
            en: "If there aren't enough humans at the start (or someone leaves with chips), a bot takes the seat instead of losing it or splitting the chips.",
            de: "Fehlen beim Start Menschen (oder verlässt jemand das Spiel mit Chips), übernimmt ein Bot den Platz, statt ihn zu verlieren oder die Chips aufzuteilen."
        },
        "etiqueta_abierta_tras_iniciar": {
            es: "Abierta tras iniciar", en: "Open after starting", de: "Offen nach dem Start"
        },
        "texto_ayuda_abierta_tras_iniciar": {
            es: "Con esto activo, cualquier asiento ocupado por un bot se puede sustituir por un jugador nuevo en cualquier momento de la partida.",
            en: "With this on, any seat occupied by a bot can be replaced by a new player at any point in the game.",
            de: "Ist dies aktiv, kann jeder von einem Bot besetzte Platz jederzeit während der Partie von einem neuen Spieler übernommen werden."
        },
        "titulo_seccion_reglas_apuesta": {
            es: "REGLAS DE APUESTA", en: "BETTING RULES", de: "SETZREGELN"
        },
        "etiqueta_dificultad_bots": { es: "Dificultad de bots", en: "Bot difficulty", de: "Bot-Schwierigkeit" },
        "dificultad_facil": { es: "Fácil", en: "Easy", de: "Leicht" },
        "dificultad_normal": { es: "Normal", en: "Normal", de: "Normal" },
        "dificultad_experto": { es: "Experto", en: "Expert", de: "Experte" },
        "etiqueta_bots_ia": {
            es: "Bots con IA (experimental)", en: "AI bots (experimental)", de: "KI-Bots (experimentell)"
        },
        "texto_ayuda_bots_ia": {
            es: "Prototipo: los bots de esta sala deciden su jugada llamando a una IA externa en vez del motor local. Necesita que el servidor tenga configurada una clave de API; si falla, cae automáticamente al motor normal.",
            en: "Prototype: bots in this room decide their move by calling an external AI instead of the local engine. Requires the server to have an API key configured; if it fails, it automatically falls back to the normal engine.",
            de: "Prototyp: Bots in diesem Raum entscheiden ihren Zug über eine externe KI statt über die lokale Engine. Der Server benötigt einen konfigurierten API-Schlüssel; bei einem Fehler wird automatisch auf die normale Engine zurückgegriffen."
        },
        "etiqueta_monte_fijo": { es: "Cantidad fija por raise", en: "Fixed raise amount", de: "Fester Erhöhungsbetrag" },
        "etiqueta_min_raise_obligatorio": {
            es: "Min-raise obligatorio", en: "Mandatory min-raise", de: "Mindest-Erhöhung Pflicht"
        },
        "etiqueta_permitir_recompra": {
            es: "Permitir recompra al quedarse sin fichas", en: "Allow rebuy when out of chips",
            de: "Rebuy erlauben, wenn keine Chips mehr vorhanden sind"
        },
        "titulo_seccion_partida": { es: "PARTIDA", en: "GAME", de: "PARTIE" },
        "etiqueta_numero_manos": { es: "Número de manos", en: "Number of hands", de: "Anzahl Hände" },
        "etiqueta_preguntar_extension": {
            es: "Preguntar si extender al llegar al límite de manos",
            en: "Ask whether to extend when the hand limit is reached",
            de: "Beim Erreichen des Handlimits nach Verlängerung fragen"
        },
        "etiqueta_ciega_grande": { es: "Ciega grande", en: "Big blind", de: "Big Blind" },
        "etiqueta_saldo_inicial": { es: "Saldo inicial", en: "Starting stack", de: "Startguthaben" },
        "boton_empezar_partida": { es: "Empezar partida", en: "Start game", de: "Partie starten" },
        // Solo qml-mobile/: dos etiquetas más cortas que su equivalente de
        // escritorio, sin "totales"/"de manos" -- caben mejor en la
        // columna estrecha del formulario móvil.
        "etiqueta_tamano_sala_movil": {
            es: "Tamaño de sala (asientos, máx. 9)", en: "Room size (seats, max. 9)",
            de: "Raumgröße (Plätze, max. 9)"
        },
        "etiqueta_temporizador_voto": {
            es: "Temporizador entre manos (si nadie vota en 60 s, la partida sigue sola)",
            en: "Timer between hands (if nobody votes within 60 s, the game continues)",
            de: "Timer zwischen den Händen (stimmt niemand innerhalb von 60 s ab, geht es weiter)"
        },
        "etiqueta_preguntar_extension_movil": {
            es: "Preguntar si extender al llegar al límite",
            en: "Ask whether to extend when the limit is reached",
            de: "Beim Erreichen des Limits nach Verlängerung fragen"
        },
        // Solo qml-mobile/ -- CampoEmergente para el nombre propio (guest)
        // y para renombrar una partida guardada.
        "etiqueta_tu_nombre": { es: "Tu nombre", en: "Your name", de: "Dein Name" },
        "etiqueta_nuevo_nombre": { es: "Nuevo nombre", en: "New name", de: "Neuer Name" },
        // Nombre de la tarjeta sintética "la baraja entera" en el
        // catálogo de la Tienda (los dos árboles) -- ver esCartaBaraja().
        "nombre_carta_baraja": { es: "Carta de póker", en: "Poker card", de: "Pokerkarte" },
        // Prefijo del nombre de invitado generado al azar ("Invitado42891")
        // -- sin dependencias en C++/otro QML que busquen este texto
        // literal, seguro de traducir sin más (los dos árboles).
        "prefijo_invitado": { es: "Invitado", en: "Guest", de: "Gast" },
        // Prefijo de mensajeErrorConexion cuando NetworkClient manda un
        // error de conexión genérico (onError) -- el resto del mensaje
        // sigue viniendo en español fijo del servidor (ver el punto 3 de
        // docs/plan-idiomas.md), esto solo traduce la palabra "Error:".
        "prefijo_error": { es: "Error: ", en: "Error: ", de: "Fehler: " },
        "boton_renombrar": { es: "Renombrar", en: "Rename", de: "Umbenennen" },
        "boton_borrar": { es: "Borrar", en: "Delete", de: "Löschen" },

        // ── Errores genéricos de red (NetworkClient.hpp) ────────────────────
        "error_conexion_timeout": {
            es: "El servidor no respondió a tiempo. Inténtalo de nuevo.",
            en: "The server didn't answer in time. Please try again.",
            de: "Der Server hat nicht rechtzeitig geantwortet. Bitte versuche es erneut."
        },
        // Distinto del de arriba a propósito (NetworkClient::FalloEfimero): este
        // es "no hay red", que el jugador arregla mirando su conexión, no
        // reintentando. Antes los dos casos daban el mismo mensaje.
        "error_sin_red": {
            es: "Sin conexión. Comprueba tu red e inténtalo de nuevo.",
            en: "No connection. Check your network and try again.",
            de: "Keine Verbindung. Prüfe dein Netzwerk und versuche es erneut."
        },

        // ── Torneos > Solitario: reclamarRecompensaReto (AccountManager.cpp) --
        // primer ejemplo real de "el servidor manda claves, el cliente
        // traduce" (ver docs/plan-idiomas.md) -- estas claves son las que
        // ahora manda el servidor en vez de la frase ya hecha.
        "error_sesion_invalida": {
            es: "Sesión no válida.", en: "Invalid session.", de: "Ungültige Sitzung."
        },
        "error_reto_no_existe": {
            es: "Ese reto no existe.", en: "That challenge doesn't exist.",
            de: "Diese Herausforderung gibt es nicht."
        },
        "error_reto_orden": {
            es: "Completa antes el reto anterior de la escalera.",
            en: "Complete the previous challenge in the ladder first.",
            de: "Schließe zuerst die vorherige Herausforderung der Leiter ab."
        },
        "error_reto_ya_reclamado": {
            es: "Ya reclamaste este reto.", en: "You already claimed this challenge.",
            de: "Du hast diese Herausforderung bereits eingelöst."
        },
        "reto_reclamado_treboles": {
            es: "+{0} Tréboles.", en: "+{0} Clovers.", de: "+{0} Kleeblätter."
        },

        // ── Mensajes de error/aviso que el servidor mandaba en prosa fija
        // (AccountManager.cpp/src/server/main.cpp), terminando docs/plan-idiomas.md
        // "Lo que falta" punto 2 (2026-09-15). Mismo criterio que el reto de
        // arriba: el servidor manda la CLAVE, el cliente la traduce -- ya
        // envuelto en Idioma.t()/resolverMensajeServidor() en todos los
        // sitios donde se muestran (mensajeErrorLogin, mensajeErrorSocial,
        // mensajeTienda, mensajeErrorConexion), así que no hizo falta tocar
        // QML aparte de esas envolturas. Las 3 con "{0}" llevan un dato que
        // el servidor no puede convertir a clave (nivel mínimo, lista de
        // nombres, texto de excepción) -- viajan como "clave:valor"
        // (resolverMensajeServidor() las separa y llama a tf()).
        "error_usuario_existente": {
            es: "Ese nombre de usuario ya existe.", en: "That username already exists.",
            de: "Dieser Benutzername existiert bereits."
        },
        "error_login_incorrecto": {
            es: "Usuario o contraseña incorrectos.", en: "Incorrect username or password.",
            de: "Falscher Benutzername oder falsches Passwort."
        },
        "error_sesion_caducada": {
            es: "Sesión caducada, inicia sesión de nuevo.", en: "Session expired, please log in again.",
            de: "Sitzung abgelaufen, bitte melde dich erneut an."
        },
        "error_password_actual_incorrecta": {
            es: "La contraseña actual no es correcta.", en: "The current password is incorrect.",
            de: "Das aktuelle Passwort ist falsch."
        },
        "error_usuario_no_existe": {
            es: "Ese usuario no existe.", en: "That user doesn't exist.", de: "Diesen Benutzer gibt es nicht."
        },
        "error_solicitud_a_ti_mismo": {
            es: "No puedes enviarte una solicitud a ti mismo.",
            en: "You can't send a request to yourself.",
            de: "Du kannst dir selbst keine Anfrage schicken."
        },
        "error_ya_sois_amigos": {
            es: "Ya sois amigos.", en: "You're already friends.", de: "Ihr seid bereits befreundet."
        },
        "error_solicitud_pendiente": {
            es: "Ya hay una solicitud pendiente con ese jugador.",
            en: "There's already a pending request with that player.",
            de: "Es gibt bereits eine ausstehende Anfrage mit diesem Spieler."
        },
        "error_solicitud_no_existe": {
            es: "Esa solicitud ya no existe.", en: "That request no longer exists.",
            de: "Diese Anfrage existiert nicht mehr."
        },
        "error_solicitud_ajena": {
            es: "Esa solicitud no es tuya.", en: "That request isn't yours.",
            de: "Diese Anfrage gehört dir nicht."
        },
        "error_mensaje_a_ti_mismo": {
            es: "No puedes enviarte un mensaje a ti mismo.",
            en: "You can't send a message to yourself.",
            de: "Du kannst dir selbst keine Nachricht schicken."
        },
        "error_mensaje_vacio": {
            es: "El mensaje no puede estar vacío.", en: "The message can't be empty.",
            de: "Die Nachricht darf nicht leer sein."
        },
        "error_mensaje_muy_largo": {
            es: "El mensaje es demasiado largo (máximo 1000 caracteres).",
            en: "The message is too long (1000 characters max).",
            de: "Die Nachricht ist zu lang (maximal 1000 Zeichen)."
        },
        "error_solo_amigos": {
            es: "Solo puedes escribir a tus amigos.", en: "You can only write to your friends.",
            de: "Du kannst nur deinen Freunden schreiben."
        },
        "error_sin_estadisticas": {
            es: "La cuenta no tiene estadísticas todavía.", en: "The account has no statistics yet.",
            de: "Das Konto hat noch keine Statistiken."
        },
        "aviso_xp_offline_recortado": {
            es: "Parte del XP sin conexión no se ha acreditado (límite por tiempo de juego).",
            en: "Some of your offline XP wasn't credited (limited by play time).",
            de: "Ein Teil deiner Offline-XP wurde nicht gutgeschrieben (durch die Spielzeit begrenzt)."
        },
        "aviso_progreso_offline_recortado": {
            es: "Parte del progreso sin conexión no se ha acreditado (límite por tiempo de juego).",
            en: "Some of your offline progress wasn't credited (limited by play time).",
            de: "Ein Teil deines Offline-Fortschritts wurde nicht gutgeschrieben (durch die Spielzeit begrenzt)."
        },
        "error_objeto_no_existe": {
            es: "Ese objeto no existe.", en: "That item doesn't exist.", de: "Dieses Objekt gibt es nicht."
        },
        "error_objeto_de_logro": {
            es: "Ese objeto no se compra -- se consigue con un logro.",
            en: "That item can't be bought -- it's earned through an achievement.",
            de: "Dieses Objekt kann nicht gekauft werden -- man erhält es durch eine Errungenschaft."
        },
        "error_ya_tienes_objeto": {
            es: "Ya tienes ese objeto.", en: "You already have that item.", de: "Du hast dieses Objekt bereits."
        },
        "error_cuenta_sin_estadisticas": {
            es: "Cuenta sin estadísticas -- inténtalo de nuevo.",
            en: "Account has no statistics -- try again.",
            de: "Konto ohne Statistiken -- versuche es erneut."
        },
        "error_marco_no_desbloqueado": {
            es: "Gana una partida (vale contra bots) para desbloquear accesorios de marco.",
            en: "Win a game (against bots counts) to unlock frame accessories.",
            de: "Gewinne eine Partie (auch gegen Bots), um Rahmen-Zubehör freizuschalten."
        },
        "error_nivel_insuficiente": {
            es: "Necesitas nivel {0} para este objeto.", en: "You need level {0} for this item.",
            de: "Du brauchst Level {0} für dieses Objekt."
        },
        "error_treboles_insuficientes": {
            es: "No tienes suficientes Tréboles.", en: "You don't have enough Clovers.",
            de: "Du hast nicht genug Kleeblätter."
        },
        "error_slot_invalido": {
            es: "Slot no válido.", en: "Invalid slot.", de: "Ungültiger Slot."
        },
        "error_hueco_sin_acabado": {
            es: "Ese hueco no lleva acabado.", en: "That slot doesn't take a finish.",
            de: "Dieser Slot hat keine Oberfläche."
        },
        "error_acabado_invalido": {
            es: "Acabado no válido.", en: "Invalid finish.", de: "Ungültige Oberfläche."
        },
        "error_objeto_no_encaja": {
            es: "Ese objeto no encaja en ese hueco.", en: "That item doesn't fit in that slot.",
            de: "Dieses Objekt passt nicht in diesen Slot."
        },
        "error_no_tienes_objeto": {
            es: "No tienes ese objeto.", en: "You don't have that item.", de: "Du hast dieses Objekt nicht."
        },
        "error_acabado_marco_no_tienes": {
            es: "Ese acabado es de un marco que todavía no tienes.",
            en: "That finish belongs to a frame you don't have yet.",
            de: "Diese Oberfläche gehört zu einem Rahmen, den du noch nicht hast."
        },
        "error_admin_sin_permiso": {
            es: "No tienes permiso de administrador.", en: "You don't have administrator permission.",
            de: "Du hast keine Administratorberechtigung."
        },
        "error_codigo_no_valido": {
            es: "Ese código no es ni un marco, ni un logro, ni un objeto de tienda.",
            en: "That code is neither a frame, an achievement, nor a shop item.",
            de: "Dieser Code ist weder ein Rahmen, eine Errungenschaft noch ein Shop-Objekt."
        },
        "error_admin_fabricar_fallo": {
            es: "No se pudo crear ninguna cuenta de prueba.",
            en: "Couldn't create any test accounts.",
            de: "Es konnten keine Testkonten erstellt werden."
        },
        "error_nombre_en_uso_sala": {
            es: "Ese nombre ya está en uso en esta sala. Elige otro.",
            en: "That name is already in use in this room. Choose another one.",
            de: "Dieser Name wird in diesem Raum bereits verwendet. Wähle einen anderen."
        },
        "error_nombre_no_reconocido_guardada": {
            es: "Nombre no reconocido en la partida guardada. Esperados: {0}",
            en: "Name not recognized in the saved game. Expected: {0}",
            de: "Name in der gespeicherten Partie nicht erkannt. Erwartet: {0}"
        },
        "aviso_en_espera_proxima_mano": {
            es: "Te sentarás en cuanto empiece la próxima mano.",
            en: "You'll take a seat as soon as the next hand starts.",
            de: "Du setzt dich, sobald die nächste Hand beginnt."
        },
        "error_sala_no_disponible": {
            es: "La sala no existe, está llena o no admite más jugadores.",
            en: "The room doesn't exist, is full, or isn't accepting more players.",
            de: "Der Raum existiert nicht, ist voll oder nimmt keine weiteren Spieler mehr auf."
        },
        "error_partida_ajena": {
            es: "Esa partida guardada no te pertenece.", en: "That saved game doesn't belong to you.",
            de: "Diese gespeicherte Partie gehört dir nicht."
        },
        "error_cargar_partida": {
            es: "No se pudo cargar la partida: {0}", en: "Couldn't load the game: {0}",
            de: "Die Partie konnte nicht geladen werden: {0}"
        },
        "error_exportar_sin_permiso": {
            es: "No tienes permiso para exportar estadísticas.",
            en: "You don't have permission to export statistics.",
            de: "Du hast keine Berechtigung, Statistiken zu exportieren."
        },
        "error_exportar_escritura": {
            es: "No se pudo escribir el fichero en el servidor.",
            en: "Couldn't write the file on the server.",
            de: "Die Datei konnte nicht auf dem Server geschrieben werden."
        },
        "error_partida_ya_no_existe": {
            es: "La partida ya no existe: terminó mientras estabas desconectado.",
            en: "The game no longer exists: it ended while you were disconnected.",
            de: "Die Partie existiert nicht mehr: sie endete, während du getrennt warst."
        },
        // Ver el comentario gemelo en qml/Idioma.qml (2026-09-30, bug real).
        "error_ya_no_estas_en_partida": {
            es: "Ya no tienes sitio en esa partida: te expulsó por no volver a tiempo. Sigue en marcha sin ti.",
            en: "You no longer have a seat in that game: you were removed for not returning in time. It's still going on without you.",
            de: "Du hast keinen Platz mehr in dieser Partie: du wurdest entfernt, weil du nicht rechtzeitig zurückgekehrt bist. Sie läuft ohne dich weiter."
        },
        "error_conexion_perdida": {
            es: "Se perdió la conexión con el servidor.", en: "Connection to the server was lost.",
            de: "Die Verbindung zum Server wurde unterbrochen."
        },
        // Avisos de votación de fin de mano/extensión de partida -- mismo
        // barrido, encontrados al comprobar cada sitio que muestra un
        // "mensaje" de servidor sin envolver. "_offline" son la variante
        // (más corta, sin servidor real detrás) de LocalGameObserver.hpp --
        // divergen a propósito del texto online, no se unificó la
        // redacción al convertir a clave, solo se tradujo tal cual estaba.
        "error_nombre_invalido": {
            es: "Nombre inválido.", en: "Invalid name.", de: "Ungültiger Name."
        },
        "error_sala_llena": {
            es: "La sala ya no admite más jugadores.", en: "The room isn't accepting more players.",
            de: "Der Raum nimmt keine weiteren Spieler mehr auf."
        },
        "aviso_esperar_voto_extension": {
            es: "Se ha alcanzado el límite de manos establecido para esta partida. ¿Quieres continuar jugando? Hace falta que todos los jugadores acepten para extenderla.",
            en: "This game's hand limit has been reached. Do you want to keep playing? Every player needs to agree to extend it.",
            de: "Das Handlimit dieser Partie wurde erreicht. Möchtest du weiterspielen? Alle Spieler müssen zustimmen, um zu verlängern."
        },
        "aviso_esperando_eleccion_manos": {
            es: "Todos los jugadores han aceptado continuar. Esperando a que {0} elija cuántas manos más se jugarán.",
            en: "Everyone agreed to continue. Waiting for {0} to choose how many more hands to play.",
            de: "Alle haben zugestimmt weiterzuspielen. Warte, bis {0} auswählt, wie viele Hände noch gespielt werden."
        },
        "aviso_elegir_manos_extra": {
            es: "Todos los jugadores han aceptado continuar. ¿Cuántas manos más quieres añadir?",
            en: "Everyone agreed to continue. How many more hands do you want to add?",
            de: "Alle haben zugestimmt weiterzuspielen. Wie viele Hände möchtest du noch hinzufügen?"
        },
        "aviso_abandonaste": {
            es: "Abandonaste la partida. Tus fichas se reparten.",
            en: "You left the game. Your chips are being distributed.",
            de: "Du hast die Partie verlassen. Deine Chips werden verteilt."
        },
        "aviso_esperar_voto_extension_offline": {
            es: "¿Quieres seguir jugando más allá del límite de manos?",
            en: "Do you want to keep playing past the hand limit?",
            de: "Möchtest du über das Handlimit hinaus weiterspielen?"
        },
        "aviso_elegir_manos_extra_offline": {
            es: "¿Cuántas manos más quieres añadir?", en: "How many more hands do you want to add?",
            de: "Wie viele Hände möchtest du noch hinzufügen?"
        },
        "aviso_abandonaste_offline": {
            es: "Abandonaste la partida.", en: "You left the game.", de: "Du hast die Partie verlassen."
        },

        // ── Catálogo de logros y tienda (dato del SERVIDOR, ver
        // AccountManager.cpp::kCatalogoLogros/semillaTienda) -- claves por
        // "codigo", no envueltas por t()/tf() directamente: se resuelven
        // con nombreLogroLocalizado()/descripcionLogroLocalizado()/
        // nombreObjetoLocalizado() (Main.qml, los dos árboles), que caen
        // de vuelta al texto en español que manda el servidor si el
        // "codigo" no tiene fila aquí -- así un objeto/logro nuevo en el
        // servidor se ve en español hasta traducirlo aquí, nunca roto. La
        // localización se aplica UNA VEZ, al llegar onLogrosActualizados/
        // onTiendaActualizada -- si cambias de idioma con el catálogo ya
        // cargado, hace falta volver a pedirlo (entrar de nuevo en
        // Cuenta/Tienda) para que se re-resuelva, ver docs/plan-idiomas.md.
        "logro_primera_sangre_nombre": { es: "Primera sangre", en: "First Blood", de: "Erstes Blut" },
        "logro_primera_sangre_descripcion": {
            es: "Gana tu primera partida oficial.", en: "Win your first official game.",
            de: "Gewinne deine erste offizielle Partie."
        },
        "logro_trasnochador_nombre": { es: "Trasnochador", en: "Night Owl", de: "Nachtschwärmer" },
        "logro_trasnochador_descripcion": {
            es: "Termina una partida después de medianoche.", en: "Finish a game after midnight.",
            de: "Beende eine Partie nach Mitternacht."
        },
        "logro_club_de_los_cien_nombre": { es: "Club de los Cien", en: "Century Club", de: "Klub der Hundert" },
        "logro_club_de_los_cien_descripcion": {
            es: "Juega 100 manos en total.", en: "Play 100 hands in total.",
            de: "Spiele insgesamt 100 Hände."
        },
        "logro_manos_de_hierro_nombre": { es: "Manos de Hierro", en: "Iron Hands", de: "Eiserne Hände" },
        "logro_manos_de_hierro_descripcion": {
            es: "Gana 5 manos oficiales seguidas sin retirarte.",
            en: "Win 5 official hands in a row without folding.",
            de: "Gewinne 5 offizielle Hände in Folge, ohne auszusteigen."
        },
        "logro_circulo_cerrado_nombre": { es: "Círculo cerrado", en: "Inner Circle", de: "Geschlossener Kreis" },
        "logro_circulo_cerrado_descripcion": {
            es: "Juega una partida oficial con 4 o más amigos a la vez en tu mesa.",
            en: "Play an official game with 4 or more friends at your table at once.",
            de: "Spiele eine offizielle Partie mit 4 oder mehr Freunden gleichzeitig an deinem Tisch."
        },
        "logro_el_farolero_nombre": { es: "El Farolero", en: "The Bluffer", de: "Der Bluffer" },
        "logro_el_farolero_descripcion": {
            es: "Gana un bote sin showdown 15 veces.", en: "Win a pot without a showdown 15 times.",
            de: "Gewinne 15-mal einen Pot ohne Showdown."
        },
        "logro_el_fenix_nombre": { es: "El Fénix", en: "The Phoenix", de: "Der Phönix" },
        "logro_el_fenix_descripcion": {
            es: "Gana una mano tras entrar en ella con menos del 10% de tu stack inicial en juego.",
            en: "Win a hand after entering it with less than 10% of your starting stack in play.",
            de: "Gewinne eine Hand, nachdem du mit weniger als 10 % deines Startstacks eingestiegen bist."
        },
        "logro_la_corona_nombre": { es: "La Corona", en: "The Crown", de: "Die Krone" },
        "logro_la_corona_descripcion": {
            es: "Muestra una escalera real en un showdown.", en: "Show a royal flush at a showdown.",
            de: "Zeige einen Royal Flush bei einem Showdown."
        },
        "logro_escalera_color_nombre": { es: "Escalera de Color", en: "Straight Flush", de: "Straight Flush" },
        "logro_escalera_color_descripcion": {
            es: "Muestra una escalera de color en un showdown.", en: "Show a straight flush at a showdown.",
            de: "Zeige einen Straight Flush bei einem Showdown."
        },
        "logro_poker_ases_nombre": { es: "Póker de Ases", en: "Quad Aces", de: "Vierling Asse" },
        "logro_poker_ases_descripcion": {
            es: "Consigue un póker de ases en un showdown.", en: "Get four of a kind aces at a showdown.",
            de: "Erziele einen Vierling Asse bei einem Showdown."
        },
        "logro_barrida_total_nombre": { es: "Rey de la Mesa", en: "King of the Table", de: "König des Tisches" },
        "logro_barrida_total_descripcion": {
            es: "Gana una partida quedándote con todas las fichas de la mesa.",
            en: "Win a game by taking every chip at the table.",
            de: "Gewinne eine Partie, indem du alle Chips am Tisch einsammelst."
        },
        "logro_centurion_nombre": { es: "Centurión", en: "Centurion", de: "Zenturio" },
        "logro_centurion_descripcion": {
            es: "Gana 100 manos en total.", en: "Win 100 hands in total.", de: "Gewinne insgesamt 100 Hände."
        },
        // Bloque cosmético rápido (2026-10-01): tres "harder" + dos
        // "negativos" (logros de humor, pedido explícito del usuario).
        "logro_milenario_nombre": { es: "Milenario", en: "Millennial", de: "Millenar" },
        "logro_milenario_descripcion": {
            es: "Juega 1000 manos en total.", en: "Play 1000 hands in total.", de: "Spiele insgesamt 1000 Hände."
        },
        "logro_racha_invencible_nombre": { es: "Racha invencible", en: "Invincible Streak", de: "Unbesiegbare Serie" },
        "logro_racha_invencible_descripcion": {
            es: "Gana 10 manos oficiales seguidas sin retirarte.",
            en: "Win 10 official hands in a row without folding.",
            de: "Gewinne 10 offizielle Hände in Folge, ohne zu passen."
        },
        "logro_racha_faroles_nombre": { es: "Racha de faroles", en: "Bluffing Streak", de: "Bluff-Serie" },
        "logro_racha_faroles_descripcion": {
            es: "Gana 10 manos oficiales seguidas sin llegar a showdown.",
            en: "Win 10 official hands in a row without reaching showdown.",
            de: "Gewinne 10 offizielle Hände in Folge, ohne dass es zum Showdown kommt."
        },
        "logro_cobarde_detectado_nombre": { es: "Cobarde detectado", en: "Coward Detected", de: "Feigling entdeckt" },
        "logro_cobarde_detectado_descripcion": {
            es: "Retírate (fold) 200 veces en total.",
            en: "Fold 200 times in total.",
            de: "Passe insgesamt 200 Mal."
        },
        "logro_se_fue_por_tabaco_nombre": { es: "Se fue por tabaco", en: "Gone for Smokes", de: "Zigaretten holen gegangen" },
        "logro_se_fue_por_tabaco_descripcion": {
            es: "Abandona 10 partidas oficiales sin volver.",
            en: "Abandon 10 official games without returning.",
            de: "Verlasse 10 offizielle Partien, ohne zurückzukehren."
        },
        "logro_reto_solitario_1_nombre": { es: "Aprendiz de mesa", en: "Table Apprentice", de: "Tischlehrling" },
        "logro_reto_solitario_1_descripcion": {
            es: "Gana el primer reto de Torneos Solitario (2 bots, fácil).",
            en: "Win the first Solo Challenge (2 bots, easy).",
            de: "Gewinne die erste Solo-Herausforderung (2 Bots, leicht)."
        },
        "logro_reto_solitario_2_nombre": {
            es: "Cazador de mesa llena", en: "Full Table Hunter", de: "Jäger des vollen Tisches"
        },
        "logro_reto_solitario_2_descripcion": {
            es: "Gana el segundo reto de Torneos Solitario (5 bots, fácil).",
            en: "Win the second Solo Challenge (5 bots, easy).",
            de: "Gewinne die zweite Solo-Herausforderung (5 Bots, leicht)."
        },
        "logro_reto_solitario_3_nombre": { es: "Duelista", en: "Duelist", de: "Duellant" },
        "logro_reto_solitario_3_descripcion": {
            es: "Gana el tercer reto de Torneos Solitario (cara a cara contra un bot experto).",
            en: "Win the third Solo Challenge (heads-up against an expert bot).",
            de: "Gewinne die dritte Solo-Herausforderung (eins gegen eins gegen einen Experten-Bot)."
        },
        "logro_reto_solitario_4_nombre": {
            es: "Rápido y certero", en: "Fast and Precise", de: "Schnell und Treffsicher"
        },
        "logro_reto_solitario_4_descripcion": {
            es: "Gana el cuarto reto de Torneos Solitario (contrarreloj, manos limitadas).",
            en: "Win the fourth Solo Challenge (against the clock, limited hands).",
            de: "Gewinne die vierte Solo-Herausforderung (Zeitdruck, begrenzte Hände)."
        },
        "logro_reto_solitario_5_nombre": {
            es: "Rey del Solitario", en: "King of Solo Play", de: "König des Solospiels"
        },
        "logro_reto_solitario_5_descripcion": {
            es: "Gana el quinto y último reto de Torneos Solitario (5 bots expertos).",
            en: "Win the fifth and final Solo Challenge (5 expert bots).",
            de: "Gewinne die fünfte und letzte Solo-Herausforderung (5 Experten-Bots)."
        },

        // Objetos de tienda: tanto los COMPRABLES sueltos como los que
        // concede un logro (títulos y decoraciones -- mismo "shop_items",
        // ver AccountManager.cpp) comparten esta única tabla por código.
        "objeto_titulo_primera_sangre_nombre": { es: "Primera sangre", en: "First Blood", de: "Erstes Blut" },
        "objeto_titulo_trasnochador_nombre": { es: "Trasnochador", en: "Night Owl", de: "Nachtschwärmer" },
        "objeto_titulo_club_cien_nombre": { es: "Club de los Cien", en: "Century Club", de: "Klub der Hundert" },
        "objeto_titulo_manos_hierro_nombre": { es: "Manos de hierro", en: "Iron Hands", de: "Eiserne Hände" },
        "objeto_titulo_circulo_cerrado_nombre": {
            es: "Círculo cerrado", en: "Inner Circle", de: "Geschlossener Kreis"
        },
        "objeto_ojo_vigilante_nombre": { es: "Ojo vigilante", en: "Watchful Eye", de: "Wachsames Auge" },
        "objeto_titulo_farolero_nombre": { es: "El Farolero", en: "The Bluffer", de: "Der Bluffer" },
        "objeto_colmillo_nombre": { es: "Colmillo", en: "Fang", de: "Reißzahn" },
        "objeto_titulo_fenix_nombre": { es: "El Fénix", en: "The Phoenix", de: "Der Phönix" },
        "objeto_mano_real_nombre": { es: "Mano Real", en: "Royal Hand", de: "Königliche Hand" },
        "objeto_titulo_mano_real_nombre": { es: "Mano Real", en: "Royal Hand", de: "Königliche Hand" },
        "objeto_escalera_diamantes_nombre": {
            es: "Escalera de diamantes", en: "Diamond Staircase", de: "Diamant-Treppe"
        },
        "objeto_titulo_escalon_encima_nombre": {
            es: "Un escalón por encima", en: "A Cut Above", de: "Eine Stufe darüber"
        },
        "objeto_cuatro_ases_nombre": { es: "Cuatro ases", en: "Four Aces", de: "Vier Asse" },
        "objeto_titulo_as_bajo_manga_nombre": {
            es: "As bajo la manga", en: "Ace Up the Sleeve", de: "Ass im Ärmel"
        },
        "objeto_corona_real_nombre": { es: "Corona real", en: "Royal Crown", de: "Königskrone" },
        "objeto_titulo_rey_mesa_nombre": { es: "Rey de la mesa", en: "King of the Table", de: "König des Tisches" },
        "objeto_titulo_centurion_nombre": { es: "Centurión", en: "Centurion", de: "Zenturio" },
        "objeto_titulo_aprendiz_mesa_nombre": {
            es: "Aprendiz de mesa", en: "Table Apprentice", de: "Tischlehrling"
        },
        "objeto_titulo_cazador_mesa_nombre": {
            es: "Cazador de mesa llena", en: "Full Table Hunter", de: "Jäger des vollen Tisches"
        },
        "objeto_titulo_duelista_nombre": { es: "Duelista", en: "Duelist", de: "Duellant" },
        "objeto_titulo_rapido_certero_nombre": {
            es: "Rápido y certero", en: "Fast and Precise", de: "Schnell und Treffsicher"
        },
        "objeto_titulo_rey_solitario_nombre": {
            es: "Rey del Solitario", en: "King of Solo Play", de: "König des Solospiels"
        },
        // Bloque cosmético rápido (2026-10-01): 5 logros nuevos, 5 títulos.
        "objeto_titulo_milenario_nombre": { es: "Milenario", en: "Millennial", de: "Millenar" },
        "objeto_titulo_invencible_nombre": { es: "Invencible", en: "Invincible", de: "Unbesiegbar" },
        "objeto_titulo_farol_seguido_nombre": {
            es: "Un farol detrás de otro", en: "One Bluff After Another", de: "Ein Bluff nach dem anderen"
        },
        "objeto_titulo_cobarde_nombre": { es: "Cobarde", en: "Coward", de: "Feigling" },
        "objeto_titulo_tabaco_nombre": { es: "El del tabaco", en: "Gone for Smokes", de: "Zigaretten holen" },
        // Comprables sueltos (sin logro detrás).
        "objeto_trenzado_nombre": { es: "Trenzado", en: "Braided", de: "Geflochten" },
        "objeto_grabado_nombre": { es: "Grabado", en: "Engraved", de: "Graviert" },
        "objeto_facetado_nombre": { es: "Facetado", en: "Faceted", de: "Facettiert" },
        "objeto_canto_ficha_nombre": { es: "Canto de ficha", en: "Chip Edge", de: "Chip-Kante" },
        "objeto_pulso_nombre": { es: "Pulso", en: "Pulse", de: "Puls" },
        "objeto_destello_nombre": { es: "Fichas orbitando", en: "Orbiting chips", de: "Kreisende Chips" },
        "objeto_onda_nombre": { es: "Onda", en: "Ripple", de: "Welle" },
        "objeto_gema_roja_nombre": { es: "Gema engastada (roja)", en: "Set Gem (red)", de: "Gefasster Edelstein (rot)" },
        "objeto_gema_azul_nombre": {
            es: "Gema engastada (azul)", en: "Set Gem (blue)", de: "Gefasster Edelstein (blau)"
        },
        "objeto_punto_de_luz_nombre": { es: "Punto de luz", en: "Point of Light", de: "Lichtpunkt" },
        "objeto_pila_fichas_nombre": { es: "Pila de fichas", en: "Chip Stack", de: "Chipstapel" },
        "objeto_cinta_ondulada_nombre": { es: "Cinta ondulada", en: "Wavy Ribbon", de: "Gewelltes Band" },
        "objeto_corona_laurel_nombre": { es: "Corona de laurel", en: "Laurel Crown", de: "Lorbeerkrone" },
        "objeto_constelacion_nombre": { es: "Constelación", en: "Constellation", de: "Konstellation" },
        "objeto_palos_en_fila_nombre": { es: "Palos en fila", en: "Suits in a Row", de: "Farben in einer Reihe" },
        "objeto_corona_inicial_nombre": { es: "Corona inicial", en: "Starter Crown", de: "Anfangskrone" },
        "objeto_titulo_buena_estrella_nombre": { es: "Buena estrella", en: "Lucky Star", de: "Glücksstern" },
        "objeto_titulo_perro_viejo_nombre": { es: "Perro viejo", en: "Old Hand", de: "Alter Hase" },
        "objeto_titulo_veterano_nombre": { es: "Veterano", en: "Veteran", de: "Veteran" },
        "objeto_titulo_implacable_nombre": { es: "Implacable", en: "Relentless", de: "Unerbittlich" },
        "objeto_titulo_sangre_fria_nombre": { es: "Sangre fría", en: "Cold Blood", de: "Kaltblütig" },
        "objeto_titulo_tahur_nombre": { es: "Tahúr", en: "Card Shark", de: "Kartenhai" },
        "objeto_titulo_cara_piedra_nombre": { es: "Cara de piedra", en: "Poker Face", de: "Pokerface" },
        "objeto_titulo_nervios_acero_nombre": { es: "Nervios de acero", en: "Nerves of Steel", de: "Nerven aus Stahl" },
        "objeto_titulo_ultima_ficha_nombre": { es: "Última ficha", en: "Last Chip", de: "Letzter Chip" },
        "objeto_titulo_rompebancas_nombre": { es: "Rompebancas", en: "Bank Breaker", de: "Bankbrecher" },
        "objeto_titulo_la_casa_nombre": { es: "La Casa", en: "The House", de: "Das Haus" },
        // Reverso de cartas -- Fase 1 de la "segunda ola de cosméticos".
        "objeto_reverso_azul_real_nombre": { es: "Azul real", en: "Royal Blue", de: "Königsblau" },
        "objeto_reverso_esmeralda_nombre": { es: "Esmeralda", en: "Emerald", de: "Smaragd" },
        "objeto_reverso_carmesi_nombre": { es: "Carmesí", en: "Crimson", de: "Karmesinrot" },
        "objeto_reverso_obsidiana_nombre": { es: "Obsidiana", en: "Obsidian", de: "Obsidian" },
        "objeto_reverso_taberna_nombre": { es: "Taberna", en: "Tavern", de: "Taverne" },
        "objeto_reverso_porcelana_nombre": { es: "Porcelana dorada", en: "Golden Porcelain", de: "Goldenes Porzellan" },
        "objeto_reverso_plata_nombre": { es: "Plata", en: "Silver", de: "Silber" },
        // Tapetes de mesa (2026-09-19).
        "objeto_tapete_rombos_nombre": { es: "Rombos", en: "Diamonds", de: "Rauten" },
        "objeto_tapete_palos_nombre": { es: "Palos", en: "Suits", de: "Farben" },
        "objeto_tapete_puntos_nombre": { es: "Puntos", en: "Dots", de: "Punkte" },
        "objeto_tapete_lino_nombre": { es: "Lino", en: "Linen", de: "Leinen" },
        "objeto_tapete_rayas_nombre": { es: "Rayas", en: "Stripes", de: "Streifen" },
        "objeto_tapete_madera_nombre": { es: "Madera", en: "Wood", de: "Holz" },
        // Borde de tapete (capas de tapete, 2026-09-30).
        "objeto_borde_madera_nombre": { es: "Borde de madera", en: "Wood border", de: "Holzrand" },
        "tapete_variante_verde": { es: "Verde", en: "Green", de: "Grün" },
        "tapete_variante_granate": { es: "Granate", en: "Garnet", de: "Granat" },
        "tapete_variante_azul": { es: "Azul", en: "Blue", de: "Blau" },
        "tapete_variante_grafito": { es: "Grafito", en: "Graphite", de: "Graphit" },
        "tapete_variante_taberna": { es: "Taberna", en: "Tavern", de: "Taverne" },
        "tapete_variante_porcelana": { es: "Porcelana", en: "Porcelain", de: "Porzellan" },
        "tapete_variante_violeta": { es: "Violeta", en: "Violet", de: "Violett" },
        "tapete_variante_petroleo": { es: "Petróleo", en: "Teal", de: "Petrol" },
        "tapete_variante_roble": { es: "Roble", en: "Oak", de: "Eiche" },
        "tapete_variante_roble_oscuro": { es: "Roble oscuro", en: "Dark oak", de: "Dunkle Eiche" },
        "tapete_variante_nogal": { es: "Nogal", en: "Walnut", de: "Nussbaum" },
        "popup_tapete_descripcion_pano": { es: "Elige el color del paño. Puedes cambiarlo cuando quieras, sin coste.", en: "Pick the felt colour. You can change it any time, at no cost.", de: "Wähle die Farbe des Tuchs. Du kannst sie jederzeit kostenlos ändern." },
        "popup_palo_descripcion": { es: "Elige el palo con el que se compone tu mano. Puedes cambiarlo cuando quieras, sin coste.", en: "Pick the suit your hand is made of. You can change it any time, at no cost.", de: "Wähle die Farbe, mit der deine Hand zusammengestellt wird. Du kannst sie jederzeit kostenlos ändern." },
        "popup_tapete_descripcion_madera": { es: "Elige el tipo de madera. Puedes cambiarlo cuando quieras, sin coste.", en: "Pick the wood. You can change it any time, at no cost.", de: "Wähle das Holz. Du kannst es jederzeit kostenlos ändern." },
        "texto_ver_mi_tapete": {
            es: "Ver mi tapete (si no, el del anfitrión)", en: "Show my table (otherwise the host's)",
            de: "Meinen Tisch anzeigen (sonst den des Gastgebers)"
        },
        "texto_tapete_sin_equipado": {
            es: "Tapete: el del anfitrión (equipa uno para elegir)",
            en: "Table: the host's (equip one to choose)",
            de: "Tisch: der des Gastgebers (rüste einen aus, um zu wählen)"
        },

        // ── Foto de avatar (2026-10-02) -- ver el comentario gemelo en el
        // Idioma.qml de escritorio.
        "boton_subir_foto": { es: "Subir foto", en: "Upload photo", de: "Foto hochladen" },
        "texto_subiendo_foto": { es: "Subiendo foto…", en: "Uploading photo…", de: "Foto wird hochgeladen…" },
        "boton_cambiar_foto_mesa": { es: "Cambiar foto", en: "Change photo", de: "Foto ändern" },
        "titulo_seccion_bots_formulario": { es: "Bots", en: "Bots", de: "Bots" },
        "form_sala_titulo": { es: "Sala", en: "Room", de: "Raum" },
        "form_partida_titulo": { es: "Partida", en: "Game", de: "Spiel" },
        "form_mas_opciones": { es: "Más opciones", en: "More options", de: "Weitere Optionen" },
        "form_nombre": { es: "Nombre", en: "Name", de: "Name" },
        "form_visibilidad": { es: "Visibilidad", en: "Visibility", de: "Sichtbarkeit" },
        "form_info_visibilidad": { es: "Pública aparece en la lista de salas. Privada solo entra quien tenga el código.", en: "Public rooms appear in the room list. Private rooms are joined only with the code.", de: "Öffentliche Räume erscheinen in der Raumliste. Private Räume betritt man nur mit dem Code." },
        "form_privada": { es: "Privada", en: "Private", de: "Privat" },
        "form_jugadores": { es: "Nº asientos", en: "Seats", de: "Plätze" },
        "form_info_asientos": { es: "Número de asientos de la mesa. Si rellenas con bots, los asientos libres los ocupan bots.", en: "Number of seats at the table. If you fill empty seats with bots, the free seats are taken by bots.", de: "Anzahl der Plätze am Tisch. Wenn du freie Plätze mit Bots füllst, übernehmen Bots die übrigen Plätze." },
        "form_duracion": { es: "Duración", en: "Length", de: "Dauer" },
        "form_preset_rapida": { es: "Rápida", en: "Quick", de: "Schnell" },
        "form_preset_mediana": { es: "Mediana", en: "Medium", de: "Mittel" },
        "form_preset_larga": { es: "Larga", en: "Long", de: "Lang" },
        "form_preset_propia": { es: "A medida", en: "Custom", de: "Eigene" },
        "form_manos": { es: "Manos", en: "Hands", de: "Hände" },
        "form_info_limite": { es: "Sin límite: la apuesta es libre. Límite de bote: la subida máxima es el bote actual. Límite fijo: la subida máxima es el monte fijo que elijas.", en: "No limit: bets are free. Pot limit: the maximum raise is the current pot. Fixed limit: the maximum raise is the fixed amount you choose.", de: "Ohne Limit: Einsätze sind frei. Pot-Limit: der höchste Einsatz ist der aktuelle Pot. Festes Limit: der höchste Einsatz ist der gewählte Betrag." },
        "form_info_min_raise": { es: "Cada subida tiene que igualar o superar la anterior.", en: "Each raise has to match or exceed the previous one.", de: "Jede Erhöhung muss die vorherige erreichen oder übertreffen." },
        "form_info_recompra": { es: "Si te quedas sin fichas, puedes volver a comprar tu saldo inicial.", en: "If you run out of chips, you can buy back your starting stack.", de: "Wenn dir die Chips ausgehen, kannst du dein Startguthaben zurückkaufen." },
        "form_motor": { es: "Motor de los bots", en: "Bot engine", de: "Bot-Motor" },
        "form_motor_local": { es: "Local", en: "Local", de: "Lokal" },
        "form_motor_ia": { es: "IA (experimental)", en: "AI (experimental)", de: "KI (experimentell)" },
        "form_mezcla_proximamente": { es: "Mezcla local + IA en la misma mesa · próximamente", en: "Mixed local + AI at one table · coming soon", de: "Mischung aus lokal + KI am selben Tisch · demnächst" },
        "form_temporizador": { es: "Temporizador entre manos", en: "Hand timer", de: "Zeitlimit zwischen Händen" },
        "form_paso_de": { es: "Paso {0} de {1}", en: "Step {0} of {1}", de: "Schritt {0} von {1}" },
        "popup_color_ficha_titulo": { es: "Elige el color de las fichas", en: "Choose the chip color", de: "Farbe der Chips wählen" },
        "form_continuar": { es: "Continuar", en: "Continue", de: "Weiter" },
        "form_atras": { es: "Atrás", en: "Back", de: "Zurück" },
        "texto_foto_mesa_presets": { es: "Tienes 4 huecos. Toca una foto para usarla en la mesa, o un hueco libre para subir otra.", en: "You have 4 slots. Tap a photo to use it at the table, or a free slot to upload another.", de: "Du hast 4 Plätze. Tippe auf ein Foto, um es am Tisch zu nutzen, oder auf einen freien Platz, um ein weiteres hochzuladen." },
        "texto_foto_mesa_subir": { es: "Sube una foto para usarla como tapete de tu mesa. Se revisa antes de aceptarla.", en: "Upload a photo to use it as your table's felt. It is checked before it is accepted.", de: "Lade ein Foto hoch, um es als Tischtuch zu nutzen. Es wird vor der Annahme geprüft." },
        "texto_foto_mesa_cambiar": { es: "Puedes cambiar tu foto una vez al día.", en: "You can change your photo once a day.", de: "Du kannst dein Foto einmal pro Tag ändern." },
        "boton_subir_foto_mesa": { es: "Subir foto de mesa", en: "Upload table photo", de: "Tischfoto hochladen" },
        "texto_tapete_foto_requiere_compra": { es: "Compra «Foto propia» en la tienda para subir una foto de mesa.", en: "Buy «Own photo» in the shop to upload a table photo.", de: "Kaufe «Eigenes Foto» im Shop, um ein Tischfoto hochzuladen." },
        "error_foto_mesa_limite_semanal": { es: "Solo puedes subir 4 fotos de mesa por semana. Vuelve a intentarlo más adelante.", en: "You can upload 4 table photos per week. Please try again later.", de: "Du kannst pro Woche 4 Tischfotos hochladen. Bitte versuche es später erneut." },
        "error_foto_mesa_vacia": { es: "Ese hueco está vacío.", en: "That slot is empty.", de: "Dieser Platz ist leer." },
        "error_tapete_no_comprado": { es: "Necesitas comprar «Foto propia» para subir una foto de mesa.", en: "You need to buy «Own photo» to upload a table photo.", de: "Du musst «Eigenes Foto» kaufen, um ein Tischfoto hochzuladen." },
        "filtro_imagenes": { es: "Imágenes", en: "Images", de: "Bilder" },
        "error_imagen_invalida": {
            es: "No se pudo leer esa imagen.", en: "That image couldn't be read.",
            de: "Dieses Bild konnte nicht gelesen werden."
        },
        "error_imagen_rechazada": {
            es: "Esa foto no se puede usar como avatar.",
            en: "That photo can't be used as an avatar.",
            de: "Dieses Foto kann nicht als Avatar verwendet werden."
        },
        "boton_observar": { es: "Observar", en: "Watch", de: "Zuschauen" },
        "boton_dejar_de_observar": { es: "Dejar de observar", en: "Stop watching", de: "Zuschauen beenden" },
        "etiqueta_observando": { es: "Observando esta sala", en: "Watching this room", de: "Du schaust zu" },
        "titulo_ajustar_foto": { es: "Ajusta tu foto", en: "Adjust your photo", de: "Foto anpassen" },
        "texto_ajustar_foto_ayuda": {
            es: "Arrastra la foto para colocarla dentro del círculo y usa el zoom para acercarla.",
            en: "Drag the photo to place it inside the circle, and use the zoom to get closer.",
            de: "Ziehe das Foto, um es in den Kreis zu setzen, und nutze den Zoom, um näher heranzugehen."
        },
        "texto_zoom_foto": { es: "Zoom", en: "Zoom", de: "Zoom" },
        "error_foto_limite_diario": {
            es: "Solo puedes cambiar tu foto una vez al día. Vuelve a intentarlo más tarde.",
            en: "You can only change your photo once a day. Please try again later.",
            de: "Du kannst dein Foto nur einmal pro Tag ändern. Bitte versuche es später erneut."
        },
        "error_moderacion_no_disponible": {
            es: "La subida de fotos no está disponible ahora mismo.",
            en: "Photo uploads aren't available right now.",
            de: "Foto-Uploads sind derzeit nicht verfügbar."
        },
        "error_moderacion_no_configurada": {
            es: "La subida de fotos no está disponible ahora mismo.",
            en: "Photo uploads aren't available right now.",
            de: "Foto-Uploads sind derzeit nicht verfügbar."
        },
        "error_moderacion_interno": {
            es: "No se pudo comprobar esa foto. Inténtalo de nuevo.",
            en: "That photo couldn't be checked. Please try again.",
            de: "Dieses Foto konnte nicht überprüft werden. Bitte versuche es erneut."
        },
        "error_moderacion_red": {
            es: "No se pudo comprobar esa foto. Inténtalo de nuevo.",
            en: "That photo couldn't be checked. Please try again.",
            de: "Dieses Foto konnte nicht überprüft werden. Bitte versuche es erneut."
        },
        "error_moderacion_respuesta_invalida": {
            es: "No se pudo comprobar esa foto. Inténtalo de nuevo.",
            en: "That photo couldn't be checked. Please try again.",
            de: "Dieses Foto konnte nicht überprüft werden. Bitte versuche es erneut."
        },
        // ── Temporadas ──
        "temporada_origen": { es: "Temporada 0 · Primigenio", en: "Season 0 · Primordial", de: "Saison 0 · Ursprung" },
        "temporada_fuego": { es: "Temporada del Fuego", en: "Season of Fire", de: "Saison des Feuers" },
        "temporada_hielo": { es: "Temporada del Hielo", en: "Season of Ice", de: "Saison des Eises" },
        "temporada_rayo": { es: "Temporada del Rayo", en: "Season of Lightning", de: "Saison des Blitzes" },
        "tema_origen": { es: "Primigenio", en: "Primordial", de: "Ursprung" },
        "tema_fuego": { es: "Fuego", en: "Fire", de: "Feuer" },
        "tema_hielo": { es: "Hielo", en: "Ice", de: "Eis" },
        "tema_rayo": { es: "Rayo", en: "Lightning", de: "Blitz" },
        "titulo_temporada_1": { es: "Campeón: {0}", en: "Champion of {0}", de: "Meister: {0}" },
        "titulo_temporada_2": { es: "Subcampeón: {0}", en: "Runner-up of {0}", de: "Vizemeister: {0}" },
        "titulo_temporada_3": { es: "Bronce: {0}", en: "Bronze of {0}", de: "Bronze: {0}" },
        "bordado_puesto_1": { es: "CAMPEÓN", en: "CHAMPION", de: "MEISTER" },
        "bordado_puesto_2": { es: "SEGUNDO", en: "SECOND", de: "ZWEITER" },
        "bordado_puesto_3": { es: "TERCERO", en: "THIRD", de: "DRITTER" },
        "pieza_marco": { es: "Marco de temporada: {0}", en: "Season frame: {0}", de: "Saisonrahmen: {0}" },
        "pieza_campeon": { es: "Mesa de campeón: {0}", en: "Champion's table: {0}", de: "Meistertisch: {0}" },
        "pieza_aura": { es: "Aura de ganador: {0}", en: "Winner's aura: {0}", de: "Siegeraura: {0}" },
        "pieza_allin": { es: "All-in: {0}", en: "All-in: {0}", de: "All-in: {0}" },
        "pieza_pano": { es: "Paño: {0}", en: "Felt: {0}", de: "Tuch: {0}" },
        "pieza_reverso": { es: "Reverso: {0}", en: "Card back: {0}", de: "Kartenrücken: {0}" },
        "pieza_borde": { es: "Borde de mesa: {0}", en: "Table rail: {0}", de: "Tischrand: {0}" },
        "pieza_reto": { es: "Superviviente: {0}", en: "Survivor of {0}", de: "Überlebender: {0}" },
        "deco_ficha_congelada": { es: "Ficha congelada", en: "Frozen chip", de: "Gefrorener Chip" },
        "deco_ficha_carambanos": { es: "Ficha con carámbanos", en: "Icicle chip", de: "Eiszapfen-Chip" },
        "deco_diamante_hielo": { es: "Diamante de hielo", en: "Ice diamond", de: "Eisdiamant" },
        "deco_carta_bloque_hielo": { es: "As en bloque de hielo", en: "Ace in an ice block", de: "Ass im Eisblock" },
        "deco_reina_escarcha": { es: "Reina de escarcha", en: "Frost queen", de: "Frostkönigin" },
        "deco_escalera_hielo": { es: "Escalera real helada", en: "Frozen royal flush", de: "Eisiger Royal Flush" },
        "deco_ficha_electrica": { es: "Ficha electrificada", en: "Electric chip", de: "Elektrischer Chip" },
        "deco_pila_chispa": { es: "Pila con chispas", en: "Sparking stack", de: "Funkenstapel" },
        "deco_trebol_tormenta": { es: "Trébol de tormenta", en: "Storm club", de: "Sturmkreuz" },
        "deco_as_cargado": { es: "As cargado", en: "Charged ace", de: "Geladenes Ass" },
        "deco_trio_sietes_arco": { es: "Trío de sietes en cadena", en: "Chained three sevens", de: "Drei Siebenen unter Strom" },
        "deco_poker_reyes": { es: "Póker de reyes", en: "Four kings", de: "Vier Könige" },
        "deco_ficha_brasa": { es: "Ficha de brasa", en: "Ember chip", de: "Glut-Chip" },
        "deco_pila_fundida": { es: "Pila fundida", en: "Melting stack", de: "Schmelzender Stapel" },
        "deco_picas_lava": { es: "Picas de lava", en: "Lava spade", de: "Lava-Pik" },
        "deco_rey_brasas": { es: "Rey chamuscado", en: "Scorched king", de: "Versengter König" },
        "deco_as_llamas": { es: "As en llamas", en: "Ace on fire", de: "Ass in Flammen" },
        "deco_trio_ases_fuego": { es: "Trío de ases ardiendo", en: "Three burning aces", de: "Drei brennende Asse" },
        "temporada_cerrando": { es: "Cerrando…", en: "Closing…", de: "Wird beendet …" },
        "temporada_quedan_min": { es: "Quedan {0} min", en: "{0} min left", de: "Noch {0} Min." },
        "temporada_quedan_horas": { es: "Quedan {0} horas", en: "{0} hours left", de: "Noch {0} Stunden" },
        "temporada_queda_1": { es: "Queda 1 día", en: "1 day left", de: "Noch 1 Tag" },
        "temporada_quedan": { es: "Quedan {0} días", en: "{0} days left", de: "Noch {0} Tage" },
        "temporada_terminada": { es: "Terminada", en: "Finished", de: "Beendet" },
        "temporada_anterior": { es: "Temporada anterior", en: "Previous season", de: "Vorherige Saison" },
        "temporada_siguiente": { es: "Temporada siguiente", en: "Next season", de: "Nächste Saison" },
        "temporada_como_se_gana": { es: "Cómo se gana", en: "How to win", de: "So gewinnst du" },
        "temporada_ordinal": { es: "{0}.º", en: "No. {0}", de: "{0}." },
        "temporada_puesto_en": { es: "Puesto {0}, {1}", en: "No. {0}, {1}", de: "Platz {0}, {1}" },
        "temporada_para_el_podio": { es: "Para entrar en el podio", en: "To make the podium", de: "Für das Podium" },
        "temporada_sin_cuenta": {
            es: "Con una cuenta gratis optas a todo esto.",
            en: "With a free account you can win all of this.",
            de: "Mit einem kostenlosen Konto kannst du all das gewinnen."
        },
        "temporada_partidas": { es: "partidas oficiales", en: "ranked games", de: "gewertete Partien" },
        "temporada_personas": { es: "personas distintas", en: "different people", de: "verschiedene Gegner" },
        "temporada_entre_tres": { es: "entre los tres primeros", en: "in the top three", de: "unter den ersten drei" },
        "temporada_faltan_dos": {
            es: "Te faltan {0} partidas y {1} personas distintas",
            en: "{0} more games and {1} more different people to go",
            de: "Dir fehlen {0} Partien und {1} verschiedene Gegner"
        },
        "temporada_falta_partida": {
            es: "Te falta 1 partida para optar al podio",
            en: "1 more game to qualify for the podium",
            de: "Dir fehlt 1 Partie für das Podium"
        },
        "temporada_faltan_partidas": {
            es: "Te faltan {0} partidas para optar al podio",
            en: "{0} more games to qualify for the podium",
            de: "Dir fehlen {0} Partien für das Podium"
        },
        "temporada_falta_persona": {
            es: "Te falta jugar con 1 persona distinta más",
            en: "You need to play with 1 more person",
            de: "Du musst noch gegen 1 weitere Person spielen"
        },
        "temporada_faltan_personas": {
            es: "Te falta jugar con {0} personas distintas más",
            en: "You need to play with {0} more different people",
            de: "Du musst noch gegen {0} weitere Personen spielen"
        },
        "temporada_vas": { es: "Vas en el puesto {0}", en: "You are in place {0}", de: "Du bist auf Platz {0}" },
        "ranking_n_partidas": { es: "{0} partidas", en: "{0} games", de: "{0} Partien" },
        "ranking_de_minimo": { es: "{0} de {1} partidas", en: "{0} of {1} games", de: "{0} von {1} Partien" },
        "ranking_n_personas": { es: "{0} de {1} personas", en: "{0} of {1} people", de: "{0} von {1} Personen" },
        "ranking_temporada_vacio": {
            es: "Nadie ha jugado todavía esta temporada. Tu próxima partida oficial te pone aquí.",
            en: "Nobody has played this season yet. Your next ranked game puts you here.",
            de: "In dieser Saison hat noch niemand gespielt. Mit deiner nächsten gewerteten Partie stehst du hier."
        },
        "premio_marco": { es: "Marco", en: "Frame", de: "Rahmen" },
        "premio_titulo": { es: "Título", en: "Title", de: "Titel" },
        "premio_mesa": { es: "Mesa de campeón", en: "Champion's table", de: "Meistertisch" },
        "premio_aura": { es: "Aura de ganador", en: "Winner's aura", de: "Siegeraura" },
        "premio_solo_primero": { es: "Solo el primero", en: "First place only", de: "Nur der Erste" },
        "premio_treboles": { es: "{0} Tréboles", en: "{0} Clovers", de: "{0} Kleeblätter" },
        "premio_reto": { es: "Reto {0}", en: "Challenge {0}", de: "Herausforderung {0}" },
        "premio_como_podio_1": { es: "Quedando primero al terminar la temporada", en: "By finishing first when the season ends", de: "Als Erster am Ende der Saison" },
        "premio_como_podio_2": { es: "Quedando segundo al terminar la temporada", en: "By finishing second when the season ends", de: "Als Zweiter am Ende der Saison" },
        "premio_como_podio_3": { es: "Quedando tercero al terminar la temporada", en: "By finishing third when the season ends", de: "Als Dritter am Ende der Saison" },
        "premio_como_escalera": {
            es: "Ganando el reto {0} de la escalera de temporada",
            en: "By beating challenge {0} of the season ladder",
            de: "Für Herausforderung {0} der Saisonleiter"
        },
        "premio_como_tienda": {
            es: "En la tienda por {0} Tréboles, solo esta temporada",
            en: "In the shop for {0} Clovers, this season only",
            de: "Im Shop für {0} Kleeblätter, nur diese Saison"
        },
        "premio_ir_retos": { es: "Ir a los retos", en: "Go to challenges", de: "Zu den Herausforderungen" },
        "premio_ir_tienda": { es: "Ir a la tienda", en: "Go to the shop", de: "Zum Shop" },
        "grupo_podio": { es: "Podio", en: "Podium", de: "Podium" },
        "grupo_podio_nota": { es: "Para los tres primeros, para siempre", en: "For the top three, forever", de: "Für die ersten drei, für immer" },
        "grupo_escalera_nota": { es: "Cinco retos contra bots", en: "Five challenges against bots", de: "Fünf Herausforderungen gegen Bots" },
        "grupo_tienda_nota": { es: "Se compran con Tréboles", en: "Bought with Clovers", de: "Für Kleeblätter" },
        "final_puesto_1": { es: "Has ganado la temporada", en: "You won the season", de: "Du hast die Saison gewonnen" },
        "final_puesto_2": { es: "Segundo puesto", en: "Second place", de: "Zweiter Platz" },
        "final_puesto_3": { es: "Tercer puesto", en: "Third place", de: "Dritter Platz" },
        "final_puesto_n": { es: "Has quedado en el puesto {0}", en: "You finished in place {0}", de: "Du bist auf Platz {0} gelandet" },
        "final_sin_puesto": { es: "No llegaste a optar al podio", en: "You did not qualify for the podium", de: "Du hast dich nicht für das Podium qualifiziert" },
        "final_sin_jugar": { es: "No jugaste esta temporada", en: "You did not play this season", de: "Du hast diese Saison nicht gespielt" },
        "final_detalle": { es: "{0} puntos · {1} partidas · {2} jugadores", en: "{0} points · {1} games · {2} players", de: "{0} Punkte · {1} Partien · {2} Spieler" },
        "final_te_llevas_1": {
            es: "El marco, el título, la mesa de campeón y el aura ya son tuyos, para siempre.",
            en: "The frame, the title, the champion's table and the aura are yours, forever.",
            de: "Rahmen, Titel, Meistertisch und Aura gehören dir, für immer."
        },
        "final_te_llevas": {
            es: "El marco, el título y la mesa de campeón ya son tuyos, para siempre.",
            en: "The frame, the title and the champion's table are yours, forever.",
            de: "Rahmen, Titel und Meistertisch gehören dir, für immer."
        },
        "final_participar": {
            es: "Por jugar la temporada te llevas {0} Tréboles.",
            en: "For playing the season you get {0} Clovers.",
            de: "Für deine Teilnahme bekommst du {0} Kleeblätter."
        },
        "final_ponermelo": { es: "Ponérmelo todo", en: "Wear it all", de: "Alles anlegen" },
        "final_ver_actual": { es: "Ver la actual: {0}", en: "See the current one: {0}", de: "Aktuelle ansehen: {0}" },
        "regla_podio_titulo": { es: "Para entrar en el podio", en: "To make the podium", de: "Für das Podium" },
        "regla_podio": {
            es: "Necesitas las tres cosas: jugar al menos {0} partidas oficiales, haber jugado con al menos {1} personas distintas sumando todas tus partidas (los bots no cuentan) y estar entre los tres con más puntos cuando termine.",
            en: "You need all three: play at least {0} ranked games, have played with at least {1} different people across all your games (bots do not count) and be among the top three on points when it ends.",
            de: "Du brauchst alle drei: mindestens {0} gewertete Partien, über alle Partien hinweg mindestens {1} verschiedene Mitspieler (Bots zählen nicht) und am Ende einen der ersten drei Plätze nach Punkten."
        },
        "regla_podio_origen": {
            es: "Necesitas las dos cosas: tener al menos {0} partidas oficiales y estar entre los tres con más puntos cuando termine.",
            en: "You need both: at least {0} ranked games and a place among the top three on points when it ends.",
            de: "Du brauchst beides: mindestens {0} gewertete Partien und am Ende einen der ersten drei Plätze nach Punkten."
        },
        "regla_oficial_titulo": { es: "Qué es una partida oficial", en: "What a ranked game is", de: "Was eine gewertete Partie ist" },
        "regla_oficial": {
            es: "Una con al menos 2 jugadores con cuenta y 5 manos jugadas. Puede haber bots, pero jugar solo contra bots no cuenta.",
            en: "One with at least 2 players with an account and 5 hands played. Bots may join, but playing only against bots does not count.",
            de: "Eine mit mindestens 2 Spielern mit Konto und 5 gespielten Händen. Bots dürfen dabei sein, aber nur gegen Bots zu spielen zählt nicht."
        },
        "regla_puntos_titulo": { es: "Cómo se ganan puntos", en: "How you earn points", de: "Wie man Punkte sammelt" },
        "regla_puntos": {
            es: "Todos empiezan con 1.000. Al acabar cada partida se mira a quién has superado y quién te ha superado. Superar a alguien con más puntos suma más, y quedar por detrás de alguien con menos resta más. No hace falta ganar: quedar segundo entre seis suele sumar. Los bots cuentan la mitad.",
            en: "Everyone starts with 1,000. When a game ends, it looks at who you finished ahead of and who finished ahead of you. Beating someone with more points earns more, and finishing behind someone with fewer costs more. You do not have to win: second out of six usually earns points. Bots count half.",
            de: "Alle beginnen mit 1.000. Am Ende jeder Partie zählt, wen du hinter dir gelassen hast und wer vor dir lag. Jemanden mit mehr Punkten zu schlagen bringt mehr, hinter jemandem mit weniger zu landen kostet mehr. Du musst nicht gewinnen: Zweiter von sechs bringt meist Punkte. Bots zählen halb."
        },
        "regla_repetir_titulo": { es: "Si repites rivales", en: "If you repeat opponents", de: "Wenn du dieselben Gegner hast" },
        "regla_repetir": {
            es: "Las 3 primeras partidas del día con el mismo grupo cuentan enteras, de la 4.ª a la 6.ª valen la mitad y desde la 7.ª no mueven puntos.",
            en: "The first 3 games of the day with the same group count in full, the 4th to the 6th count half, and from the 7th on they do not change points.",
            de: "Die ersten 3 Partien des Tages mit derselben Gruppe zählen voll, die 4. bis 6. halb, und ab der 7. ändern sich keine Punkte mehr."
        },
        "regla_abandono_titulo": { es: "Si abandonas", en: "If you leave", de: "Wenn du aufgibst" },
        "regla_abandono": { es: "Cuenta como quedar último.", en: "It counts as finishing last.", de: "Das zählt als letzter Platz." },
        "regla_empate_titulo": { es: "Empates", en: "Ties", de: "Gleichstand" },
        "regla_empate": {
            es: "Va delante quien tenga más victorias en la temporada.",
            en: "Whoever has more wins in the season goes first.",
            de: "Vorn liegt, wer in der Saison mehr Siege hat."
        },
        "regla_premios_titulo": { es: "Premios", en: "Prizes", de: "Preise" },
        "regla_premios": {
            es: "Los tres del podio se llevan marco, título y mesa de campeón; el primero, además, el aura. Con {0} partidas y sin podio, 200 Tréboles. Todo es para siempre.",
            en: "The top three get a frame, a title and a champion's table; first place also gets the aura. With {0} games and no podium, 200 Clovers. It is all yours forever.",
            de: "Die ersten drei bekommen Rahmen, Titel und Meistertisch; der Erste dazu die Aura. Mit {0} Partien ohne Podium gibt es 200 Kleeblätter. Alles für immer."
        },
        "reto_temporada_1_nombre": { es: "Primer aviso", en: "First warning", de: "Erste Warnung" },
        "reto_temporada_1_descripcion": { es: "Gana a 3 bots fáciles en 12 manos.", en: "Beat 3 easy bots in 12 hands.", de: "Schlage 3 leichte Bots in 12 Händen." },
        "reto_temporada_2_nombre": { es: "Todo dentro", en: "All in", de: "Alles rein" },
        "reto_temporada_2_descripcion": {
            es: "Cara a cara contra un bot normal, los dos con solo 10 ciegas.",
            en: "Heads-up against a normal bot, both with only 10 blinds.",
            de: "Eins gegen eins gegen einen normalen Bot, beide mit nur 10 Blinds."
        },
        "reto_temporada_3_nombre": { es: "Mesa llena", en: "Full table", de: "Voller Tisch" },
        "reto_temporada_3_descripcion": { es: "Elimina a 5 bots normales.", en: "Knock out 5 normal bots.", de: "Wirf 5 normale Bots raus." },
        "reto_temporada_4_nombre": { es: "Contrarreloj", en: "Against the clock", de: "Gegen die Uhr" },
        "reto_temporada_4_descripcion": {
            es: "Ten más fichas que 4 bots expertos tras 15 manos.",
            en: "Have more chips than 4 expert bots after 15 hands.",
            de: "Hab nach 15 Händen mehr Chips als 4 Experten-Bots."
        },
        "reto_temporada_5_nombre": { es: "La prueba", en: "The trial", de: "Die Prüfung" },
        "reto_temporada_5_descripcion": {
            es: "Elimina a 5 bots expertos con 50 ciegas cada uno.",
            en: "Knock out 5 expert bots with 50 blinds each.",
            de: "Wirf 5 Experten-Bots mit je 50 Blinds raus."
        },
        "reto_reclamado_objeto": {
            es: "Conseguido: {0}. Ya puedes ponértelo.",
            en: "Earned: {0}. You can wear it now.",
            de: "Erhalten: {0}. Du kannst es jetzt anlegen."
        },
        "tienda_de_temporada": { es: "{0}. {1}", en: "{0}. {1}", de: "{0}. {1}" },
        "nombre_treboles": { es: "Tréboles", en: "Clovers", de: "Kleeblätter" },
        "error_reto_temporada_terminada": {
            es: "Esa temporada ya ha terminado y su premio ya no se puede reclamar.",
            en: "That season is over and its prize can no longer be claimed.",
            de: "Diese Saison ist vorbei, der Preis kann nicht mehr abgeholt werden."
        },
        "error_objeto_de_premio": {
            es: "Ese objeto no se vende: se gana.",
            en: "That item is not for sale: you win it.",
            de: "Dieser Gegenstand ist nicht zu kaufen, man gewinnt ihn."
        },
        "error_objeto_fuera_de_temporada": {
            es: "Ese objeto solo se vende durante su temporada.",
            en: "That item is only sold during its season.",
            de: "Dieser Gegenstand wird nur in seiner Saison verkauft."
        },
        "error_temporada_no_abierta": { es: "No hay ninguna temporada abierta.", en: "There is no open season.", de: "Es läuft keine Saison." },
        "error_temporada_fecha_pasada": { es: "La fecha tiene que ser futura.", en: "The date must be in the future.", de: "Das Datum muss in der Zukunft liegen." },
        "error_temporada_accion": { es: "No se pudo hacer.", en: "That could not be done.", de: "Das ging nicht." },
        "admin_temporada": { es: "Temporada", en: "Season", de: "Saison" },
        "admin_temporada_actual": { es: "{0}, hasta el {1}", en: "{0}, until {1}", de: "{0}, bis {1}" },
        "admin_temporada_dias": { es: "Días hasta el final", en: "Days until the end", de: "Tage bis zum Ende" },
        "admin_temporada_mover": { es: "Mover el final", en: "Move the end", de: "Ende verschieben" },
        "admin_temporada_cerrar": { es: "Cerrarla ahora", en: "Close it now", de: "Jetzt beenden" },
        "admin_temporada_confirmar": {
            es: "¿Seguro? Reparte los premios y abre la siguiente",
            en: "Sure? It hands out the prizes and opens the next one",
            de: "Sicher? Verteilt die Preise und öffnet die nächste"
        },
        "admin_temporada_hecho": { es: "Hecho", en: "Done", de: "Erledigt" },
    })
}
