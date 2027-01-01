#include "../include/DecisionEngine.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <random>

#include "../include/ReglasRaise.hpp"

// ═════════════════════════════════════════════════════════════════════════════
//  Utilidades: azar, evaluador rápido, percentil preflop
// ═════════════════════════════════════════════════════════════════════════════

namespace {

// thread_local: cada sala (hilo) tiene su propio generador -- ver el comentario
// equivalente en Bot.cpp.
std::mt19937& generador() {
  static thread_local std::mt19937 gen(std::random_device{}());
  return gen;
}

double unif() {
  return std::uniform_real_distribution<double>(0.0, 1.0)(generador());
}

double sigmoide(double x) { return 1.0 / (1.0 + std::exp(-x)); }

/// Mayor carta de una escalera dentro de una máscara de valores (bit 12 = As),
/// contando el As como 1 (rueda). -1 si no hay escalera.
int altaEscalera(int mascara) {
  int m = (mascara << 1) | ((mascara >> 12) & 1);  // bit j = valor j-1; bit 0 = As bajo
  for (int h = 13; h >= 4; --h) {
    if (((m >> (h - 4)) & 31) == 31) return h - 1;
  }
  return -1;
}

/// Los @p cuantas valores más altos de la máscara, de mayor a menor.
int tomarAltos(int mascara, int cuantas, int* fuera) {
  int n = 0;
  for (int v = 12; v >= 0 && n < cuantas; --v) {
    if (mascara & (1 << v)) fuera[n++] = v;
  }
  return n;
}

long long empaquetar(int categoria, const int* k, int m) {
  long long v = categoria;
  for (int i = 0; i < 5; ++i) v = v * 13 + (i < m ? k[i] : 0);
  return v;
}

}  // namespace

int DecisionEngine::codificar(const Carta& c) {
  int valor = static_cast<int>(c.getValor()) - 2;
  int palo = static_cast<int>(c.getPalo()) - static_cast<int>(Palo::CORAZONES);
  return valor * 4 + (palo & 3);
}

long long DecisionEngine::puntuarRapido(const int* cartas, int n) {
  int cntV[13] = {0};
  int cntP[4] = {0};
  int mascP[4] = {0};
  int mascV = 0;
  for (int i = 0; i < n; ++i) {
    int v = cartas[i] >> 2, p = cartas[i] & 3;
    ++cntV[v];
    ++cntP[p];
    mascP[p] |= 1 << v;
    mascV |= 1 << v;
  }

  // Escalera de color.
  for (int p = 0; p < 4; ++p) {
    if (cntP[p] >= 5) {
      int h = altaEscalera(mascP[p]);
      if (h >= 0) {
        int k[1] = {h};
        return empaquetar(8, k, 1);
      }
    }
  }

  int poker = -1;
  int trios[3], nt = 0, parejas[3], np = 0;
  for (int v = 12; v >= 0; --v) {
    if (cntV[v] == 4) poker = v;
    else if (cntV[v] == 3) { if (nt < 3) trios[nt++] = v; }
    else if (cntV[v] == 2) { if (np < 3) parejas[np++] = v; }
  }

  if (poker >= 0) {
    int resto = mascV & ~(1 << poker);
    int k[2] = {poker, 0};
    int alto[1];
    if (tomarAltos(resto, 1, alto) > 0) k[1] = alto[0];
    return empaquetar(7, k, 2);
  }

  if (nt >= 1 && (nt >= 2 || np >= 1)) {
    int par = -1;
    if (nt >= 2) par = trios[1];
    if (np >= 1) par = std::max(par, parejas[0]);
    int k[2] = {trios[0], par};
    return empaquetar(6, k, 2);
  }

  for (int p = 0; p < 4; ++p) {
    if (cntP[p] >= 5) {
      int k[5];
      int m = tomarAltos(mascP[p], 5, k);
      return empaquetar(5, k, m);
    }
  }

  int h = altaEscalera(mascV);
  if (h >= 0) {
    int k[1] = {h};
    return empaquetar(4, k, 1);
  }

  if (nt >= 1) {
    int resto = mascV & ~(1 << trios[0]);
    int k[3] = {trios[0], 0, 0};
    int alt[2];
    int m = tomarAltos(resto, 2, alt);
    for (int i = 0; i < m; ++i) k[1 + i] = alt[i];
    return empaquetar(3, k, 3);
  }

  if (np >= 2) {
    int resto = mascV & ~(1 << parejas[0]) & ~(1 << parejas[1]);
    int k[3] = {parejas[0], parejas[1], 0};
    int alt[1];
    if (tomarAltos(resto, 1, alt) > 0) k[2] = alt[0];
    return empaquetar(2, k, 3);
  }

  if (np == 1) {
    int resto = mascV & ~(1 << parejas[0]);
    int k[4] = {parejas[0], 0, 0, 0};
    int alt[3];
    int m = tomarAltos(resto, 3, alt);
    for (int i = 0; i < m; ++i) k[1 + i] = alt[i];
    return empaquetar(1, k, 4);
  }

  int k[5];
  int m = tomarAltos(mascV, 5, k);
  return empaquetar(0, k, m);
}

namespace {

/// Puntuación tipo Chen de una mano inicial (más alto = mejor).
double puntuarChen(int v1, int v2, bool suited) {  // v = 0..12 (2..As)
  int alto = std::max(v1, v2), bajo = std::min(v1, v2);
  auto valorAlto = [](int v) {
    switch (v) {
      case 12: return 10.0;
      case 11: return 8.0;
      case 10: return 7.0;
      case 9:  return 6.0;
      default: return (v + 2) / 2.0;
    }
  };
  double pts = valorAlto(alto);
  if (alto == bajo) return std::max(5.0, pts * 2.0);
  if (suited) pts += 2.0;
  int hueco = alto - bajo - 1;
  if (hueco == 1) pts -= 1.0;
  else if (hueco == 2) pts -= 2.0;
  else if (hueco == 3) pts -= 4.0;
  else if (hueco >= 4) pts -= 5.0;
  if (hueco <= 1 && alto < 10) pts += 1.0;  // proyecto de escalera sin pasar de la reina
  return std::ceil(pts);
}

/// Puntuaciones de las 1326 manos iniciales, ordenadas (se calcula una vez).
const std::vector<double>& tablaChen() {
  static const std::vector<double> tabla = [] {
    std::vector<double> t;
    t.reserve(1326);
    for (int a = 0; a < 52; ++a) {
      for (int b = a + 1; b < 52; ++b) {
        t.push_back(puntuarChen(a >> 2, b >> 2, (a & 3) == (b & 3)));
      }
    }
    std::sort(t.begin(), t.end());
    return t;
  }();
  return tabla;
}

}  // namespace

