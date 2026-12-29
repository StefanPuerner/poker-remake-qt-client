/**
 * @file GameTypes.hpp
 * @brief Tipos, enums y estructuras de datos compartidos por todo el motor de juego.
 */
#pragma once

#include <string>
#include <vector>

#include "Carta.hpp"

/// Tiempo (ms) del que dispone un jugador para decidir su turno. Compartido
/// entre el motor (Partida, al difundir onTurnoIniciado) y la capa de red
/// (NetworkPlayer, al construir TU_TURNO) para que ambos usen el mismo valor.
constexpr int TURNO_TIMEOUT_MS = 30'000;

/// Pausa entre manos para la animación de mesa (cobro del bote + cartas
/// comunitarias que se voltean), antes de cobrar las ciegas de la mano nueva.
/// El cliente anima el cobro (~0.9 s) y el volteo (~0.5 s) en paralelo dentro
/// de este hueco; poner 0 para quitar la pausa (el juego sigue sin animar el
/// cobro). Ver IGameObserver::onPausaAnimacionMesa().
constexpr int PAUSA_ANIMACION_MESA_MS = 1600;

/// Pausas de las animaciones de la mesa (ver docs/plan-integracion-animaciones.md). Solo las
/// respeta un observador con interfaz detrás (NetworkObserver con clientes conectados y
/// LocalGameObserver); en tests y benchmarks no cuestan nada.
/// Tras asignar dealer y ciegas: los marcadores viajan al asiento nuevo (antes de las ciegas).
constexpr int PAUSA_ROTACION_MS = 1000;
/// Tras poner las ciegas: las fichas llegan al bote (antes de repartir).
constexpr int PAUSA_CIEGAS_MS = 1100;
/// Tras repartir las cartas iniciales: que vuelen del dealer/mazo a los asientos.
constexpr int PAUSA_REPARTO_MS = 900;
/// Entre una mano revelada y la siguiente en el showdown (orden de apuesta).
constexpr int PAUSA_REVELAR_MANO_MS = 1300;
/// Antes de cada calle que falta en un runout (nadie puede apostar más).
constexpr int PAUSA_RUNOUT_CALLE_MS = 1900;
/// Tras anunciar quién gana cada bote: banda, fichas al ganador y (si son varios) leer el siguiente.
constexpr int PAUSA_BOTE_MS = 3600;

/// Plazo para votar en las pantallas de entre manos (continuar / extender la
/// partida). Antes no había: un jugador con el socket vivo pero sin mirar la
/// app (segundo plano, panel cerrado) colgaba la mesa entera. Al vencer, el
/// voto de fin de mano cuenta como "continuar" y el de extensión como "no"
/// (sin unanimidad no se alarga la partida).
constexpr int VOTO_TIMEOUT_MS = 60'000;

/// Fases de una mano de poker (en orden cronológico).
enum class Rondas { PREFLOP, FLOP, TURN, RIVER, SHOWDOWN };

/// Modalidad de límite de apuesta.
enum class TipoLimite {
  SIN_LIMITE,   ///< No-Limit: cada jugador puede apostar hasta su saldo completo.
  LIMITE_BOTE,  ///< Pot-Limit: el raise máximo es el tamaño del bote tras el call.
  LIMITE_FIJO   ///< Fixed-Limit: el raise es siempre igual a monteFijo.
};

/// Nivel de dificultad de la IA de los bots.
enum class DificultadBots {
  FACIL,    ///< Equity básica + textura de mesa + posición.
  NORMAL,   ///< + range narrowing + outs precisos + river ajustado.
  EXPERTO   ///< + perfilado estadístico de rivales acumulado por partida.
};

/// Qué decide las acciones de los bots de una sala: el motor local
/// (DecisionEngine, de toda la vida) o una llamada a un LLM externo (ver
/// BotLLM) -- prototipo experimental que CONVIVE con los bots locales, no
/// los sustituye. Por sala, igual que DificultadBots. Solo tiene efecto si
/// el servidor se compiló con soporte de BotLLM (libcurl disponible); si
/// no, se ignora y se crean bots locales normales.
enum class TipoBots { LOCAL, IA };

