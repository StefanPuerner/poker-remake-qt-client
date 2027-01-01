#include "../../include/net/Protocol.hpp"

#include <cctype>
#include <cstddef>
#include <stdexcept>

// writeAll/readAll/sendMsg/recvMsg (las únicas cuatro funciones de este
// fichero que dependían de sockets POSIX crudos) viven ahora en
// SocketIO.cpp — ver el comentario de cabecera de ese fichero. Todo lo que
// queda aquí es lógica de texto pura (sin sockets), que es exactamente lo
// que necesita el cliente Qt (sobre QTcpSocket, no sockets POSIX).

namespace net {

// ─────────────────────────────────────────────────────────────────────────────
//  Conversión MsgType ↔ string
// ─────────────────────────────────────────────────────────────────────────────

const char* msgTypeStr(MsgType t) {
  switch (t) {
    case MsgType::LOBBY_UPDATE:
      return "LOBBY_UPDATE";
    case MsgType::GAME_EVENT:
      return "GAME_EVENT";
    case MsgType::GAME_STATE:
      return "GAME_STATE";
    case MsgType::TU_TURNO:
      return "TU_TURNO";
    case MsgType::SALAS_LISTA:
      return "SALAS_LISTA";
    case MsgType::GUARDADAS_LISTA:
      return "GUARDADAS_LISTA";
    case MsgType::RANKING_LISTA:
      return "RANKING_LISTA";
    case MsgType::ESTADISTICAS_CUENTA:
      return "ESTADISTICAS_CUENTA";
    case MsgType::JOIN_LOBBY:
      return "JOIN_LOBBY";
    case MsgType::CREATE_GAME:
      return "CREATE_GAME";
    case MsgType::JOIN_GAME:
      return "JOIN_GAME";
    case MsgType::LISTAR_SALAS:
      return "LISTAR_SALAS";
    case MsgType::ORIGEN_WEB:
      return "ORIGEN_WEB";
    case MsgType::ACTION:
      return "ACTION";
    case MsgType::CHAT:
      return "CHAT";
    case MsgType::LISTAR_GUARDADAS:
      return "LISTAR_GUARDADAS";
    case MsgType::RENOMBRAR_GUARDADA:
      return "RENOMBRAR_GUARDADA";
    case MsgType::BORRAR_GUARDADA:
      return "BORRAR_GUARDADA";
    case MsgType::CARGAR_PARTIDA:
      return "CARGAR_PARTIDA";
    case MsgType::REGISTER:
      return "REGISTER";
    case MsgType::LOGIN:
      return "LOGIN";
    case MsgType::LOGIN_TOKEN:
      return "LOGIN_TOKEN";
    case MsgType::LOGOUT:
      return "LOGOUT";
    case MsgType::CHANGE_USERNAME:
      return "CHANGE_USERNAME";
    case MsgType::CHANGE_PASSWORD:
      return "CHANGE_PASSWORD";
    case MsgType::RECUPERAR_PASSWORD:
      return "RECUPERAR_PASSWORD";
    case MsgType::CREAR_CODIGO_RECUPERACION:
      return "CREAR_CODIGO_RECUPERACION";
    case MsgType::CONSULTAR_RANKING:
      return "CONSULTAR_RANKING";
    case MsgType::CONSULTAR_ESTADISTICAS:
      return "CONSULTAR_ESTADISTICAS";
    case MsgType::SINCRONIZAR_XP_OFFLINE:
      return "SINCRONIZAR_XP_OFFLINE";
    case MsgType::XP_OFFLINE_SINCRONIZADO:
      return "XP_OFFLINE_SINCRONIZADO";
    case MsgType::SINCRONIZAR_PROGRESO_OFFLINE:
      return "SINCRONIZAR_PROGRESO_OFFLINE";
    case MsgType::PROGRESO_OFFLINE_SINCRONIZADO:
      return "PROGRESO_OFFLINE_SINCRONIZADO";
    case MsgType::PRESENCIA_CONECTAR:
      return "PRESENCIA_CONECTAR";
    case MsgType::BUSCAR_JUGADORES:
      return "BUSCAR_JUGADORES";
    case MsgType::ENVIAR_SOLICITUD_AMISTAD:
      return "ENVIAR_SOLICITUD_AMISTAD";
    case MsgType::RESPONDER_SOLICITUD:
      return "RESPONDER_SOLICITUD";
    case MsgType::LISTAR_AMIGOS:
      return "LISTAR_AMIGOS";
    case MsgType::LISTAR_SOLICITUDES:
      return "LISTAR_SOLICITUDES";
    case MsgType::LISTAR_JUGADORES_RECIENTES:
      return "LISTAR_JUGADORES_RECIENTES";
    case MsgType::JUGADORES_BUSQUEDA_LISTA:
      return "JUGADORES_BUSQUEDA_LISTA";
    case MsgType::AMIGOS_LISTA:
      return "AMIGOS_LISTA";
    case MsgType::SOLICITUDES_LISTA:
      return "SOLICITUDES_LISTA";
    case MsgType::JUGADORES_RECIENTES_LISTA:
      return "JUGADORES_RECIENTES_LISTA";
    case MsgType::ENVIAR_MENSAJE_DIRECTO:
      return "ENVIAR_MENSAJE_DIRECTO";
    case MsgType::LISTAR_CONVERSACION:
      return "LISTAR_CONVERSACION";
    case MsgType::LISTAR_RESUMEN_CHATS:
      return "LISTAR_RESUMEN_CHATS";
    case MsgType::INVITAR_A_SALA:
      return "INVITAR_A_SALA";
    case MsgType::CONSULTAR_PERFIL_JUGADOR:
      return "CONSULTAR_PERFIL_JUGADOR";
    case MsgType::CONVERSACION_LISTA:
      return "CONVERSACION_LISTA";
    case MsgType::RESUMEN_CHATS_LISTA:
      return "RESUMEN_CHATS_LISTA";
    case MsgType::PERFIL_JUGADOR:
      return "PERFIL_JUGADOR";
    case MsgType::MENSAJE_DIRECTO_ENTRANTE:
      return "MENSAJE_DIRECTO_ENTRANTE";
    case MsgType::INVITACION_SALA_ENTRANTE:
      return "INVITACION_SALA_ENTRANTE";
    case MsgType::EXPORTAR_ESTADISTICAS:
      return "EXPORTAR_ESTADISTICAS";
    case MsgType::CONSULTAR_LOGROS:
      return "CONSULTAR_LOGROS";
    case MsgType::LOGROS_LISTA:
      return "LOGROS_LISTA";
    case MsgType::CONSULTAR_TIENDA:
      return "CONSULTAR_TIENDA";
    case MsgType::TIENDA_LISTA:
      return "TIENDA_LISTA";
    case MsgType::COMPRAR_OBJETO:
      return "COMPRAR_OBJETO";
    case MsgType::EQUIPAR_OBJETO:
      return "EQUIPAR_OBJETO";
    case MsgType::RECLAMAR_RECOMPENSA_RETO:
      return "RECLAMAR_RECOMPENSA_RETO";
    case MsgType::RECLAMAR_LOGRO:
      return "RECLAMAR_LOGRO";
    case MsgType::RECLAMAR_RETO_DIARIO:
      return "RECLAMAR_RETO_DIARIO";
    case MsgType::RECLAMAR_RACHA_SEMANAL:
      return "RECLAMAR_RACHA_SEMANAL";
    case MsgType::SOLICITUD_AMISTAD_ENTRANTE:
      return "SOLICITUD_AMISTAD_ENTRANTE";
    case MsgType::CONSULTAR_LOADOUT:
      return "CONSULTAR_LOADOUT";
    case MsgType::LOADOUT_ACTUAL:
      return "LOADOUT_ACTUAL";
    case MsgType::ADMIN_CONCEDER_ITEM:
      return "ADMIN_CONCEDER_ITEM";
    case MsgType::ADMIN_FABRICAR_CUENTAS:
      return "ADMIN_FABRICAR_CUENTAS";
    case MsgType::ADMIN_BORRAR_CUENTAS_PRUEBA:
      return "ADMIN_BORRAR_CUENTAS_PRUEBA";
    case MsgType::CONSULTAR_TEMPORADA:
      return "CONSULTAR_TEMPORADA";
    case MsgType::TEMPORADA_ACTUAL:
      return "TEMPORADA_ACTUAL";
    case MsgType::MARCAR_TEMPORADA_VISTA:
      return "MARCAR_TEMPORADA_VISTA";
    case MsgType::RECLAMAR_RETO_TEMPORADA:
      return "RECLAMAR_RETO_TEMPORADA";
    case MsgType::ADMIN_TEMPORADA:
      return "ADMIN_TEMPORADA";
    case MsgType::ADMIN_CODIGO_RECUPERACION:
      return "ADMIN_CODIGO_RECUPERACION";
    case MsgType::QUITAR_AMIGO:
      return "QUITAR_AMIGO";
    case MsgType::BLOQUEAR:
      return "BLOQUEAR";
    case MsgType::DESBLOQUEAR:
      return "DESBLOQUEAR";
    case MsgType::LISTAR_BLOQUEADOS:
      return "LISTAR_BLOQUEADOS";
    case MsgType::DENUNCIAR:
      return "DENUNCIAR";
    case MsgType::MARCAR_AVISO_VISTO:
      return "MARCAR_AVISO_VISTO";
    case MsgType::BORRAR_CUENTA:
      return "BORRAR_CUENTA";
    case MsgType::ADMIN_DENUNCIAS:
      return "ADMIN_DENUNCIAS";
    case MsgType::ADMIN_DENUNCIA_CONTENIDO:
      return "ADMIN_DENUNCIA_CONTENIDO";
    case MsgType::ADMIN_RESOLVER_DENUNCIA:
      return "ADMIN_RESOLVER_DENUNCIA";
    case MsgType::ADMIN_SERVIDOR:
      return "ADMIN_SERVIDOR";
    case MsgType::ADMIN_SUSPENDER:
      return "ADMIN_SUSPENDER";
    case MsgType::SUBIR_FOTO_PERFIL:
      return "SUBIR_FOTO_PERFIL";
    case MsgType::CONSULTAR_FOTO_PERFIL:
      return "CONSULTAR_FOTO_PERFIL";
    case MsgType::FOTO_PERFIL_ACTUAL:
      return "FOTO_PERFIL_ACTUAL";
    case MsgType::LISTAR_FOTOS_MESA:
      return "LISTAR_FOTOS_MESA";
    case MsgType::ACTIVAR_FOTO_MESA:
      return "ACTIVAR_FOTO_MESA";
    default:
      return "UNKNOWN";
  }
}

MsgType strToMsgType(const std::string& s) {
  if (s == "LOBBY_UPDATE") return MsgType::LOBBY_UPDATE;
  if (s == "GAME_EVENT") return MsgType::GAME_EVENT;
  if (s == "GAME_STATE") return MsgType::GAME_STATE;
  if (s == "TU_TURNO") return MsgType::TU_TURNO;
  if (s == "SALAS_LISTA") return MsgType::SALAS_LISTA;
  if (s == "GUARDADAS_LISTA") return MsgType::GUARDADAS_LISTA;
  if (s == "RANKING_LISTA") return MsgType::RANKING_LISTA;
  if (s == "ESTADISTICAS_CUENTA") return MsgType::ESTADISTICAS_CUENTA;
  if (s == "JOIN_LOBBY") return MsgType::JOIN_LOBBY;
  if (s == "CREATE_GAME") return MsgType::CREATE_GAME;
  if (s == "JOIN_GAME") return MsgType::JOIN_GAME;
  if (s == "LISTAR_SALAS") return MsgType::LISTAR_SALAS;
  if (s == "ORIGEN_WEB") return MsgType::ORIGEN_WEB;
  if (s == "ACTION") return MsgType::ACTION;
  if (s == "CHAT") return MsgType::CHAT;
  if (s == "LISTAR_GUARDADAS") return MsgType::LISTAR_GUARDADAS;
  if (s == "RENOMBRAR_GUARDADA") return MsgType::RENOMBRAR_GUARDADA;
  if (s == "BORRAR_GUARDADA") return MsgType::BORRAR_GUARDADA;
  if (s == "CARGAR_PARTIDA") return MsgType::CARGAR_PARTIDA;
  if (s == "REGISTER") return MsgType::REGISTER;
  if (s == "LOGIN") return MsgType::LOGIN;
  if (s == "LOGIN_TOKEN") return MsgType::LOGIN_TOKEN;
  if (s == "LOGOUT") return MsgType::LOGOUT;
  if (s == "CHANGE_USERNAME") return MsgType::CHANGE_USERNAME;
  if (s == "CHANGE_PASSWORD") return MsgType::CHANGE_PASSWORD;
  if (s == "RECUPERAR_PASSWORD") return MsgType::RECUPERAR_PASSWORD;
  if (s == "CREAR_CODIGO_RECUPERACION") return MsgType::CREAR_CODIGO_RECUPERACION;
  if (s == "CONSULTAR_RANKING") return MsgType::CONSULTAR_RANKING;
  if (s == "CONSULTAR_ESTADISTICAS") return MsgType::CONSULTAR_ESTADISTICAS;
  if (s == "SINCRONIZAR_XP_OFFLINE") return MsgType::SINCRONIZAR_XP_OFFLINE;
  if (s == "XP_OFFLINE_SINCRONIZADO") return MsgType::XP_OFFLINE_SINCRONIZADO;
  if (s == "SINCRONIZAR_PROGRESO_OFFLINE") return MsgType::SINCRONIZAR_PROGRESO_OFFLINE;
  if (s == "PROGRESO_OFFLINE_SINCRONIZADO") return MsgType::PROGRESO_OFFLINE_SINCRONIZADO;
  if (s == "PRESENCIA_CONECTAR") return MsgType::PRESENCIA_CONECTAR;
  if (s == "BUSCAR_JUGADORES") return MsgType::BUSCAR_JUGADORES;
  if (s == "ENVIAR_SOLICITUD_AMISTAD") return MsgType::ENVIAR_SOLICITUD_AMISTAD;
  if (s == "RESPONDER_SOLICITUD") return MsgType::RESPONDER_SOLICITUD;
  if (s == "LISTAR_AMIGOS") return MsgType::LISTAR_AMIGOS;
  if (s == "LISTAR_SOLICITUDES") return MsgType::LISTAR_SOLICITUDES;
  if (s == "LISTAR_JUGADORES_RECIENTES") return MsgType::LISTAR_JUGADORES_RECIENTES;
  if (s == "JUGADORES_BUSQUEDA_LISTA") return MsgType::JUGADORES_BUSQUEDA_LISTA;
  if (s == "AMIGOS_LISTA") return MsgType::AMIGOS_LISTA;
  if (s == "SOLICITUDES_LISTA") return MsgType::SOLICITUDES_LISTA;
  if (s == "JUGADORES_RECIENTES_LISTA") return MsgType::JUGADORES_RECIENTES_LISTA;
  if (s == "ENVIAR_MENSAJE_DIRECTO") return MsgType::ENVIAR_MENSAJE_DIRECTO;
  if (s == "LISTAR_CONVERSACION") return MsgType::LISTAR_CONVERSACION;
  if (s == "LISTAR_RESUMEN_CHATS") return MsgType::LISTAR_RESUMEN_CHATS;
  if (s == "INVITAR_A_SALA") return MsgType::INVITAR_A_SALA;
  if (s == "CONSULTAR_PERFIL_JUGADOR") return MsgType::CONSULTAR_PERFIL_JUGADOR;
  if (s == "CONVERSACION_LISTA") return MsgType::CONVERSACION_LISTA;
  if (s == "RESUMEN_CHATS_LISTA") return MsgType::RESUMEN_CHATS_LISTA;
  if (s == "PERFIL_JUGADOR") return MsgType::PERFIL_JUGADOR;
  if (s == "MENSAJE_DIRECTO_ENTRANTE") return MsgType::MENSAJE_DIRECTO_ENTRANTE;
  if (s == "INVITACION_SALA_ENTRANTE") return MsgType::INVITACION_SALA_ENTRANTE;
  if (s == "EXPORTAR_ESTADISTICAS") return MsgType::EXPORTAR_ESTADISTICAS;
  if (s == "CONSULTAR_LOGROS") return MsgType::CONSULTAR_LOGROS;
  if (s == "LOGROS_LISTA") return MsgType::LOGROS_LISTA;
  if (s == "CONSULTAR_TIENDA") return MsgType::CONSULTAR_TIENDA;
  if (s == "TIENDA_LISTA") return MsgType::TIENDA_LISTA;
  if (s == "COMPRAR_OBJETO") return MsgType::COMPRAR_OBJETO;
  if (s == "EQUIPAR_OBJETO") return MsgType::EQUIPAR_OBJETO;
  if (s == "RECLAMAR_RECOMPENSA_RETO") return MsgType::RECLAMAR_RECOMPENSA_RETO;
  if (s == "RECLAMAR_LOGRO") return MsgType::RECLAMAR_LOGRO;
  if (s == "RECLAMAR_RETO_DIARIO") return MsgType::RECLAMAR_RETO_DIARIO;
  if (s == "RECLAMAR_RACHA_SEMANAL") return MsgType::RECLAMAR_RACHA_SEMANAL;
  if (s == "SOLICITUD_AMISTAD_ENTRANTE") return MsgType::SOLICITUD_AMISTAD_ENTRANTE;
  if (s == "CONSULTAR_LOADOUT") return MsgType::CONSULTAR_LOADOUT;
  if (s == "LOADOUT_ACTUAL") return MsgType::LOADOUT_ACTUAL;
  if (s == "ADMIN_CONCEDER_ITEM") return MsgType::ADMIN_CONCEDER_ITEM;
  if (s == "ADMIN_FABRICAR_CUENTAS") return MsgType::ADMIN_FABRICAR_CUENTAS;
  if (s == "ADMIN_BORRAR_CUENTAS_PRUEBA") return MsgType::ADMIN_BORRAR_CUENTAS_PRUEBA;
  if (s == "CONSULTAR_TEMPORADA") return MsgType::CONSULTAR_TEMPORADA;
  if (s == "TEMPORADA_ACTUAL") return MsgType::TEMPORADA_ACTUAL;
  if (s == "MARCAR_TEMPORADA_VISTA") return MsgType::MARCAR_TEMPORADA_VISTA;
  if (s == "RECLAMAR_RETO_TEMPORADA") return MsgType::RECLAMAR_RETO_TEMPORADA;
  if (s == "ADMIN_TEMPORADA") return MsgType::ADMIN_TEMPORADA;
  if (s == "ADMIN_CODIGO_RECUPERACION") return MsgType::ADMIN_CODIGO_RECUPERACION;
  if (s == "QUITAR_AMIGO") return MsgType::QUITAR_AMIGO;
  if (s == "BLOQUEAR") return MsgType::BLOQUEAR;
  if (s == "DESBLOQUEAR") return MsgType::DESBLOQUEAR;
  if (s == "LISTAR_BLOQUEADOS") return MsgType::LISTAR_BLOQUEADOS;
  if (s == "DENUNCIAR") return MsgType::DENUNCIAR;
  if (s == "MARCAR_AVISO_VISTO") return MsgType::MARCAR_AVISO_VISTO;
  if (s == "BORRAR_CUENTA") return MsgType::BORRAR_CUENTA;
  if (s == "ADMIN_DENUNCIAS") return MsgType::ADMIN_DENUNCIAS;
  if (s == "ADMIN_DENUNCIA_CONTENIDO") return MsgType::ADMIN_DENUNCIA_CONTENIDO;
  if (s == "ADMIN_RESOLVER_DENUNCIA") return MsgType::ADMIN_RESOLVER_DENUNCIA;
  if (s == "ADMIN_SERVIDOR") return MsgType::ADMIN_SERVIDOR;
  if (s == "ADMIN_SUSPENDER") return MsgType::ADMIN_SUSPENDER;
  if (s == "SUBIR_FOTO_PERFIL") return MsgType::SUBIR_FOTO_PERFIL;
  if (s == "CONSULTAR_FOTO_PERFIL") return MsgType::CONSULTAR_FOTO_PERFIL;
  if (s == "FOTO_PERFIL_ACTUAL") return MsgType::FOTO_PERFIL_ACTUAL;
  if (s == "LISTAR_FOTOS_MESA") return MsgType::LISTAR_FOTOS_MESA;
  if (s == "ACTIVAR_FOTO_MESA") return MsgType::ACTIVAR_FOTO_MESA;
  return MsgType::UNKNOWN;
}

// ─────────────────────────────────────────────────────────────────────────────
//  Escapado de strings JSON
// ─────────────────────────────────────────────────────────────────────────────
//
//  Los valores de texto (nombre de jugador, chat...) llegan de entrada de
//  usuario y pueden contener comillas o backslashes. Sin escapar, un simple
//  '"' en el chat rompe el framing del JSON y jsonGetStr() empieza a leer
//  campos de otro sitio (o directamente falla). buildMsg()/jsonGetStr() son
//  la única fuente y el único consumidor de este formato, así que basta con
//  que ambos se pongan de acuerdo: no hace falta un escapado JSON completo.

namespace {

std::string jsonEscape(const std::string& valor) {
  std::string out;
  out.reserve(valor.size());
  for (char c : valor) {
    switch (c) {
      case '"':  out += "\\\""; break;
      case '\\': out += "\\\\"; break;
      case '\n': out += "\\n";  break;
      case '\r': out += "\\r";  break;
      case '\t': out += "\\t";  break;
      default:   out += c;      break;
    }
  }
  return out;
}

std::string jsonUnescape(const std::string& valor) {
  std::string out;
  out.reserve(valor.size());
  for (std::size_t i = 0; i < valor.size(); ++i) {
    if (valor[i] != '\\' || i + 1 >= valor.size()) {
      out += valor[i];
      continue;
    }
    char siguiente = valor[++i];
    switch (siguiente) {
      case 'n': out += '\n'; break;
      case 'r': out += '\r'; break;
      case 't': out += '\t'; break;
      default:  out += siguiente; break;  // cubre comillas y backslash escapados
    }
  }
  return out;
}

}  // namespace

// ─────────────────────────────────────────────────────────────────────────────
//  Constructor de mensajes JSON
// ─────────────────────────────────────────────────────────────────────────────

Message buildMsg(MsgType tipo, const JsonFields& campos) {
  // Construimos el JSON a mano para no depender de librerías externas.
  // Ejemplo resultado: {"type":"ACTION","tipoAccion":"RAISE","cantidad":100}

  std::string json = "{\"type\":\"";
  json += msgTypeStr(tipo);
  json += "\"";

  for (const auto& [clave, valor] : campos) {
    json += ",\"";
    json += clave;
    json += "\":";

    // Detectar si el valor es numérico (solo dígitos, opcionalmente '-')
    bool esNumero = !valor.empty();
    for (std::size_t i = 0; i < valor.size() && esNumero; ++i) {
      if (i == 0 && valor[0] == '-') continue;
      if (valor[i] < '0' || valor[i] > '9') esNumero = false;
    }

    if (esNumero) {
      json += valor;  // número sin comillas: "cantidad":100
    } else {
      json += "\"";
      json += jsonEscape(valor);  // string con comillas, escapado
      json += "\"";
    }
  }

  json += "}";
  return Message{tipo, std::move(json)};
}

// ─────────────────────────────────────────────────────────────────────────────
//  Parsers de JSON mínimos
// ─────────────────────────────────────────────────────────────────────────────

std::string jsonGetStr(const std::string& json, const std::string& key) {
  // Busca el patrón: "key":"VALUE"
  // Devuelve VALUE sin las comillas ni el escapado, o "" si no existe.
  std::string patron = "\"" + key + "\":\"";
  auto pos = json.find(patron);
  if (pos == std::string::npos) {
    // buildMsg() escribe SIN comillas todo valor formado solo por dígitos
    // (lo trata como número), así que un texto como la contraseña
    // "12345678", un mensaje de chat "123" o un nombre "2024" llega aquí
    // como "key":12345678. Sin este respaldo se leía como vacío -- y
    // "12345678" se rechazaba por corta (bug real reportado 2026-09-19).
    std::string patronNum = "\"" + key + "\":";
    auto posNum = json.find(patronNum);
    if (posNum == std::string::npos) return "";
    posNum += patronNum.size();
    while (posNum < json.size() && json[posNum] == ' ') ++posNum;
    auto finNum = posNum;
    while (finNum < json.size() &&
           (json[finNum] == '-' || (json[finNum] >= '0' && json[finNum] <= '9'))) {
      ++finNum;
    }
    return json.substr(posNum, finNum - posNum);
  }

  pos += patron.size();

  // Buscar la comilla de cierre saltando pares escapados (\" y \\) para no
  // cortar el valor en una comilla que en realidad forma parte del texto.
  auto fin = pos;
  while (fin < json.size()) {
    if (json[fin] == '\\' && fin + 1 < json.size()) {
      fin += 2;
      continue;
    }
    if (json[fin] == '"') break;
    ++fin;
  }
  if (fin >= json.size()) return "";

  return jsonUnescape(json.substr(pos, fin - pos));
}

int jsonGetInt(const std::string& json, const std::string& key) {
  // Busca el patrón: "key":NUMBER
  // Devuelve NUMBER como int, o 0 si no existe.
  std::string patron = "\"" + key + "\":";
  auto pos = json.find(patron);
  if (pos == std::string::npos) return 0;

  pos += patron.size();
  // Saltar espacios (por si hay: "key": 100)
  while (pos < json.size() && json[pos] == ' ') ++pos;
  if (pos >= json.size()) return 0;

  try {
    return std::stoi(json.substr(pos));
  } catch (...) {
    return 0;
  }
}

std::string jsonSetStr(const std::string& json, const std::string& key, const std::string& value) {
  std::string patron = "\"" + key + "\":\"";
  auto pos = json.find(patron);
  if (pos != std::string::npos) {
    auto inicioValor = pos + patron.size();
    // Mismo escaneo escape-aware que jsonGetStr() para no cortar el valor
    // actual en una comilla que forme parte del texto.
    auto fin = inicioValor;
    while (fin < json.size()) {
      if (json[fin] == '\\' && fin + 1 < json.size()) {
        fin += 2;
        continue;
      }
      if (json[fin] == '"') break;
      ++fin;
    }
    return json.substr(0, inicioValor) + jsonEscape(value) + json.substr(fin);
  }

  // No existe: se inserta justo antes del '}' final -- JSON plano de un
  // nivel, misma asunción que ya hace buildMsg().
  auto cierre = json.rfind('}');
  if (cierre == std::string::npos) return json;  // JSON malformado: nada seguro que insertar
  return json.substr(0, cierre) + ",\"" + key + "\":\"" + jsonEscape(value) + "\"" + json.substr(cierre);
}

std::string jsonSetInt(const std::string& json, const std::string& key, int value) {
  std::string patron = "\"" + key + "\":";
  auto pos = json.find(patron);
  if (pos != std::string::npos) {
    auto inicioValor = pos + patron.size();
    auto fin = inicioValor;
    while (fin < json.size() && json[fin] == ' ') ++fin;  // por si "key": 100
    if (fin < json.size() && json[fin] == '-') ++fin;
    while (fin < json.size() && json[fin] >= '0' && json[fin] <= '9') ++fin;
    return json.substr(0, inicioValor) + std::to_string(value) + json.substr(fin);
  }

  auto cierre = json.rfind('}');
  if (cierre == std::string::npos) return json;
  return json.substr(0, cierre) + ",\"" + key + "\":" + std::to_string(value) + json.substr(cierre);
}

std::string sanitizarNombre(const std::string& crudo) {
  std::string limpio;
  limpio.reserve(crudo.size());
  for (char c : crudo) {
    if (std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == ' ') {
      limpio += c;
    }
  }
  while (!limpio.empty() && limpio.front() == ' ') limpio.erase(limpio.begin());
  while (!limpio.empty() && limpio.back() == ' ') limpio.pop_back();
  constexpr std::size_t MAX_LEN = 24;
  if (limpio.size() > MAX_LEN) limpio.resize(MAX_LEN);
  return limpio;
}

std::string sanitizarNombreArchivo(const std::string& crudo) {
  std::string limpio;
  limpio.reserve(crudo.size());
  for (char c : crudo) {
    if (std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == ' ' ||
        c == '-' || c == '.') {
      limpio += c;
    }
  }
  // Colapsa ".." a un solo '.' — sin esto, un nombre como "../../etc" (ya
  // sin barras, filtradas arriba) seguiría pudiendo intentar subir de
  // directorio vía puntos dobles sueltos.
  std::string sinDobles;
  sinDobles.reserve(limpio.size());
  for (std::size_t i = 0; i < limpio.size(); ++i) {
    if (limpio[i] == '.' && i + 1 < limpio.size() && limpio[i + 1] == '.') continue;
    sinDobles += limpio[i];
  }
  while (!sinDobles.empty() && (sinDobles.front() == ' ' || sinDobles.front() == '.'))
    sinDobles.erase(sinDobles.begin());
  while (!sinDobles.empty() && sinDobles.back() == ' ') sinDobles.pop_back();
  constexpr std::size_t MAX_LEN = 64;
  if (sinDobles.size() > MAX_LEN) sinDobles.resize(MAX_LEN);
  return sinDobles;
}

namespace {

/// ¿@p s son 4 grupos decimales de 0-255 separados por puntos?
bool esIpv4(const std::string& s) {
  int grupos = 0;
  std::size_t i = 0;
  while (i <= s.size()) {
    std::size_t fin = s.find('.', i);
    if (fin == std::string::npos) fin = s.size();
    const std::size_t largo = fin - i;
    if (largo == 0 || largo > 3) return false;
    int valor = 0;
    for (std::size_t k = i; k < fin; ++k) {
      if (s[k] < '0' || s[k] > '9') return false;
      valor = valor * 10 + (s[k] - '0');
    }
    if (valor > 255) return false;
    ++grupos;
    if (fin == s.size()) break;
    i = fin + 1;
    if (i == s.size()) return false;  // termina en '.'
  }
  return grupos == 4;
}

/// ¿@p s tiene la forma de una IPv6? Comprobación estructural, no exhaustiva:
/// grupos de hasta 4 hexadecimales separados por ':', como mucho un "::", y un
/// último grupo que puede ser una IPv4 (direcciones mapeadas, ::ffff:1.2.3.4).
bool esIpv6(const std::string& s) {
  if (s.find(':') == std::string::npos || s.size() < 2) return false;
  // "::" (el atajo de ceros) puede aparecer UNA vez, y ":::" nunca. Contar
  // grupos vacíos no basta: "::1" deja dos vacíos y es válido, mientras
  // "2001:db8:::1" deja dos y no lo es.
  if (s.find(":::") != std::string::npos) return false;
  std::size_t dobles = 0;
  for (std::size_t k = s.find("::"); k != std::string::npos; k = s.find("::", k + 2)) ++dobles;
  if (dobles > 1) return false;
  int grupos = 0;
  std::size_t i = 0;
  while (i <= s.size()) {
    std::size_t fin = s.find(':', i);
    if (fin == std::string::npos) fin = s.size();
    const std::string grupo = s.substr(i, fin - i);
    if (grupo.empty()) {
      // Hueco del "::", ya validado arriba: no cuenta como grupo.
    } else if (grupo.find('.') != std::string::npos) {
      if (fin != s.size() || !esIpv4(grupo)) return false;  // la IPv4 solo al final
      grupos += 2;
    } else {
      if (grupo.size() > 4) return false;
      for (char c : grupo) {
        const bool digito = c >= '0' && c <= '9';
        const bool hex = (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F');
        if (!digito && !hex) return false;
      }
      ++grupos;
    }
    if (fin == s.size()) break;
    i = fin + 1;
  }
  return grupos <= 8;
}

}  // namespace

std::string sanitizarIp(const std::string& crudo) {
  // Todo o nada: si no TIENE FORMA de dirección, se devuelve vacío y el
  // servidor no registra nada. Antes esto filtraba carácter a carácter y las
  // letras a-f de cualquier palabra sobrevivían ("[Dispatcher] Sala creada"
  // quedaba en "Daceaaceada:faa"), lo cual era seguro pero ilegible.
  constexpr std::size_t MAX_LEN = 45;  // IPv4 mapeada en IPv6 con zona, el caso más largo
  if (crudo.empty() || crudo.size() > MAX_LEN) return "";

  // Zona de IPv6 ("fe80::1%eth0"): nombre de interfaz, letras/dígitos/_/-/.
  std::string base = crudo;
  std::string zona;
  const std::size_t pct = crudo.find('%');
  if (pct != std::string::npos) {
    base = crudo.substr(0, pct);
    zona = crudo.substr(pct + 1);
    if (zona.empty() || zona.size() > 15) return "";
    for (char c : zona) {
      const bool alfa = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
      const bool digito = c >= '0' && c <= '9';
      if (!alfa && !digito && c != '_' && c != '-' && c != '.') return "";
    }
  }
  if (esIpv4(base)) return zona.empty() ? base : "";  // una IPv4 no lleva zona
  if (esIpv6(base)) return zona.empty() ? base : base + "%" + zona;
  return "";
}
}  // namespace net