double DecisionEngine::percentilPreflop(const Carta& a, const Carta& b) {
  int ca = codificar(a), cb = codificar(b);
  double s = puntuarChen(ca >> 2, cb >> 2, (ca & 3) == (cb & 3));
  const auto& t = tablaChen();
  auto lo = std::lower_bound(t.begin(), t.end(), s);
  auto hi = std::upper_bound(t.begin(), t.end(), s);
  double debajo = static_cast<double>(lo - t.begin());
  double iguales = static_cast<double>(hi - lo);
  return (debajo + 0.5 * iguales) / static_cast<double>(t.size());
}

// ═════════════════════════════════════════════════════════════════════════════
//  Rasgos: la dificultad (cómo de bien juega) y el carácter (cómo le gusta jugar)
// ═════════════════════════════════════════════════════════════════════════════

namespace {

/// La dificultad son rasgos de juego, no "cuánto calcula".
struct Rasgos {
  int simulaciones;    ///< Muestras Monte Carlo (más = menos ruido en la equity).
  bool leeLaMano;      ///< Deduce qué lleva cada uno de lo que ha ido haciendo.
  double paciencia;    ///< Ocasiones que necesita ver para fiarse de lo observado (0 = no observa).
  double margen;       ///< Ventaja que exige al igualar, en fracción de bote (negativo = paga de más).
  double ruido;        ///< Error al comparar jugadas, en fracción de bote.
  double faroles;      ///< Frecuencia base de farol cuando no le sale ni bien ni mal.
  double apertura;     ///< Anchura de las manos con las que abre.
  double limp;         ///< Fracción de manos con las que solo iguala la ciega.
  double k3bet;        ///< Anchura con la que vuelve a subir antes del flop.
  double riesgo;       ///< Miedo a jugarse la pila (ver Mesa::riesgo).
  double timidez;      ///< Reparo a subir sobre una apuesta, en fracción de bote.
  bool variaTamano;    ///< Varía lo que apuesta; si no, se le nota la mano.
};

Rasgos rasgosDe(DificultadBots d) {
  switch (d) {
    case DificultadBots::FACIL:
      return {150, false, 0.0, -0.05, 0.10, 0.04, 0.80, 0.34, 0.10, 1.5, 0.25, false};
    case DificultadBots::NORMAL:
      return {300, true, 6.0, -0.04, 0.07, 0.30, 0.95, 0.16, 0.16, 1.20, 0.10, true};
    default:  // EXPERTO
      return {500, true, 5.0, 0.005, 0.015, 0.70, 1.05, 0.06, 0.20, 0.80, 0.08, true};
  }
}

/// El carácter no hace jugar mejor ni peor: desplaza las mismas decisiones.
struct Caracter {
  double apertura = 1.0;
  double faroles = 1.0;
  double margen = 0.0;  ///< Se suma a Rasgos::margen.
  double limp = 1.0;
  double tamano = 1.0;  ///< Apuestas más grandes o más pequeñas.
  double lento = 0.0;   ///< Frecuencia con la que esconde una mano muy fuerte.
};

Caracter caracterDe(Comportamiento c) {
  switch (c) {
    case Comportamiento::SEGURO:   return {0.75, 0.50, 0.020, 0.7, 0.95, 0.05};
    case Comportamiento::AGRESIVO: return {1.25, 1.60, -0.005, 0.5, 1.15, 0.03};
    case Comportamiento::PAGADOR:  return {0.85, 0.35, -0.045, 1.8, 0.90, 0.12};
    case Comportamiento::TRAMPOSO: return {1.00, 1.35, 0.000, 1.2, 1.00, 0.45};
    default:                       return {1.00, 1.00, 0.000, 1.0, 1.00, 0.10};
  }
}

double gauss() { return std::normal_distribution<double>(0.0, 1.0)(generador()); }

/// Frecuencia estimada: parte de la típica y se acerca a la observada según se
/// acumulan ocasiones. Con paciencia 0 no se aprende nada.
double frecuencia(double tipica, int veces, int ocasiones, double paciencia) {
  if (paciencia <= 0.0 || ocasiones <= 0) return tipica;
  return (tipica * paciencia + veces) / (paciencia + ocasiones);
}

}  // namespace

// ═════════════════════════════════════════════════════════════════════════════
//  Qué puede llevar cada rival
// ═════════════════════════════════════════════════════════════════════════════

namespace {

/// Percentil preflop de cada pareja de cartas, calculado una sola vez.
const std::array<float, 52 * 52>& tablaPercentiles() {
  static const std::array<float, 52 * 52> tabla = [] {
    std::array<float, 52 * 52> t{};
    const auto& orden = tablaChen();
    for (int a = 0; a < 52; ++a) {
      for (int b = 0; b < 52; ++b) {
        if (a == b) continue;
        const double s = puntuarChen(a >> 2, b >> 2, (a & 3) == (b & 3));
        const auto lo = std::lower_bound(orden.begin(), orden.end(), s) - orden.begin();
        const auto hi = std::upper_bound(orden.begin(), orden.end(), s) - orden.begin();
        t[static_cast<std::size_t>(a * 52 + b)] =
            static_cast<float>(0.5 * static_cast<double>(lo + hi) / static_cast<double>(orden.size()));
      }
    }
    return t;
  }();
  return tabla;
}

/// Probabilidad aproximada de completar color o escalera con lo que falta.
double opcionDeProyecto(const int* cartas, int n) {
  if (n < 5 || n > 6) return 0.0;  // solo flop y turn
  int palos[4] = {0}, mascara = 0;
  for (int i = 0; i < n; ++i) {
    ++palos[cartas[i] & 3];
    mascara |= 1 << (cartas[i] >> 2);
  }
  const bool turn = n == 6;
  double p = 0.0;
  for (int k = 0; k < 4; ++k) {
    if (palos[k] == 4) p = turn ? 0.20 : 0.36;
  }
  if (altaEscalera(mascara) < 0) {
    int huecos = 0;
    for (int v = 0; v < 13; ++v) {
      if (!(mascara & (1 << v)) && altaEscalera(mascara | (1 << v)) >= 0) ++huecos;
    }
    if (huecos >= 2) p = std::max(p, turn ? 0.17 : 0.31);
    else if (huecos == 1) p = std::max(p, turn ? 0.08 : 0.16);
  }
  return p;
}

struct Combo {
  int a, b;
  float ph;  ///< Percentil antes del flop.
};

/// Fuerza de cada combinación en una calle: percentil 0-1, contando los proyectos.
struct FuerzaCalle {
  std::vector<float> q;
  bool lista = false;
};

/// Un rival y lo que creemos que lleva.
struct RivalLeido {
  std::vector<double> acumulado;  ///< Pesos acumulados sobre los combos.
  double suma = 0.0;
  double saldo = 0.0;
  double falta = 0.0;       ///< Lo que le falta para igualar la apuesta actual.
  double anchoPre = 1.0;    ///< Fracción de manos que representa antes del flop.
  bool allIn = false;
  bool haActuado = false;   ///< Ya ha hablado en esta mano.
  const PerfilJugador* perfil = nullptr;
};

/// Una mano simulada: qué parte del bote me llevo y qué tiene cada rival.
struct Muestra {
  float parte;       ///< Contra todos a la vez.
  float gano[8];     ///< Contra cada uno por separado (0, 0.5 o 1).
  float fuerza[8];   ///< Percentil de cada uno (preflop o sobre la mesa actual).
};

/// Lo que se sabe de la mano desde mi sitio.
struct Lectura {
  std::vector<RivalLeido> rivales;
  std::vector<Muestra> muestras;
  double equity = 0.5;
  double fuerzaAhora = 0.5;
};

class Lector {
 public:
  Lector(const GameState& st, const std::array<int, 2>& mias, const std::vector<int>& mesa,
         const ContextoBot& ctx, const Rasgos& rg)
      : st_(st), mias_(mias), mesa_(mesa), rg_(rg), BB_(std::max(1, st.ciegaGrande)) {
    usadas_ = (1ULL << mias[0]) | (1ULL << mias[1]);
    for (int c : mesa) usadas_ |= 1ULL << c;
    int libres[52];
    int nl = 0;
    for (int c = 0; c < 52; ++c) {
      if (!(usadas_ & (1ULL << c))) libres[nl++] = c;
    }
    const auto& ph = tablaPercentiles();
    combos_.reserve(static_cast<std::size_t>(nl * (nl - 1) / 2));
    for (int i = 0; i < nl; ++i) {
      for (int j = i + 1; j < nl; ++j) {
        combos_.push_back({libres[i], libres[j], ph[static_cast<std::size_t>(libres[i] * 52 + libres[j])]});
      }
    }
    perfiles_ = rg.paciencia > 0.0 ? ctx.perfiles : nullptr;
  }