/// Configuración de las reglas de la partida (pasada al constructor de Partida).
struct ReglasJuego {
  TipoLimite     tipoLimite     = TipoLimite::SIN_LIMITE;
  bool           aplicarMinRaise = false; ///< Aplica la regla de raise mínimo (= raise anterior).
  int            monteFijo      = 0;      ///< Importe fijo del raise en modo LIMITE_FIJO.
  DificultadBots dificultadBots = DificultadBots::FACIL;
  /// Si un jugador se queda sin fichas, ¿puede recomprar (volver con el
  /// saldo inicial) en vez de quedarse eliminado para siempre?
  /// NOTA: todavía NO participa en el checksum de FileManager.cpp a
  /// propósito — hay un bug real sin resolver ahí (ver agile-doodling-wren.md,
  /// "Investigación: checksum de guardado"); engancharlo antes de resolverlo
  /// contaminaría el diagnóstico. Falta ese paso cuando se arregle el bug.
  bool           permitirRecompra = false;
  /// Solo salas creadas por CREATE_GAME (Qt) — la sala legacy nunca la
  /// activa. Si alguien se va con fichas (voluntariamente o por
  /// desconexión sin reconectar en 60s), un bot ocupa su asiento
  /// conservando el saldo, en vez de repartirlo entre el resto. NO aplica
  /// a quien pierde por el juego normal (saldo ya en 0, distinto camino:
  /// Partida::registrarEliminados/PlayerState::ELIMINADO).
  bool           rellenarConBots = false;
  /// Solo salas CREATE_GAME. Con esto activo, cualquier asiento controlado
  /// por un bot (de relleno o "de toda la vida") puede ser sustituido por
  /// un humano nuevo que se una en marcha — se comprueba una vez por mano,
  /// igual que permitirRecompra.
  bool           abiertaTrasInicio = false;
  /// Al llegar al límite de manos, ¿se pregunta a los humanos si quieren
  /// extender la partida (unánime, ver NetworkObserver::onPreguntarExtension)
  /// o se termina sin más? Activado por defecto (decisión explícita del
  /// usuario) — si el host lo desactiva al crear la sala, la partida
  /// simplemente termina en el límite, como si nadie hubiera querido
  /// extender.
  bool           preguntarExtension = true;
  /// Plazo del voto entre manos (VOTO_TIMEOUT_MS): si está activo y alguien no vota a tiempo,
  /// cuenta como "continuar". Si el host lo desactiva al crear la sala, la mesa espera a que
  /// voten todos los que siguen conectados (el caído ya no bloquea, ver marcarDesconectado()).
  /// Activado por defecto: es el comportamiento de siempre.
  bool           temporizadorVoto = true;
  /// Prototipo experimental (ver BotLLM, TipoBots) -- al final a propósito:
  /// cualquier construcción posicional de ReglasJuego ya existente sigue
  /// compilando igual, este campo simplemente cae al default.
  TipoBots       tipoBots = TipoBots::LOCAL;
};

/// Tipos de acción que puede realizar un jugador en su turno.
enum class TipoAccion { FOLD, CALL, RAISE, ALL_IN, CHECK, ERROR, VER_CARTAS };

/// Estado de un jugador durante la mano.
enum class PlayerState { ACTIVO, ELIMINADO, FOLD, ALL_IN };

/// Resultado de una decisión de jugador.
struct Accion {
  TipoAccion  tipo;
  int         cantidad;       ///< Importe del raise (solo relevante en RAISE; CALL se calcula).
  bool        valido;         ///< false = el motor rechazará esta acción y pedirá otra.
  std::string mensajeError;   ///< Razón del rechazo (solo si !valido).
};

/**
 * @brief Lo que un bot ha visto hacer a otro jugador en esta partida.
 *
 * Cada frecuencia guarda también las OCASIONES que tuvo: "subió 5 veces" no dice
 * nada sin saber de cuántas. Retirarse o igualar ante la ciega grande no cuenta
 * como responder a una subida, ni un all-in que solo iguala como subir.
 */
struct PerfilJugador {
  int manosTotal    = 0;  ///< Manos en las que se ha observado al jugador.
  int manosVPIP     = 0;  ///< Manos en las que puso fichas por voluntad propia.
  int raisesTotal   = 0;
  int callsTotal    = 0;
  int foldsARaise   = 0;  ///< Veces que se retiró ante una apuesta o subida.
  int vecesRaised   = 0;  ///< Veces que se enfrentó a una apuesta o subida.
  // Antes del flop.
  int preSinSubida  = 0;  ///< Le tocó sin que nadie hubiera subido...
  int preAbre       = 0;  ///< ...y subió.
  int preAnteSubida = 0;  ///< Le tocó con una subida delante...
  int preResube     = 0;  ///< ...y volvió a subir...
  int prePaga       = 0;  ///< ...o la igualó.
  int preEnormes    = 0;  ///< Subidas desproporcionadas o all-in antes del flop.
  // Después del flop.
  int postLibre     = 0;  ///< Le tocó sin apuesta que igualar...
  int postApuesta   = 0;  ///< ...y apostó.
  int postAnte      = 0;  ///< Le tocó con una apuesta delante...
  int postRetira    = 0;  ///< ...y se retiró...
  int postResube    = 0;  ///< ...o subió.
  bool vpipEstaMano = false;  ///< Para no contar VPIP dos veces en la misma mano.

