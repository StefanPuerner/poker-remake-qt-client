/**
 * @file ModeradorFotos.hpp
 * @brief Pide a un servicio externo que revise una foto y la devuelva lista para guardar.
 *
 * El servidor no sabe quién revisa ni cómo: manda la foto por HTTP a la dirección de
 * POKER_MODERADOR_URL y recibe el veredicto y, si es apta, la foto en JPEG con la medida
 * pedida. Cambiar de modelo es cambiar ese servicio, nunca esto. El contrato entero, para
 * quien lo escriba, está en docs/informe-moderador.md.
 *
 * Sin una respuesta correcta no hay foto: cualquier fallo cuenta como «no se ha podido revisar».
 */
#pragma once

#include <cstddef>
#include <string>
#include <utility>

namespace moderador {

struct Pedido {
  std::string imagen;        ///< Lo que subió el jugador, tal cual.
  std::string uso;           ///< "perfil" o "mesa".
  int ancho = 0, alto = 0;   ///< Medida exacta que tiene que tener la foto devuelta.
  std::size_t maxBytes = 0;  ///< Peso máximo de la foto devuelta.
};

/// Lo que se guarda de cada uso: el avatar en 256x256 y el tapete en 1536x768.
inline Pedido pedidoPara(const std::string& uso, std::string imagen) {
  if (uso == "mesa") return {std::move(imagen), uso, 1536, 768, 1024 * 1024};
  return {std::move(imagen), "perfil", 256, 256, 150 * 1024};
}

enum class Veredicto { APTA, NO_APTA, SIN_REVISAR };

struct Resultado {
  Veredicto veredicto = Veredicto::SIN_REVISAR;
  std::string imagen;   ///< Solo si es APTA.
  std::string error;    ///< Clave de texto para el jugador si no es APTA.
  std::string detalle;  ///< Para el registro: el motivo del moderador o qué ha fallado.
};

/// Por encima de esto se corta: el cliente deja de esperar a los 30 s.
constexpr int kEsperaMaximaS = 25;

/// Manda @p pedido a @p url y espera la respuesta. Bloquea: nunca en el hilo de reparto.
Resultado revisar(const std::string& url, const Pedido& pedido);

/// Cuerpo de la petición (JSON).
std::string cuerpoPeticion(const Pedido& pedido);
/// Comprueba la respuesta: solo es APTA con un JPEG de la medida y el peso pedidos.
Resultado interpretar(const Pedido& pedido, long codigoHttp, const std::string& cuerpo);
/// Lee la medida de la cabecera de un JPEG. false si no lo es o no lo abriría el cliente.
bool medidaJpeg(const std::string& datos, int& ancho, int& alto);

}  // namespace moderador