  Lectura leer() {
    Lectura l;
    prepararRivales(l);
    if (mesa_.size() >= 3) l.fuerzaAhora = fuerzaPropia();
    simular(l);
    return l;
  }

 private:
  const GameState& st_;
  const std::array<int, 2>& mias_;
  const std::vector<int>& mesa_;
  const Rasgos& rg_;
  const int BB_;
  std::uint64_t usadas_ = 0;
  std::vector<Combo> combos_;
  FuerzaCalle calles_[3];
  const std::map<std::string, PerfilJugador>* perfiles_ = nullptr;
  bool caraACara_ = false;  ///< La mano se empezó entre dos.

  const PerfilJugador* perfilDe(const std::string& nombre) const {
    if (!perfiles_) return nullptr;
    auto it = perfiles_->find(nombre);
    return it == perfiles_->end() ? nullptr : &it->second;
  }

  /// Percentil de cada combo con las @p n primeras comunitarias.
  const std::vector<float>& fuerzaEn(int n) {
    FuerzaCalle& f = calles_[n - 3];
    if (f.lista) return f.q;
    const std::size_t total = combos_.size();
    std::vector<std::pair<long long, std::uint32_t>> orden(total);
    f.q.assign(total, 0.0f);
    int buf[7];
    for (int i = 0; i < n; ++i) buf[i] = mesa_[static_cast<std::size_t>(i)];
    for (std::size_t i = 0; i < total; ++i) {
      buf[n] = combos_[i].a;
      buf[n + 1] = combos_[i].b;
      orden[i] = {DecisionEngine::puntuarRapido(buf, n + 2), static_cast<std::uint32_t>(i)};
    }
    std::sort(orden.begin(), orden.end());
    for (std::size_t i = 0; i < total;) {
      std::size_t j = i;
      while (j < total && orden[j].first == orden[i].first) ++j;
      const float q = static_cast<float>(0.5 * static_cast<double>(i + j) / static_cast<double>(total));
      for (std::size_t k = i; k < j; ++k) f.q[orden[k].second] = q;
      i = j;
    }
    if (n < 5) {
      // Un proyecto se juega como una mano mejor de lo que es ahora.
      for (std::size_t i = 0; i < total; ++i) {
        buf[n] = combos_[i].a;
        buf[n + 1] = combos_[i].b;
        const double p = opcionDeProyecto(buf, n + 2);
        f.q[i] = static_cast<float>(1.0 - (1.0 - f.q[i]) * (1.0 - 1.3 * p));
      }
    }
    f.lista = true;
    return f.q;
  }

  double fuerzaPropia() const {
    int buf[7];
    const int n = static_cast<int>(mesa_.size());
    for (int i = 0; i < n; ++i) buf[i] = mesa_[static_cast<std::size_t>(i)];
    buf[n] = mias_[0];
    buf[n + 1] = mias_[1];
    const long long mio = DecisionEngine::puntuarRapido(buf, n + 2);
    double batidos = 0.0;
    for (const Combo& c : combos_) {
      buf[n] = c.a;
      buf[n + 1] = c.b;
      const long long suyo = DecisionEngine::puntuarRapido(buf, n + 2);
      batidos += suyo < mio ? 1.0 : (suyo == mio ? 0.5 : 0.0);
    }
    return batidos / static_cast<double>(combos_.size());
  }

  // ── Antes del flop: cada acción deja una franja de manos ────────────────
  void leerPreflop(std::vector<double>& w, const JugadaMano& m, RivalLeido& r, bool caraACara) const {
    const double veces = static_cast<double>(m.apuestaTotal) / BB_;  // apuesta en ciegas
    const PerfilJugador* p = r.perfil;
    const double k = p ? rg_.paciencia : 0.0;
    auto franja = [&](double ancho, double techo) {
      ancho = std::clamp(ancho, 0.02, 1.0);
      r.anchoPre = std::min(r.anchoPre, ancho);
      for (std::size_t i = 0; i < w.size(); ++i) {
        const double ph = combos_[i].ph;
        w[i] *= 0.012 + sigmoide((ph - (1.0 - ancho)) / 0.035) * (ph > 0.95 ? techo : 1.0);
      }
    };
    if (m.tipo == TipoAccion::RAISE) {
      const bool enorme = m.cantidad > 4 * m.boteAntes;
      double tipica = m.subidasAntes == 0
                          ? std::clamp((caraACara ? 0.52 : 0.28) * std::pow(2.5 / std::max(veces, 1.2), 0.70), 0.05, 0.75)
                          : (m.subidasAntes == 1 ? 0.10 : 0.045);
      if (p) {
        if (enorme) tipica = frecuencia(tipica, p->preEnormes, p->preSinSubida + p->preAnteSubida, k);
        else if (m.subidasAntes == 0) tipica = frecuencia(tipica, p->preAbre, p->preSinSubida, k);
        else tipica = frecuencia(tipica, p->preResube, p->preAnteSubida, k);
      }
      franja(tipica, 1.0);
    } else if (m.tipo == TipoAccion::CALL && m.subidasAntes > 0) {
      double ancho = std::clamp(0.42 * std::pow(2.5 / std::max(veces, 1.2), 0.55), 0.07, 0.8);
      if (p) ancho = frecuencia(ancho, p->prePaga, p->preAnteSubida, k);
      franja(ancho, veces > 8.0 ? 1.0 : 0.45);  // con lo mejor habría vuelto a subir
    } else if (m.tipo == TipoAccion::CALL) {
      r.anchoPre = std::min(r.anchoPre, 0.7);
      for (std::size_t i = 0; i < w.size(); ++i) {
        const double ph = combos_[i].ph;
        w[i] *= (0.30 + 0.70 * sigmoide((ph - 0.35) / 0.06)) * (ph > 0.92 ? 0.35 : 1.0);
      }
    } else {
      for (std::size_t i = 0; i < w.size(); ++i) {
        if (combos_[i].ph > 0.90f) w[i] *= 0.5;  // la ciega grande no subió pudiendo
      }
    }
  }