  static constexpr int MIN_MUESTRAS = 6;

  /// @return true si hay suficientes manos para enseñar el perfil a alguien.
  bool esConfiable() const { return manosTotal >= MIN_MUESTRAS; }

  float VPIP() const {
    return manosTotal == 0 ? 0.5f : static_cast<float>(manosVPIP) / manosTotal;
  }

  /// Subidas / (subidas + igualadas).
  float agresividad() const {
    int activas = raisesTotal + callsTotal;
    return activas == 0 ? 0.5f : static_cast<float>(raisesTotal) / activas;
  }

  /// Fracción de veces que cede ante una apuesta. Alto = se le puede farolear.
  float foldToRaise() const {
    return vecesRaised == 0 ? 0.5f : static_cast<float>(foldsARaise) / vecesRaised;
  }

  void empezarMano() {
    ++manosTotal;
    vpipEstaMano = false;
  }

  /// @param hayApuesta Tenía delante una apuesta o subida (la ciega no lo es).
  /// @param cantidad   Fichas que puso; @param boteAntes el bote justo antes.
  void registrar(TipoAccion accion, Rondas ronda, bool hayApuesta, int cantidad, int boteAntes) {
    const bool sube = accion == TipoAccion::RAISE || accion == TipoAccion::ALL_IN;
    const bool iguala = accion == TipoAccion::CALL;
    const bool retira = accion == TipoAccion::FOLD;
    if ((sube || iguala) && !vpipEstaMano) {
      ++manosVPIP;
      vpipEstaMano = true;
    }
    if (sube) ++raisesTotal;
    if (iguala) ++callsTotal;
    if (hayApuesta) {
      ++vecesRaised;
      if (retira) ++foldsARaise;
    }
    if (ronda == Rondas::PREFLOP) {
      if (hayApuesta) {
        ++preAnteSubida;
        if (sube) ++preResube;
        if (iguala) ++prePaga;
      } else {
        ++preSinSubida;
        if (sube) ++preAbre;
      }
      if (sube && (accion == TipoAccion::ALL_IN || cantidad > 4 * boteAntes)) ++preEnormes;
    } else if (hayApuesta) {
      ++postAnte;
      if (retira) ++postRetira;
      if (sube) ++postResube;
    } else {
      ++postLibre;
      if (sube) ++postApuesta;
    }
  }
};

/// Una acción de la mano en curso (ver GameState::historialMano).
struct JugadaMano {
  std::string nombre;
  Rondas      ronda = Rondas::PREFLOP;
  TipoAccion  tipo = TipoAccion::CHECK;  ///< Un all-in que solo iguala consta como CALL.
  int         aPagar = 0;                ///< Lo que le faltaba para igualar.
  int         cantidad = 0;              ///< Fichas que puso.
  int         boteAntes = 0;
  int         apuestaTotal = 0;          ///< Apuesta más alta de la ronda después de su acción.
  int         subidasAntes = 0;          ///< Apuestas y subidas de esta ronda antes de la suya.
};

/// Un rival que sigue en la mano (ver GameState::rivales).
struct RivalEnMano {
  std::string nombre;
  int         saldo = 0;
  int         apuestaRonda = 0;
  bool        allIn = false;
  bool        despuesDeMi = false;  ///< Habla después que yo en las calles tras el flop.
};

/**
 * @brief Fotografía del estado público de la mesa en el momento del turno.
 *
 * Se pasa a decidirAccion() tanto en modo local (Bot/Persona) como en modo
 * red (NetworkPlayer la serializa para enviarla al cliente).
 */
