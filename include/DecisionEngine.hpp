/**
 * @file DecisionEngine.hpp
 * @brief Motor de decisión de la IA: calcula la acción de un Bot.
 *
 * Tercera versión (2026-12-28, ver docs/plan-bots-2.md):
 *
 *  1. **Qué lleva cada rival** se deduce de TODO lo que ha hecho en la mano, desde
 *     antes del flop: cada acción deja una franja de manos o pesa más las fuertes,
 *     según su tamaño. Los proyectos cuentan. Lo observado en manos anteriores
 *     (PerfilJugador) corrige lo típico: quien apuesta siempre deja de asustar.
 *  2. **Se elige la jugada por lo que se espera ganar** (pasar, igualar o varios
 *     tamaños de subida), simulando la mano contra esas cartas y estimando quién
 *     seguiría. Jugarse la pila cuesta un poco, en proporción a lo arriesgado.
 *  3. **Todo importe sale de los límites reales de la partida** (calcularLimitesRaise).
 *
 * La dificultad son rasgos (cuánto lee, cuánto se equivoca, cuánto farolea); el
 * carácter (Comportamiento), un estilo fijo por bot que no lo hace mejor ni peor.
 */
#pragma once

#include <map>
#include <string>
#include <vector>

#include "Analyzer.hpp"
#include "Carta.hpp"
#include "GameTypes.hpp"

/// Carácter de un Bot, fijo toda la partida. Se guarda como número en las partidas
/// guardadas: los nuevos van al final.
enum class Comportamiento { SEGURO, EQUILIBRADO, AGRESIVO, PAGADOR, TRAMPOSO };

/// Todo lo que el Bot aporta a una decisión además del estado de la mesa.
struct ContextoBot {
  DificultadBots dificultad = DificultadBots::NORMAL;
  Comportamiento nivel = Comportamiento::EQUILIBRADO;
  int numRaisesMiosEnRonda = 0;       ///< Subidas propias en la calle actual (tope).
  bool fuiAgresorPreflop = false;     ///< Subí antes del flop (para la apuesta de continuación).
  const std::map<std::string, PerfilJugador>* perfiles = nullptr;  ///< Rivales observados; FACIL no los usa.
};

/// Resultado numérico "duro" que el motor ya calcula para decidir, expuesto
/// sin decidir una acción -- para caminos de decisión externos (ver BotLLM)
/// que quieren este contexto en vez de recalcularlo a su manera. Usa
/// exactamente los mismos helpers internos que pensar(): no es un cálculo
/// paralelo ni puede desviarse del comportamiento real del motor.
struct ContextoNumerico {
  bool   esPreflop = true;
  double percentilPreflop = 0.5;  ///< Válido si esPreflop (0-1, 1 = mejor mano inicial posible).
  double equity = 0.5;            ///< Válido si !esPreflop: equity contra el rango ponderado del rival.
  double fuerzaAhora = 0.5;       ///< Válido si !esPreflop: fuerza SIN ponderar sobre la mesa actual.
  double equityRequerida = 0.0;   ///< Equity mínima para igualar (0 si no hay apuesta pendiente).
  bool   proyecto = false;        ///< La equity supera con mucho la fuerza actual (mano por hacer).
};

class DecisionEngine {
 public:
  /// Punto de entrada principal.
  static Accion pensar(const GameState& state, const std::vector<Carta>& cartasPropias,
                       const ContextoBot& ctx);

  /// Mismo cálculo que pensar() (equity vs rango ponderado, pot odds,
  /// percentil preflop) pero sin decidir una acción -- ver ContextoNumerico.
  static ContextoNumerico evaluarContexto(const GameState& state,
                                          const std::vector<Carta>& cartasPropias,
                                          const ContextoBot& ctx);

  /// Compatibilidad: usa state.reglas.dificultadBots como dificultad.
  static Accion pensarAccion(const GameState& state, Comportamiento nivel, int saldo,
                             const std::vector<Carta>& cartasPropias,
                             int numRaisesMiosEnRonda,
                             const std::map<std::string, PerfilJugador>* perfiles = nullptr);

  // ── Utilidades expuestas (también para los tests) ────────────────────────

  /// Percentil (0-1, 1 = mejor) de una mano inicial entre las 1326 posibles.
  static double percentilPreflop(const Carta& a, const Carta& b);

  /**
   * @brief Puntuación rápida de la mejor mano de 5 entre @p n cartas (5-7).
   * Las cartas se codifican como valor*4+palo con valor 0-12 (2..As) y palo 0-3.
   * Solo sirve para COMPARAR entre sí (mayor = mejor); no coincide con
   * Analyzer::HandResult::score, pero ordena igual (lo verifica un test).
   */
  static long long puntuarRapido(const int* cartas, int n);

  /// Codifica una Carta como valor*4+palo (0..51).
  static int codificar(const Carta& c);
};