  // ── Después del flop: cuanto más grande la apuesta, más fuerte la mano ──
  void leerPostflop(std::vector<double>& w, const JugadaMano& m, const RivalLeido& r, int nMesa) {
    const std::vector<float>& q = fuerzaEn(nMesa);
    const PerfilJugador* p = r.perfil;
    const double k = p ? rg_.paciencia : 0.0;
    // Entre dos se apuesta con mucho menos que en una mesa llena.
    const double base = caraACara_ ? 0.52 : 0.38;
    const double apuesta = p ? frecuencia(base, p->postApuesta, p->postLibre, k) : base;
    if (m.tipo == TipoAccion::RAISE) {
      const double b = static_cast<double>(m.cantidad - m.aPagar) / std::max(1, m.boteAntes + m.aPagar);
      // En Fixed-Limit todas miden lo mismo: el tamaño no dice nada.
      double g = st_.reglas.tipoLimite == TipoLimite::LIMITE_FIJO
                     ? 0.9
                     : 0.20 + 1.45 * std::pow(std::min(b, 1.0), 0.8) + 0.25 * std::max(0.0, std::min(b, 3.0) - 1.0);
      if (m.subidasAntes == 0) {
        // Quien apuesta con todo no dice nada al apostar.
        g *= std::clamp((1.0 - apuesta) / 0.62, 0.0, 1.35);
      } else {
        g += 0.55 * m.subidasAntes;
        const double resube = p ? frecuencia(0.10, p->postResube, p->postAnte, k) : 0.10;
        g *= std::clamp((1.0 - resube) / 0.90, 0.0, 1.1);
      }
      if (r.allIn) g += 0.2 * std::clamp((1.0 - apuesta) / 0.62, 0.0, 1.0);
      for (std::size_t i = 0; i < w.size(); ++i) w[i] *= std::pow(std::max(0.02, static_cast<double>(q[i])), g);
    } else if (m.tipo == TipoAccion::CALL) {
      const double b = static_cast<double>(m.aPagar) / std::max(1, m.boteAntes - m.aPagar);
      const double t = seRetira(b, r);
      for (std::size_t i = 0; i < w.size(); ++i) {
        w[i] *= (0.06 + 0.94 * sigmoide((q[i] - t) / 0.07)) * (q[i] > 0.96f ? 0.7 : 1.0);
      }
    } else if (m.tipo == TipoAccion::CHECK) {
      // Pasó: algo menos de manos fuertes, tanto menos cuanto más suele apostar.
      const double baja = std::min(0.75, 0.45 * apuesta / 0.38);
      for (std::size_t i = 0; i < w.size(); ++i) w[i] *= 1.0 - baja * sigmoide((q[i] - 0.75) / 0.05);
    }
  }

 public:
  /// Fracción de manos que un rival abandona ante una apuesta de @p b botes.
  double seRetira(double b, const RivalLeido& r) const {
    const double tipica = 0.95 * b / (1.0 + b);
    if (!r.perfil) return tipica;
    // Lo observado mezcla tamaños: se aplica como desviación sobre lo típico (0.38).
    const double visto = frecuencia(0.38, r.perfil->postRetira, r.perfil->postAnte, rg_.paciencia);
    return std::clamp(tipica + (visto - 0.38), 0.02, 0.95);
  }

 private:
  void prepararRivales(Lectura& l) {
    std::vector<RivalEnMano> vivos = st_.rivales;
    const int aPagar = std::max(0, st_.apuestaAIgualar - st_.miApuestaEnRonda);
    const bool sinHistoria = vivos.empty();
    if (sinHistoria) {
      // Estado suelto (tests, herramientas): se inventa lo mínimo coherente.
      for (int i = 1; i < std::max(2, st_.numJugadoresActivos); ++i) {
        vivos.push_back({i == 1 ? st_.ultimoAgresorNombre : std::string(), st_.miSaldo,
                         i == 1 ? st_.apuestaAIgualar : 0, false, false});
      }
    }
    if (vivos.size() > 8) vivos.resize(8);
    bool caraACara = vivos.size() == 1;
    for (const JugadaMano& m : st_.historialMano) {
      if (vivos.empty() || (m.nombre != vivos[0].nombre && m.nombre != st_.nombreActual)) caraACara = false;
    }

    caraACara_ = caraACara;

    for (std::size_t iv = 0; iv < vivos.size(); ++iv) {
      const RivalEnMano& v = vivos[iv];
      RivalLeido r;
      r.saldo = v.saldo;
      r.allIn = v.allIn;
      r.falta = std::max(0, st_.apuestaAIgualar - v.apuestaRonda);
      r.perfil = perfilDe(v.nombre);
      std::vector<double> w(combos_.size(), 1.0);

      if (sinHistoria) {
        JugadaMano m;
        m.tipo = iv == 0 && aPagar > 0 ? TipoAccion::RAISE : TipoAccion::CHECK;
        m.cantidad = aPagar;
        m.boteAntes = std::max(1, st_.boteTotal - aPagar);
        m.apuestaTotal = st_.apuestaAIgualar;
        r.haActuado = true;
        if (mesa_.size() >= 3) {
          leerPostflop(w, m, r, static_cast<int>(mesa_.size()));
        } else if (m.tipo == TipoAccion::RAISE && st_.apuestaAIgualar > BB_) {
          m.subidasAntes = std::max(0, st_.raisesRivalesEstaMano - 1);
          leerPreflop(w, m, r, caraACara);
        }
      } else {
        for (const JugadaMano& m : st_.historialMano) {
          if (m.nombre != v.nombre) continue;
          r.haActuado = true;
          if (!rg_.leeLaMano) continue;
          if (m.ronda == Rondas::PREFLOP) leerPreflop(w, m, r, caraACara);
          else leerPostflop(w, m, r, m.ronda == Rondas::FLOP ? 3 : (m.ronda == Rondas::TURN ? 4 : 5));
        }
        // FACIL no lee la mano: solo se asusta un poco de quien apostó el último.
        if (!rg_.leeLaMano && mesa_.size() >= 3) {
          const std::vector<float>& q = fuerzaEn(static_cast<int>(mesa_.size()));
          const double g = v.nombre == st_.ultimoAgresorNombre ? (caraACara ? 0.15 : 0.55) : 0.20;
          for (std::size_t i = 0; i < w.size(); ++i) w[i] *= std::pow(std::max(0.02, static_cast<double>(q[i])), g);
        } else if (!rg_.leeLaMano && v.nombre == st_.ultimoAgresorNombre) {
          for (std::size_t i = 0; i < w.size(); ++i) w[i] *= 0.1 + combos_[i].ph;
        }
      }

      r.acumulado.resize(w.size());
      for (std::size_t i = 0; i < w.size(); ++i) {
        r.suma += w[i];
        r.acumulado[i] = r.suma;
      }
      l.rivales.push_back(std::move(r));
    }
  }

