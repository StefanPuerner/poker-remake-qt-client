#include "../include/Bot.hpp"

#include <algorithm>
#include <chrono>
#include <random>
#include <thread>

namespace {

// thread_local: en el servidor cada sala corre en su propio hilo.
std::mt19937& azar() {
  static thread_local std::mt19937 gen(std::random_device{}());
  return gen;
}

}  // namespace

bool Bot::delaySimuladoActivo_ = true;

Bot::Bot(const std::string& nombre, int saldo)
    : Bot(nombre, saldo, static_cast<Comportamiento>(azar()() % 5)) {}

Bot::Bot(const std::string& nombre, int saldo, Comportamiento nivel)
    : Player(nombre, saldo), nivel_(nivel) {}

Accion Bot::decidirAccion(const GameState& state) {
  ContextoBot ctx;
  ctx.dificultad = usaDificultadPropia_ ? dificultadPropia_ : state.reglas.dificultadBots;
  ctx.nivel = nivel_;
  ctx.perfiles = &perfiles_;
  // Lo que he hecho yo en esta mano: subidas en esta calle, y si llevé la iniciativa
  // antes del flop (fui el último en subir).
  for (const JugadaMano& m : state.historialMano) {
    if (m.tipo != TipoAccion::RAISE) continue;
    if (m.ronda == Rondas::PREFLOP) ctx.fuiAgresorPreflop = m.nombre == nombre_;
    if (m.ronda == state.rondaActual && m.nombre == nombre_) ++ctx.numRaisesMiosEnRonda;
  }

  const Accion elegida = DecisionEngine::pensar(state, cartasPropias_, ctx);

  // Tiempo de reflexión simulado: 1-3 segundos.
  if (delaySimuladoActivo_) {
    std::this_thread::sleep_for(std::chrono::milliseconds(1000 + static_cast<int>(azar()() % 2001)));
  }
  return elegida;
}

Comportamiento Bot::getNivel() const { return nivel_; }

void Bot::setNivel(Comportamiento nivel) { nivel_ = nivel; }

void Bot::iniciarManoJugador(const std::string& nombre) { perfiles_[nombre].empezarMano(); }

void Bot::registrarAccion(const std::string& nombre, TipoAccion accion, Rondas ronda,
                          bool hayApuesta, int cantidad, int boteAntes) {
  perfiles_[nombre].registrar(accion, ronda, hayApuesta, cantidad, boteAntes);
}
