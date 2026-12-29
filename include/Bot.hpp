/**
 * @file Bot.hpp
 * @brief Jugador controlado por IA, con un carácter fijo y memoria de sus rivales.
 */
#pragma once

#include <map>
#include <string>

#include "Player.hpp"
#include "DecisionEngine.hpp"

/**
 * @brief Jugador controlado por la IA.
 *
 * Delega la decisión en DecisionEngine. Su carácter (Comportamiento) se sortea al
 * crearlo y no cambia: así se puede aprender cómo juega cada uno. Recuerda lo que
 * ha hecho cada rival durante toda la partida.
 */
class Bot : public Player {
 public:
  Bot(const std::string& nombre, int saldo);
  Bot(const std::string& nombre, int saldo, Comportamiento nivel);

  Accion decidirAccion(const GameState& state) override;

  /// Fija la dificultad de ESTE bot, por encima de la de las reglas de la
  /// partida (que es la de todos). Sirve para enfrentar dificultades entre sí
  /// (benchmark); en una partida real no se usa.
  void setDificultad(DificultadBots d) { dificultadPropia_ = d; usaDificultadPropia_ = true; }

  Comportamiento getNivel() const;
  void setNivel(Comportamiento nivel);

  // ── Memoria de los rivales ───────────────────────────────────────────────

  /// Marca el inicio de una nueva mano para el jugador @p nombre.
  void iniciarManoJugador(const std::string& nombre) override;

  /// Registra una acción de @p nombre para actualizar su perfil estadístico.
  ///
  /// @p cantidad y @p boteAntes (importe puesto y bote justo antes de esa
  /// acción) permiten medir el tamaño de sus apuestas; 0 = no disponible.
  void registrarAccion(const std::string& nombre, TipoAccion accion,
                       Rondas ronda, bool hayApuesta, int cantidad = 0, int boteAntes = 0) override;

  /// @return Mapa de perfiles estadísticos indexado por nombre de jugador.
  const std::map<std::string, PerfilJugador>& getPerfiles() const {
    return perfiles_;
  }

  /**
   * @brief Desactiva el delay artificial de "reflexión" (1-3s) en decidirAccion().
   *
   * Solo para herramientas headless (benchmark de IA): simular miles de manos
   * con el delay real tardaría horas. No usar en partidas reales.
   */
  static void setDelaySimuladoActivo(bool activo) { delaySimuladoActivo_ = activo; }

 private:
  static bool delaySimuladoActivo_;
  Comportamiento nivel_;
  DificultadBots dificultadPropia_ = DificultadBots::NORMAL;
  bool           usaDificultadPropia_ = false;
  std::map<std::string, PerfilJugador> perfiles_; ///< Historial estadístico de rivales.
};