  void simular(Lectura& l) {
    const int nMesa = static_cast<int>(mesa_.size());
    const std::vector<float>* q = nMesa >= 3 ? &fuerzaEn(nMesa) : nullptr;
    const int nr = static_cast<int>(l.rivales.size());
    l.muestras.reserve(static_cast<std::size_t>(rg_.simulaciones));
    double total = 0.0;
    int siete[7];
    for (int i = 0; i < nMesa; ++i) siete[i] = mesa_[static_cast<std::size_t>(i)];
    for (int s = 0; s < rg_.simulaciones; ++s) {
      std::uint64_t ocupadas = usadas_;
      int manos[8][2];
      Muestra m{};
      bool vale = true;
      for (int r = 0; r < nr && vale; ++r) {
        const RivalLeido& rv = l.rivales[static_cast<std::size_t>(r)];
        vale = false;
        for (int intento = 0; intento < 24; ++intento) {
          const double x = unif() * rv.suma;
          std::size_t idx = static_cast<std::size_t>(
              std::lower_bound(rv.acumulado.begin(), rv.acumulado.end(), x) - rv.acumulado.begin());
          if (idx >= combos_.size()) idx = combos_.size() - 1;
          const Combo& c = combos_[idx];
          if (ocupadas & ((1ULL << c.a) | (1ULL << c.b))) continue;
          manos[r][0] = c.a;
          manos[r][1] = c.b;
          ocupadas |= (1ULL << c.a) | (1ULL << c.b);
          m.fuerza[r] = q ? (*q)[idx] : c.ph;
          vale = true;
          break;
        }
      }
      if (!vale) continue;
      for (int i = nMesa; i < 5; ++i) {
        int c;
        do { c = static_cast<int>(generador()() % 52); } while (ocupadas & (1ULL << c));
        ocupadas |= 1ULL << c;
        siete[i] = c;
      }
      siete[5] = mias_[0];
      siete[6] = mias_[1];
      const long long mio = DecisionEngine::puntuarRapido(siete, 7);
      int empates = 0;
      bool pierdo = false;
      for (int r = 0; r < nr; ++r) {
        siete[5] = manos[r][0];
        siete[6] = manos[r][1];
        const long long suyo = DecisionEngine::puntuarRapido(siete, 7);
        m.gano[r] = suyo < mio ? 1.0f : (suyo == mio ? 0.5f : 0.0f);
        if (suyo > mio) pierdo = true;
        else if (suyo == mio) ++empates;
      }
      m.parte = pierdo ? 0.0f : 1.0f / static_cast<float>(1 + empates);
      total += m.parte;
      l.muestras.push_back(m);
    }
    if (!l.muestras.empty()) l.equity = total / static_cast<double>(l.muestras.size());
  }
};

}  // namespace

// ═════════════════════════════════════════════════════════════════════════════
//  Construcción de acciones (siempre dentro de los límites de la partida)
// ═════════════════════════════════════════════════════════════════════════════

namespace {

Accion accion(TipoAccion t, int cantidad = 0) { return {t, cantidad, true, ""}; }

/// Igualar (o pasar si es gratis). Si igualar cuesta todo el saldo es all-in.
Accion igualar(int aPagar, int saldo) {
  if (aPagar <= 0) return accion(TipoAccion::CHECK);
  if (aPagar >= saldo) return accion(TipoAccion::ALL_IN, saldo);
  return accion(TipoAccion::CALL, aPagar);
}

/// Sube @p extra fichas por encima de igualar, o lo más cerca que dejen las reglas
/// (No-Limit con o sin mínimo, Pot-Limit, Fixed-Limit). Si no cabe, iguala.
Accion subirExtra(const GameState& st, int saldo, int aPagar, int extra) {
  auto [minExtra, maxExtra] = calcularLimitesRaise(st, aPagar, saldo);
  if (maxExtra <= 0) return igualar(aPagar, saldo);
  extra = std::clamp(extra, minExtra, maxExtra);
  if (aPagar + extra >= saldo) return accion(TipoAccion::ALL_IN, saldo);
  return accion(TipoAccion::RAISE, aPagar + extra);
}

Accion subirA(const GameState& st, int saldo, int aPagar, int objetivoTotal) {
  return subirExtra(st, saldo, aPagar, objetivoTotal - st.apuestaAIgualar);
}

/// Igualar da menos reparo que apostar: si diera el mismo, bastaría con apostar
/// fuerte para echar a cualquiera.
constexpr double kMiedoAlIgualar = 0.2;

/// Lo que se espera ganar o perder con cada jugada, en fichas (retirarse = 0).
struct Mesa {
  const GameState& st;
  const Lectura& l;
  const Lector& lector;
  int saldo;
  int aPagar;
  double bote;      ///< Lo que puedo ganar del bote actual con mi pila.
  double posicion;  ///< Parte de mi equity que acabo cobrando (peor hablando antes).

  double miedo;     ///< Rasgos::riesgo.

  /// Nadie quiere caer en la primera mano por una ventaja mínima. Es PROPORCIONAL a
  /// propósito: exigir una equity fija al llegar a media pila hacía que, con 25 ciegas,
  /// bastara apostar para llevarse el bote (ver docs/plan-bots-2.md).
  double riesgo(double pongo) const { return miedo * pongo * (pongo / std::max(1, saldo)); }

  double alIgualar() const {
    const double c = std::min(aPagar, saldo);
    const double e = std::min(1.0, l.equity * posicion);
    return e * bote - (1.0 - e) * c - kMiedoAlIgualar * riesgo(c);
  }