struct GameState {
  std::vector<Carta> cartasComunitarias;
  int     boteTotal;
  int     apuestaAIgualar;        ///< Apuesta más alta actual que los demás deben igualar.
  int     miApuestaEnRonda;
  int     miSaldo;
  int     numJugadoresActivos;
  Rondas  rondaActual;
  int     ciegaGrande;            ///< Para calcular el raise mínimo en No-Limit.
  ReglasJuego reglas;
  int     jugadoresPendientes;    ///< Jugadores que actúan DESPUÉS de este en la ronda actual.
  int     raisesRivalesEstaMano;  ///< Raises totales en la mano (para modelado de rango en IA).
  bool    accionAnteriorFueCheck; ///< El jugador anterior pasó (señal de debilidad).
  std::string nombreActual;       ///< Nombre del jugador que debe actuar ahora.
  std::string ultimoAgresorNombre; ///< Nombre de quien hizo el último RAISE/ALL_IN en la mano ("" si nadie subió aún).
  /// Jugadas de ESTA ronda de apuestas en orden ("Ana ➜ RAISE (40)") -- solo
  /// contexto narrativo para quien lo necesite (hoy: BotLLM). Vacío al
  /// empezar cada ronda nueva; Persona/NetworkPlayer/Bot no lo usan. Al
  /// final a propósito, por la misma razón que TipoBots en ReglasJuego.
  std::vector<std::string> historialRonda;
  /// Todo lo que ha hecho cada uno en ESTA mano (sin las ciegas), en orden: de aquí
  /// deducen los bots qué puede llevar cada rival.
  std::vector<JugadaMano> historialMano;
  /// Los demás que siguen en la mano, incluidos los que ya están all-in.
  std::vector<RivalEnMano> rivales;
};

// ── Estructuras de persistencia ───────────────────────────────────────────────

/// Snapshot de un jugador para guardar/cargar partida.
struct JugadorSnapshot {
  std::string nombre;
  int         saldo;
  bool        esBot;
  int         comportamiento;
  PlayerState estado;
  // 0 = invitado o bot (los bots nunca llevan cuenta, ver Bot.cpp) -- para
  // que LISTAR_GUARDADAS/CARGAR_PARTIDA/RENOMBRAR_GUARDADA/BORRAR_GUARDADA
  // en el servidor puedan restringir una partida guardada a las cuentas
  // reales que jugaron en ella (ver FileManager::guardarPartida()).
  // Ficheros .pok viejos (de antes de este campo) lo leen como 0 sin más.
  int accountId = 0;
};

/// Snapshot completo de la partida para guardar/cargar.
struct PartidaSnapshot {
  int  manoActual;
  int  objetivoManos;
  int  ciegaGrande;
  std::vector<JugadorSnapshot> jugadores;
  bool supervisor;
  ReglasJuego reglas;

  // Metadatos de sala (host, público/privado, código) -- ausentes en
  // ficheros .pok de antes de este campo, que cargan con estos defaults
  // (mismo criterio que accountId==0 arriba): hostNombre vacío deja que
  // el servidor caiga al comportamiento antiguo ("primero en conectar
  // es host"), y salaPublica=true reproduce lo que desktop ya mandaba
  // siempre antes de que este dato se guardase de verdad.
  std::string hostNombre;
  bool        salaPublica = true;
  std::string salaCodigo;
  /// Quienes habían recomprado antes de guardar (no pueden ganar la partida). Fuera
  /// del checksum, como el resto de metadatos: un .pok viejo simplemente no lo trae.
  std::vector<std::string> recompraron;
};

// ── Estructuras de estadísticas ───────────────────────────────────────────────

/// Registro de eliminación de un jugador (para el historial).
struct JugadorFinStats {
  std::string nombre;
  std::string manoEliminacion;  ///< Número de mano en que fue eliminado ("X" si sobrevivió).
  int         accountId = 0;    ///< 0 = invitado -- ver Player::getAccountId(). Para player_stats.
  int         saldoFinal = 0;   ///< Saldo de ESTE jugador al terminar (no solo el del ganador).
};

/// Estadísticas finales de una partida completa (para historial.log y,
/// desde net/, para actualizar player_stats de quien tenga cuenta).
struct PartidaStats {
  std::string fechaHora;
  std::string ganadorNombre;
  int         saldoFinal;
  int         saldoInicial = 0;  ///< Fijo para toda la partida (rebuys aparte, ver comentario en NetworkObserver::actualizarStatsCuentas).
  int         manosJugadas;
  std::string mejorManoNombre;   ///< Nombre de la mejor mano conseguida en la partida.
  std::string mejorManoJugador;  ///< Quién consiguió la mejor mano.
  std::vector<JugadorFinStats> historialJugadores;
};

/// Referencia a un archivo de partida guardada (para la lista de guardados).
struct ArchivoGuardado {
    std::string nombre;
    std::string fecha;
};