  /// @param paga Probabilidad de que un rival siga: paga(rival, su percentil, lo que le cuesta).
  /// @param eqPagado Equity contra quien sigue (para distinguir valor de farol).
  template <class F>
  double alSubir(int extra, F paga, double& eqPagado) const {
    const double pongo = std::min(saldo, aPagar + extra);
    const std::size_t nr = l.rivales.size();
    double coste[8];
    for (std::size_t r = 0; r < nr; ++r) {
      const RivalLeido& rv = l.rivales[r];
      coste[r] = std::min(rv.saldo, rv.falta + pongo - std::min(aPagar, saldo));
    }
    double ev = 0.0, ganan = 0.0, pierden = 0.0;
    for (const Muestra& m : l.muestras) {
      double nadie = 1.0, venzo = 1.0, siguen = 0.0, aportan = 0.0;
      for (std::size_t r = 0; r < nr; ++r) {
        const RivalLeido& rv = l.rivales[r];
        const double p = rv.allIn ? 1.0 : paga(rv, static_cast<double>(m.fuerza[r]), coste[r]);
        nadie *= 1.0 - p;
        venzo *= 1.0 - p + p * m.gano[r];
        siguen += p;
        aportan += p * coste[r];
      }
      const double gano = std::max(0.0, venzo - nadie);
      const double pierdo = std::max(0.0, 1.0 - nadie - gano);
      // Si nadie más pudiera cubrir la subida, lo que sobra vuelve: solo se arriesga lo cubierto.
      const double extraCubierto = siguen > 1e-9 ? std::min(pongo, std::min(aPagar, saldo) + aportan / std::max(siguen, 1e-9)) : 0.0;
      ev += nadie * bote + gano * (bote + aportan / std::max(1.0 - nadie, 1e-6)) - pierdo * extraCubierto - (gano + pierdo) * riesgo(extraCubierto);
      ganan += gano;
      pierden += pierdo;
    }
    const double n = static_cast<double>(std::max<std::size_t>(1, l.muestras.size()));
    eqPagado = ganan + pierden > 1e-9 ? ganan / (ganan + pierden) : 1.0;
    return ev / n;
  }
};

/// Del bote, lo que mi pila alcanza a ganar: lo que un rival ha puesto de más
/// frente a lo que yo puedo cubrir se le devuelve.
double boteAlcanzable(const GameState& st, int saldo) {
  double bote = std::max(1, st.boteTotal);
  const int tope = st.miApuestaEnRonda + saldo;
  if (st.rivales.empty()) return std::max(1.0, bote - std::max(0, st.apuestaAIgualar - tope));
  for (const RivalEnMano& r : st.rivales) bote -= std::max(0, r.apuestaRonda - tope);
  return std::max(1.0, bote);
}

}  // namespace

// ═════════════════════════════════════════════════════════════════════════════
//  Preflop
// ═════════════════════════════════════════════════════════════════════════════

namespace {

/// Fracción de manos con las que se paga un all-in de @p ciegas.
double anchoPagaAllIn(double ciegas) { return std::clamp(1.1 / std::pow(std::max(ciegas, 1.0), 0.75), 0.05, 0.7); }

Accion decidirPreflop(const GameState& st, double ph, int saldo, const ContextoBot& ctx,
                      const Rasgos& rg, const Caracter& car, const Lector& lector, const Lectura& l) {
  const int BB = std::max(1, st.ciegaGrande);
  const int aPagar = std::max(0, st.apuestaAIgualar - st.miApuestaEnRonda);
  const int N = 1 + static_cast<int>(l.rivales.size());
  const int pila = saldo + st.miApuestaEnRonda;
  const double pilaBB = static_cast<double>(pila) / BB;
  const double ruido = rg.ruido * 0.8;
  auto dentro = [&](double ancho) { return ph + ruido * 0.5 * gauss() >= 1.0 - ancho; };

  // Quién habla después que yo en las calles siguientes: eso es la posición de
  // verdad. Las ciegas hablan las últimas ahora y las primeras después.
  int detras = 0, porHablar = 0;
  if (st.rivales.empty()) {
    detras = st.jugadoresPendientes;
    porHablar = st.jugadoresPendientes;
  } else {
    for (std::size_t i = 0; i < l.rivales.size(); ++i) {
      if (st.rivales[i].despuesDeMi && !st.rivales[i].allIn) ++detras;
      if (!l.rivales[i].haActuado && !l.rivales[i].allIn) ++porHablar;
    }
  }
  const bool enPosicion = detras == 0;

  Mesa mesa{st, l, lector, saldo, aPagar, boteAlcanzable(st, saldo), 1.0, rg.riesgo};
  auto pagaAllIn = [&](const RivalLeido& r, double q, double coste) {
    double ancho = anchoPagaAllIn((coste + (st.apuestaAIgualar - r.falta)) / BB);
    if (r.haActuado) ancho = std::max(ancho, 0.45 * r.anchoPre);
    if (r.perfil) {
      ancho = frecuencia(ancho, r.perfil->prePaga + r.perfil->preResube, r.perfil->preAnteSubida, rg.paciencia * 2.0);
    }
    return sigmoide((q - (1.0 - ancho)) / 0.04);
  };
  /// ¿Compensa meterlo todo? Solo con poca pila, o si ya casi está dentro.
  auto empujar = [&](double alternativa) {
    double eq = 0.0;
    const double ev = mesa.alSubir(saldo, pagaAllIn, eq);
    return ev > alternativa + (0.03 + ruido * 0.5 * gauss()) * mesa.bote;
  };

  const bool sinSubida = st.raisesRivalesEstaMano == 0 && st.apuestaAIgualar <= BB;
  if (sinSubida) {
    const int limpers = std::max(0, static_cast<int>(std::lround(static_cast<double>(st.boteTotal) / BB - 1.5)));
    // Manos con las que se abre, según cuántos quedan por hablar.
    double ancho;
    const bool ciegaPequena = st.miApuestaEnRonda > 0 && aPagar > 0;
    if (N == 2) ancho = ciegaPequena ? 0.62 : 0.30;
    else if (aPagar == 0) ancho = 0.16;
    else if (ciegaPequena) ancho = 0.26;
    else ancho = porHablar <= 2 ? 0.46 : (porHablar == 3 ? 0.31 : (porHablar == 4 ? 0.23 : 0.18));
    if (limpers > 0 && N > 2) ancho *= 0.70;
    ancho = std::clamp(ancho * rg.apertura * car.apertura, 0.02, 0.95);

    if (pilaBB <= 9.0 && aPagar > 0) {
      if (empujar(0.0)) return subirExtra(st, saldo, aPagar, saldo);  // hasta donde deje la regla
      return N == 2 && ph > 0.15 ? igualar(aPagar, saldo) : accion(TipoAccion::FOLD);
    }
    if (dentro(ancho) && !(ph > 0.96 && unif() < car.lento * 0.5)) {
      // 2.2-2.5 ciegas; los que solo igualaron suben un poco el precio, con tope: con
      // 25 ciegas, sumar una entera por cada uno era abrir con un quinto de la pila.
      double bb = (pilaBB < 40.0 ? 2.2 : 2.5) + (rg.variaTamano ? 0.3 * unif() : 0.3);
      bb = std::min(bb * std::clamp(car.tamano, 0.9, 1.1) + 0.6 * limpers, pilaBB < 40.0 ? 3.8 : 5.0);
      return subirA(st, saldo, aPagar, static_cast<int>(std::lround(bb * BB)));
    }
    if (aPagar == 0) return accion(TipoAccion::CHECK);
    // Igualar sin subir: completar la ciega pequeña sale barato; entrar detrás de
    // otros que igualaron, también. Abrir igualando es cosa de FACIL y del pagador.
    double iguala = rg.limp * car.limp + (limpers > 0 ? 0.12 : 0.0);
    if (ciegaPequena) iguala += N == 2 ? 0.28 : 0.22;
    if (ph >= 1.0 - ancho - iguala) return igualar(aPagar, saldo);
    return accion(TipoAccion::FOLD);
  }

  if (aPagar == 0) return accion(TipoAccion::CHECK);

  // ── Ante una subida ────────────────────────────────────────────────────
  const bool ultimaDecision = aPagar >= saldo ||
      std::all_of(l.rivales.begin(), l.rivales.end(), [](const RivalLeido& r) { return r.allIn; });
  mesa.posicion = ultimaDecision ? 1.0 : (enPosicion ? 0.97 : 0.91);
  double evIgualar = mesa.alIgualar();
  // Cada uno que falta por hablar puede volver a subir.
  evIgualar -= (rg.margen + car.margen + 0.008 * porHablar + ruido * gauss()) * (mesa.bote + aPagar);

  // El que subió, con cuántas manos lo hace.
  double anchoRival = 0.35;
  for (std::size_t i = 0; i < l.rivales.size(); ++i) {
    if (st.rivales.empty() ? i == 0 : st.rivales[i].nombre == st.ultimoAgresorNombre) anchoRival = l.rivales[i].anchoPre;
  }

  if (aPagar < saldo && pilaBB <= 12.0) {
    if (empujar(std::max(0.0, evIgualar))) return subirExtra(st, saldo, aPagar, saldo);
  } else if (aPagar < saldo && ctx.numRaisesMiosEnRonda < 2) {
    const bool yaResubida = st.raisesRivalesEstaMano >= 2;
    double ancho = std::clamp(anchoRival * rg.k3bet * car.apertura, 0.015, 0.12);
    if (yaResubida) ancho = std::clamp(anchoRival * 0.35, 0.012, 0.08);
    const bool valor = dentro(ancho) && !(unif() < car.lento * 0.6);
    // De farol, con manos que casi se retirarían y contra uno solo.
    const bool farol = !valor && !yaResubida && N == 2 && rg.faroles > 0.1 && ph > 0.45 && ph < 0.85 &&
                       unif() < 0.16 * rg.faroles * car.faroles;
    if (valor || farol) {
      const double mult = yaResubida ? 2.1 : (enPosicion ? 2.3 : 2.5);
      const int objetivo = static_cast<int>(std::lround(mult * st.apuestaAIgualar));
      // Lo que se lleve más de un tercio de la pila ya es jugársela entera.
      if (objetivo <= pila * 0.36) return subirA(st, saldo, aPagar, objetivo);
      if (valor && (ph >= 0.985 || (ph >= 0.95 && empujar(std::max(0.0, evIgualar))))) {
        return pilaBB <= 30.0 ? subirExtra(st, saldo, aPagar, saldo) : subirA(st, saldo, aPagar, objetivo);
      }
    }
  }
  return evIgualar > 0.0 ? igualar(aPagar, saldo) : accion(TipoAccion::FOLD);
}

}  // namespace

// ═════════════════════════════════════════════════════════════════════════════
//  Postflop
// ═════════════════════════════════════════════════════════════════════════════

namespace {

Accion decidirPostflop(const GameState& st, int saldo, const ContextoBot& ctx, const Rasgos& rg,
                       const Caracter& car, const Lector& lector, const Lectura& l) {
  const int aPagar = std::max(0, st.apuestaAIgualar - st.miApuestaEnRonda);
  const bool rio = st.rondaActual == Rondas::RIVER;
  int detras = 0, pueden = 0;
  double rivalMax = 0.0;
  for (std::size_t i = 0; i < l.rivales.size(); ++i) {
    if (!st.rivales.empty() && st.rivales[i].despuesDeMi && !st.rivales[i].allIn) ++detras;
    if (!l.rivales[i].allIn) {
      ++pueden;
      rivalMax = std::max(rivalMax, l.rivales[i].saldo);
    }
  }
  const bool enPosicion = st.rivales.empty() ? st.jugadoresPendientes == 0 : detras == 0;
  const bool ultima = rio || aPagar >= saldo || pueden == 0;

  Mesa mesa{st, l, lector, saldo, aPagar, boteAlcanzable(st, saldo), 1.0, rg.riesgo};
  if (!ultima) mesa.posicion = enPosicion ? 0.97 : 0.90;
  const double boteTras = mesa.bote + aPagar;
  const double E = l.equity;
  const double sigma = rg.ruido * boteTras;

  // Sin subir: pasar, o igualar frente a retirarse.
  double evQuieto;
  Accion quieto = igualar(aPagar, saldo);
  if (aPagar == 0) {
    evQuieto = std::min(1.0, E * mesa.posicion) * mesa.bote;
  } else {
    evQuieto = mesa.alIgualar() - (rg.margen + car.margen) * boteTras;
    if (evQuieto + sigma * gauss() <= 0.0) {
      evQuieto = 0.0;
      quieto = accion(TipoAccion::FOLD);
    }
  }
  if (pueden == 0 || aPagar >= saldo) return quieto;

  // Demasiadas subidas propias en la misma calle: se deja de escalar.
  auto [minExtra, maxExtra] = calcularLimitesRaise(st, aPagar, saldo);
  if (maxExtra <= 0 || ctx.numRaisesMiosEnRonda >= 3) return quieto;

  auto paga = [&](const RivalLeido& r, double q, double coste) {
    const double t = lector.seRetira(coste / boteTras, r);
    return sigmoide((q - t) / 0.07);
  };

  // Tamaños a comparar, en botes. FACIL solo conoce dos y se le nota cuál usa.
  double fracciones[4];
  int nf = 0;
  if (!rg.variaTamano) {
    fracciones[nf++] = E >= 0.75 ? 0.8 : 0.45;
  } else {
    fracciones[nf++] = aPagar > 0 ? 0.50 : 0.33;
    fracciones[nf++] = aPagar > 0 ? 0.75 : 0.50;
    fracciones[nf++] = aPagar > 0 ? 1.00 : 0.75;
    if (rg.paciencia > 0.0 && rio) fracciones[nf++] = 1.25;
  }
  // Más de lo que puede poner el rival más hondo no sirve de nada.
  const double tope = std::min<double>(maxExtra, std::max(1.0, rivalMax));
  double mejorEv = -1e18, mejorPagado = 0.0;
  int mejorExtra = 0;
  for (int i = 0; i < nf; ++i) {
    double f = fracciones[i] * car.tamano;
    if (rg.variaTamano) f *= 1.0 + 0.10 * (2.0 * unif() - 1.0);
    double extra = std::max({1.0, 0.25 * boteTras, f * boteTras});
    // Si tras apostar no queda casi nada detrás, es que ya va todo.
    if (aPagar + extra >= 0.75 * saldo) extra = saldo - aPagar;
    const int x = static_cast<int>(std::lround(std::clamp(extra, static_cast<double>(minExtra), std::max<double>(minExtra, tope))));
    double eqPagado = 0.0;
    double ev = mesa.alSubir(x, paga, eqPagado);
    // Tras apostar aún pueden subirme, y una mano regular lo pasa mal.
    if (!rio) ev -= 0.05 * boteTras * (eqPagado < 0.75 ? 1.0 : 0.0);
    if (aPagar > 0) ev -= rg.timidez * boteTras;
    ev += 0.5 * sigma * gauss();
    if (ev > mejorEv) {
      mejorEv = ev;
      mejorExtra = x;
      mejorPagado = eqPagado;
    }
  }
  // El reparo a jugarse la pila casi nunca deja volver a subir una apuesta. Con una mano
  // muy fuerte se hace igual parte de las veces: si no, bastaría apostar sin miedo a nada.
  if (aPagar > 0 && E >= 0.85 && mejorPagado >= 0.6 && unif() < 0.6 * (1.0 - car.lento)) {
    return subirExtra(st, saldo, aPagar, mejorExtra);
  }
  if (mejorEv <= evQuieto) return quieto;

  if (mejorPagado >= 0.5) {
    if (!rio && E >= 0.85 && unif() < car.lento) return quieto;
    return subirExtra(st, saldo, aPagar, mejorExtra);
  }
  // Farol: lo que gana depende de que se retiren. Con frecuencia medida, más si el
  // rival se retira de más (la ventaja crece) y si llevo la iniciativa.
  const double ventaja = (mejorEv - evQuieto) / boteTras;
  double p = rg.faroles * car.faroles * (0.35 + 3.5 * ventaja);
  if (ctx.fuiAgresorPreflop && st.rondaActual == Rondas::FLOP && aPagar == 0) p *= 1.8;
  if (ctx.numRaisesMiosEnRonda > 0) p *= 0.3;
  if (unif() < std::clamp(p, 0.0, 0.85)) return subirExtra(st, saldo, aPagar, mejorExtra);
  return quieto;
}

}  // namespace

// ═════════════════════════════════════════════════════════════════════════════
//  Punto de entrada
// ═════════════════════════════════════════════════════════════════════════════

namespace {

std::vector<int> mesaCodificada(const GameState& state) {
  std::vector<int> mesa;
  if (state.cartasComunitarias.size() < 3) return mesa;
  for (const Carta& c : state.cartasComunitarias) mesa.push_back(DecisionEngine::codificar(c));
  return mesa;
}

}  // namespace

ContextoNumerico DecisionEngine::evaluarContexto(const GameState& state,
                                                 const std::vector<Carta>& cartasPropias,
                                                 const ContextoBot& ctx) {
  ContextoNumerico out;
  if (cartasPropias.size() < 2) return out;
  out.percentilPreflop = percentilPreflop(cartasPropias[0], cartasPropias[1]);
  out.esPreflop = state.cartasComunitarias.size() < 3;

  const Rasgos rg = rasgosDe(ctx.dificultad);
  const std::array<int, 2> mias = {codificar(cartasPropias[0]), codificar(cartasPropias[1])};
  const std::vector<int> mesa = mesaCodificada(state);
  Lector lector(state, mias, mesa, ctx, rg);
  const Lectura l = lector.leer();
  out.equity = l.equity;
  out.fuerzaAhora = out.esPreflop ? out.percentilPreflop : l.fuerzaAhora;
  out.proyecto = !out.esPreflop && state.rondaActual != Rondas::RIVER &&
                 l.equity - l.fuerzaAhora >= 0.08 && l.fuerzaAhora < 0.75;
  const int aPagar = std::min(state.miSaldo, std::max(0, state.apuestaAIgualar - state.miApuestaEnRonda));
  if (aPagar > 0) out.equityRequerida = aPagar / (boteAlcanzable(state, state.miSaldo) + aPagar);
  return out;
}

Accion DecisionEngine::pensar(const GameState& state, const std::vector<Carta>& cartasPropias,
                              const ContextoBot& ctx) {
  const int saldo = state.miSaldo;
  const int aPagar = std::max(0, state.apuestaAIgualar - state.miApuestaEnRonda);
  if (cartasPropias.size() < 2 || saldo <= 0) return igualar(aPagar, saldo);

  const Rasgos rg = rasgosDe(ctx.dificultad);
  const Caracter car = caracterDe(ctx.nivel);
  const std::array<int, 2> mias = {codificar(cartasPropias[0]), codificar(cartasPropias[1])};
  const std::vector<int> mesa = mesaCodificada(state);
  Lector lector(state, mias, mesa, ctx, rg);
  const Lectura l = lector.leer();
  Accion a = mesa.empty()
                 ? decidirPreflop(state, percentilPreflop(cartasPropias[0], cartasPropias[1]), saldo, ctx, rg, car, lector, l)
                 : decidirPostflop(state, saldo, ctx, rg, car, lector, l);
  // Red de seguridad: retirarse cuando pasar es gratis nunca es lo correcto.
  if (a.tipo == TipoAccion::FOLD && aPagar == 0) return accion(TipoAccion::CHECK);
  return a;
}

Accion DecisionEngine::pensarAccion(const GameState& state, Comportamiento nivel, int saldo,
                                    const std::vector<Carta>& cartasPropias,
                                    int numRaisesMiosEnRonda,
                                    const std::map<std::string, PerfilJugador>* perfiles) {
  GameState st = state;
  if (saldo > 0) st.miSaldo = saldo;
  ContextoBot ctx;
  ctx.dificultad = state.reglas.dificultadBots;
  ctx.nivel = nivel;
  ctx.numRaisesMiosEnRonda = numRaisesMiosEnRonda;
  ctx.perfiles = perfiles;
  return pensar(st, cartasPropias, ctx);
}
