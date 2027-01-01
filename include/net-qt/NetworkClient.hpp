#pragma once

#include <algorithm>
#include <functional>
#include <memory>

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDebug>
#include <QElapsedTimer>
#include <QList>
#include <QSet>
#include <QHash>
#include <QObject>
#include <QSettings>
#include <QSslCertificate>
#include <QSslError>
#include <QSslKey>
#include <QSslSocket>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

#include "../net/Protocol.hpp"
#include "../net/ServerConfig.hpp"
#include "QtEndian"  // qToBigEndian

// Socket que usa la conexión con el servidor. En escritorio y móvil nativo es
// QSslSocket (TLS con pin de certificado). En el cliente web (Qt for
// WebAssembly) no hay sockets TCP: TransporteWeb ofrece la misma interfaz
// sobre un WebSocket seguro (ver include/net-qt/TransporteWeb.hpp).
#if defined(Q_OS_WASM)
#include "TransporteWeb.hpp"
using SocketRed = TransporteWeb;
#else
using SocketRed = QSslSocket;
#endif

/// Por qué una petición efímera (ver enviarPeticionEfimera) se quedó sin
/// respuesta. Antes solo había "payload vacío", que mezclaba dos cosas muy
/// distintas de cara al jugador: que no haya red (avión, wifi caído, servidor
/// apagado) y que el servidor esté ahí pero no conteste a tiempo. El primer
/// caso se arregla mirando la conexión; el segundo, reintentando.
enum class FalloEfimero {
  Ninguno,       ///< hubo respuesta: el payload es la del servidor
  ErrorDeRed,    ///< el socket falló (no se pudo abrir, se cortó, TLS)
  SinRespuesta,  ///< se agotó el plazo sin que llegara nada
};

/// Clave de Idioma de una petición que se quedó sin respuesta: la red se arregla mirando la
/// conexión; el plazo, reintentando.
inline QString claveDeFallo(FalloEfimero fallo) {
  return fallo == FalloEfimero::ErrorDeRed ? QStringLiteral("error_sin_red")
                                           : QStringLiteral("error_conexion_timeout");
}

class NetworkClient : public QObject {
  Q_OBJECT
  // Estadísticas de fin de partida como propiedades en vez de parámetros
  // de la señal finDePartida -- bug real visto solo en el APK de Android
  // (nunca en escritorio ni en el propio móvil corriendo como ventana de
  // escritorio, mismo binario): con una señal de 7 parámetros conectada
  // vía "Connections { function onFinDePartida(...) {...} }", los 3
  // primeros (ganador/saldo/porLimite) llegaban bien pero los 4 últimos
  // se quedaban siempre en su valor por defecto (0/""), como si QML
  // estuviera invocando una versión más vieja del handler que ignora los
  // parámetros de más. finDePartida() vuelve a sus 3 parámetros
  // originales (esos siempre funcionaron); estos 4 datos se leen como
  // propiedades normales, el mecanismo más maduro y probado de QML/Qt --
  // se fijan ANTES de emitir finDePartida, así que ya están listos para
  // cuando el handler de QML los lee.
  // Plazo (ms) del voto entre manos que anuncia el servidor en ESPERAR_VOTO; 0 = sala sin
  // temporizador. Se fija ANTES de emitir esperandoVoto, así que el handler de QML ya lo lee.
  Q_PROPERTY(int plazoVotoMs READ plazoVotoMs NOTIFY plazoVotoCambiado)
  Q_PROPERTY(int manosDisputadasFinal READ manosDisputadasFinal NOTIFY estadisticasFinCambiaron)
  Q_PROPERTY(QString mejorManoFinal READ mejorManoFinal NOTIFY estadisticasFinCambiaron)
  Q_PROPERTY(QString mejorManoJugadorFinal READ mejorManoJugadorFinal NOTIFY estadisticasFinCambiaron)
  Q_PROPERTY(QString eliminacionesFinalCsv READ eliminacionesFinalCsv NOTIFY estadisticasFinCambiaron)
  // Ver el comentario de consultarEstadisticas() más abajo -- mismo motivo
  // que las cuatro propiedades de arriba (bug de Android con señales de
  // muchos parámetros), un único QVariantMap en vez de veinte campos sueltos.
  Q_PROPERTY(QVariantMap estadisticasCuenta READ estadisticasCuenta NOTIFY estadisticasCuentaCambiaron)
  // Fase 5 del sistema de progresión -- mismo motivo que estadisticasCuenta:
  // un único QVariantMap con las 6 claves del marco equipado en vez de 6
  // parámetros sueltos en la señal.
  Q_PROPERTY(QVariantMap loadoutMarco READ loadoutMarco NOTIFY loadoutMarcoCambiaron)
  /// La temporada abierta y las cerradas, ver consultarTemporada(). Vacía hasta la primera respuesta.
  Q_PROPERTY(QVariantMap temporada READ temporada NOTIFY temporadaCambio)
  // Perfil de OTRO jugador (Amigos/Recientes/Búsqueda/Ranking) -- Q_PROPERTY
  // SEPARADA de estadisticasCuenta, a propósito: son las mismas ~19
  // estadísticas pero de una cuenta ajena, no la propia -- mirar el perfil
  // de otro no debe pisar "mis stats" mientras el panel Cuenta siga abierto.
  Q_PROPERTY(QVariantMap perfilJugador READ perfilJugador NOTIFY perfilJugadorCambiaron)
  // Contador que sube cada vez que cambia la caché de fotos. Existe porque
  // QML no re-evalúa un binding por llamar a un Q_INVOKABLE (fotoBase64Cacheada):
  // Avatar.qml lee esta propiedad dentro de su binding para depender de ella.
  Q_PROPERTY(int fotosCambios READ fotosCambios NOTIFY fotoPerfilActualizada)
  // Modo espectador: true si la sala nos admitió como observadores (sin
  // asiento). Lo fija SALA_UNIDA con rol "espectador"; se limpia al abrir
  // cualquier conexión nueva y al abandonar.
  Q_PROPERTY(bool esEspectador READ esEspectador NOTIFY esEspectadorCambio)

 public:
  explicit NetworkClient(QObject* parent = nullptr) : QObject(parent) {
    // Crash real en producción (backtrace con gdb, 2026-08-28):
    // "corrupted double-linked list" / SIGABRT dentro de
    // QSslSocketPrivate::~QSslSocketPrivate(), llamado desde
    // ~NetworkClient() -- "client" vive como variable local de main()
    // (ver client-qt/main.cpp), así que su destructor corre DESPUÉS de
    // que app.exec() ya haya vuelto, con el bucle de eventos YA PARADO.
    // Destruir un QSslSocket sin bucle de eventos vivo es frágil (parte
    // de su desconexión interna depende de poder procesar eventos). Con
    // esta conexión, socket_/presenciaSocket_ se abortan en cuanto se
    // sabe que la app va a cerrar -- aboutToQuit() se emite ANTES de que
    // el bucle pare de verdad, así que el cierre de ambos sockets ocurre
    // con todo todavía funcionando con normalidad.
    connect(QCoreApplication::instance(), &QCoreApplication::aboutToQuit, this, [this]() {
      socket_.abort();
      presenciaSocket_.abort();
    });
    // Pinning de verdad, backend-agnóstico -- ver el comentario grande de
    // certificadoValido() para el porqué (bug real 2026-09-16: Windows/
    // Schannel nunca conectaba pese a que el backend TLS ya se activaba
    // bien, porque sslErrors()/ignoreSslErrors() no basta ahí). VerifyNone
    // debe fijarse ANTES de la primera connectToHostEncrypted() de cada
    // socket -- aquí, en el constructor, cubre las dos formas de arrancar
    // (conectar()/cargarPartidaGuardada() para socket_, conectarPresencia()
    // para presenciaSocket_) sin tener que repetirlo en cada una.
    socket_.setPeerVerifyMode(SocketRed::VerifyNone);
    presenciaSocket_.setPeerVerifyMode(SocketRed::VerifyNone);
  }

  int plazoVotoMs() const { return plazoVotoMs_; }
  /// La interfaz avisa de que está en mitad de una animación de entrada: las respuestas a las
  /// consultas esperan a que acabe (dos segundos como mucho). Ver entregar().
  void setEscenaOcupada(bool ocupada) {
    if (!timerPendientes_.isActive() && timerPendientes_.interval() == 0) {
      timerPendientes_.setInterval(16);
      connect(&timerPendientes_, &QTimer::timeout, this, [this]() {
        if (escenaOcupada_ || pendientes_.isEmpty()) { timerPendientes_.stop(); return; }
        pendientes_.takeFirst()();
      });
      topeEscena_.setSingleShot(true);
      topeEscena_.setInterval(2000);
      connect(&topeEscena_, &QTimer::timeout, this, [this]() { setEscenaOcupada(false); });
    }
    escenaOcupada_ = ocupada;
    if (ocupada) topeEscena_.start(); else topeEscena_.stop();
    if (!ocupada && !pendientes_.isEmpty()) timerPendientes_.start();
  }

  /// Lo último que se supo de esta cuenta en este dispositivo, para enseñarlo desde el primer
  /// fotograma en vez de un «Nivel 1» sin mesa ni marco. Lo pone al día la respuesta del servidor.
  void sembrarCuenta(const QVariantMap& estadisticas, const QVariantMap& loadout,
                     const QVariantMap& temporada, const QVariantList& logros,
                     const QVariantList& tienda) {
    if (!estadisticas.isEmpty()) { estadisticasCuenta_ = estadisticas; emit estadisticasCuentaCambiaron(); }
    if (!loadout.isEmpty()) { loadoutMarco_ = loadout; emit loadoutMarcoCambiaron(); }
    if (!temporada.isEmpty()) { temporada_ = temporada; emit temporadaCambio(); }
    if (!tienda.isEmpty()) emit tiendaActualizada(tienda);
    if (!logros.isEmpty()) emit logrosActualizados(logros);
  }
  void sembrarFoto(int accountId, bool mesa, const QString& base64) {
    auto& cache = mesa ? fotosMesaCache_ : fotosCache_;
    if (base64.isEmpty() || cache.contains(accountId)) return;
    cache.insert(accountId, {{"base64", base64}, {"hash", QString()}});
    ++fotosCambios_;
    emit fotoPerfilActualizada(accountId);
  }

  int manosDisputadasFinal() const { return manosDisputadasFinal_; }
  QString mejorManoFinal() const { return mejorManoFinal_; }
  QString mejorManoJugadorFinal() const { return mejorManoJugadorFinal_; }
  QString eliminacionesFinalCsv() const { return eliminacionesFinalCsv_; }
  QVariantMap estadisticasCuenta() const { return estadisticasCuenta_; }
  QVariantMap loadoutMarco() const { return loadoutMarco_; }
  QVariantMap temporada() const { return temporada_; }
  QVariantMap perfilJugador() const { return perfilJugador_; }
  int fotosCambios() const { return fotosCambios_; }
  bool esEspectador() const { return esEspectador_; }

  Q_INVOKABLE void conectar(const QString& host, quint16 puerto,
                            QString nombre) {
    // Sala legacy: sin concepto de sala_id/código -- si veníamos de una
    // sesión anterior con estos rellenos (crear/unirse a otra sala antes),
    // limpiarlos aquí evita que una reconexión posterior intente un
    // JOIN_GAME con datos de una sala que ya no tiene nada que ver.
    salaIdActual_.clear();
    codigoActual_.clear();
    olvidarSesionEnDisco();
    iniciarConexionConMensaje(host, puerto, nombre,
        net::buildMsg(net::MsgType::JOIN_LOBBY, {{"nombre", nombre.toStdString()},
                                                  {"token", token_.toStdString()}}));
  }

  /// Crea una sala nueva (pantalla "Crear sala") y se conecta a ella —
  /// la misma conexión sirve para el CREATE_GAME y, si el servidor la
  /// acepta, para toda la partida (el dispatcher reencola el mismo fd en
  /// la sala nueva, no hace falta reconectar). Ver GAME_EVENT/SALA_CREADA
  /// más abajo para el id/código que devuelve el servidor.
  Q_INVOKABLE void crearSala(const QString& host, quint16 puerto, QString nombre,
                             QString nombreSala, bool publica, int tamanoSala,
                             int numManos, int ciegaGrande, int saldo,
                             int tipoLimite, bool aplicarMinRaise, int monteFijo,
                             int dificultadBots, bool permitirRecompra,
                             bool rellenarConBots, bool abiertaTrasInicio,
                             bool preguntarExtension, bool temporizadorVoto,
                             // Prototipo experimental (ver BotLLM/TipoBots en el
                             // servidor): true = los bots de esta sala deciden
                             // vía una IA externa en vez del motor local. Al
                             // final y con default para no romper ninguna otra
                             // llamada existente a crearSala().
                             bool tipoBotsIA = false) {
    // El sala_id de verdad no se conoce hasta que llegue SALA_CREADA (más
    // abajo, en el bucle de readyRead) -- limpiar aquí lo de una sesión
    // anterior evita usarlo por error si la conexión se cae ANTES de esa
    // respuesta (ventana muy corta, pero incorrecta si no se limpia).
    salaIdActual_.clear();
    codigoActual_.clear();
    iniciarConexionConMensaje(host, puerto, nombre, net::buildMsg(net::MsgType::CREATE_GAME, {
        {"nombre",             nombre.toStdString()},
        {"nombre_sala",        nombreSala.toStdString()},
        {"publica",            publica ? "1" : "0"},
        {"tamano_sala",        std::to_string(tamanoSala)},
        {"num_manos",          std::to_string(numManos)},
        {"ciega_grande",       std::to_string(ciegaGrande)},
        {"saldo",              std::to_string(saldo)},
        {"tipo_limite",        std::to_string(tipoLimite)},
        {"aplicar_min_raise",  aplicarMinRaise ? "1" : "0"},
        {"monte_fijo",         std::to_string(monteFijo)},
        {"dificultad_bots",    std::to_string(dificultadBots)},
        {"permitir_recompra",  permitirRecompra ? "1" : "0"},
        {"rellenar_con_bots",  rellenarConBots ? "1" : "0"},
        {"abierta_tras_inicio", abiertaTrasInicio ? "1" : "0"},
        {"preguntar_extension", preguntarExtension ? "1" : "0"},
        {"temporizador_voto",  temporizadorVoto ? "1" : "0"},
        {"tipo_bots",          tipoBotsIA ? "1" : "0"},
        {"token",              token_.toStdString()},
    }));
  }

  /// Unirse a una sala existente (pantalla "Salas disponibles"), por id
  /// (de la lista) o por código (sala privada) — el que esté vacío se
  /// ignora en el servidor.
  /// Observar una sala sin sentarse (modo espectador). Mismo camino que
  /// unirseASala(), con "espectador":"1" -- el servidor responde SALA_UNIDA
  /// con rol "espectador" y entonces esEspectador pasa a true.
  Q_INVOKABLE void unirseComoEspectador(const QString& host, quint16 puerto, QString nombre,
                                        QString salaId) {
    salaIdActual_ = salaId;
    codigoActual_.clear();
    iniciarConexionConMensaje(host, puerto, nombre, net::buildMsg(net::MsgType::JOIN_GAME, {
        {"nombre",    nombre.toStdString()},
        {"sala_id",   salaId.toStdString()},
        {"codigo",    std::string()},
        {"espectador", "1"},
        {"token",     token_.toStdString()},
    }));
    guardarSesionEnDisco();
  }

  Q_INVOKABLE void unirseASala(const QString& host, quint16 puerto, QString nombre,
                               QString salaId, QString codigo) {
    // Recordados para la reconexión mientras seguimos en el lobby (ver
    // intentarReconexionAhora()) -- salaId puede venir vacío si se entró
    // solo por código (sala privada), por eso se guardan los dos.
    salaIdActual_ = salaId;
    codigoActual_ = codigo;
    iniciarConexionConMensaje(host, puerto, nombre, net::buildMsg(net::MsgType::JOIN_GAME, {
        {"nombre",  nombre.toStdString()},
        {"sala_id", salaId.toStdString()},
        {"codigo",  codigo.toStdString()},
        {"token",   token_.toStdString()},
    }));
    guardarSesionEnDisco();
  }

  /**
   * @brief Pide la lista de salas públicas disponibles.
   *
   * A propósito NO usa socket_/la conexión persistente — es una consulta
   * puntual de "antes de unirse a nada" (pantalla "Salas disponibles"),
   * con su propio socket efímero que el servidor cierra tras responder
   * (ver dispatcher, rama LISTAR_SALAS). Puede llamarse varias veces
   * (botón "Refrescar") sin arrastrar estado de una llamada a la siguiente.
   */
  Q_INVOKABLE void refrescarSalas(const QString& host, quint16 puerto) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::LISTAR_SALAS),
        [this](const std::string& payload) {
          avisarCierre(payload, "cierre");
          emit salasActualizadas(
              QString::fromStdString(net::jsonGetStr(payload, "salas")));
        });
  }

  /**
   * @brief Sonda ligera de "¿hay servidor al otro lado?" para la pantalla
   * Inicio — mismo socket efímero que refrescarSalas() (reutiliza
   * LISTAR_SALAS: barato, y el servidor ya lo cierra tras responder), pero
   * con su propio signal en vez de salasActualizadas(), para no disparar
   * una actualización de la lista de salas cada vez que Inicio solo quiere
   * saber si hay conexión.
   */
  Q_INVOKABLE void comprobarConexion(const QString& host, quint16 puerto) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::LISTAR_SALAS),
        [this](const std::string& payload) {
          emit conexionComprobada(!payload.empty());
        });
  }

  /// Pide la lista de partidas guardadas (.pok) del servidor -- mismo
  /// patrón efímero que refrescarSalas(). token_ interno (no explícito):
  /// el servidor ahora restringe la lista a las guardadas donde jugó la
  /// cuenta del token (invitado, sin token, no ve ninguna).
  Q_INVOKABLE void listarGuardadas(const QString& host, quint16 puerto) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::LISTAR_GUARDADAS, {{"token", token_.toStdString()}}),
        [this](const std::string& payload) {
          emit guardadasActualizadas(
              QString::fromStdString(net::jsonGetStr(payload, "guardadas")));
        });
  }

  /// Pide el ranking global -- público, sin token. Mismo patrón efímero
  /// que refrescarSalas()/listarGuardadas().
  Q_INVOKABLE void consultarRanking(const QString& host, quint16 puerto) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::CONSULTAR_RANKING),
        [this](const std::string& payload) {
          emit rankingActualizado(
              QString::fromStdString(net::jsonGetStr(payload, "ranking")),
              QString::fromStdString(net::jsonGetStr(payload, "acabados")),
              QString::fromStdString(net::jsonGetStr(payload, "temporada")));
        });
  }

  /// Renombra un archivo .pok existente -- token_ interno, el servidor
  /// rechaza la operación si esa cuenta no jugó en el guardado.
  Q_INVOKABLE void renombrarGuardada(const QString& host, quint16 puerto,
                                     QString archivo, QString nuevoNombre) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::RENOMBRAR_GUARDADA, {
            {"archivo",      archivo.toStdString()},
            {"nuevo_nombre", nuevoNombre.toStdString()},
            {"token",        token_.toStdString()},
        }),
        [this](const std::string& payload) {
          emit guardadaRenombrada(
              QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
        });
  }

  /// Borra un archivo .pok existente -- mismo criterio que
  /// renombrarGuardada() (token_ interno, propiedad comprobada en servidor).
  Q_INVOKABLE void borrarGuardada(const QString& host, quint16 puerto, QString archivo) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::BORRAR_GUARDADA, {
            {"archivo", archivo.toStdString()},
            {"token",   token_.toStdString()},
        }),
        [this](const std::string& payload) {
          emit guardadaBorrada(
              QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
        });
  }

  /// Reanuda una partida guardada como sala nueva — misma conexión
  /// persistente que crearSala()/unirseASala() (el dispatcher reencola el
  /// mismo fd en la sala recién lanzada, ver GAME_EVENT/SALA_CREADA).
  Q_INVOKABLE void cargarPartidaGuardada(const QString& host, quint16 puerto, QString nombre,
                                         QString archivo, QString nombreSala, bool publica) {
    // Mismo motivo que en crearSala(): el sala_id de verdad llega luego,
    // en SALA_CREADA.
    salaIdActual_.clear();
    codigoActual_.clear();
    iniciarConexionConMensaje(host, puerto, nombre, net::buildMsg(net::MsgType::CARGAR_PARTIDA, {
        {"nombre",      nombre.toStdString()},
        {"archivo",     archivo.toStdString()},
        {"nombre_sala", nombreSala.toStdString()},
        {"publica",     publica ? "1" : "0"},
        {"token",       token_.toStdString()},
    }));
  }

  // ── Cuentas de usuario ────────────────────────────────────────────────────
  // Margen de las tres peticiones de cuenta (login, registro, login con
  // token): el servidor verifica la contraseña con PBKDF2, lento a propósito,
  // y en el móvil se suman la red y el primer TLS. Con los 4 s de las demás
  // consultas, el login a veces se cortaba antes de la respuesta -- y el
  // servidor sí había abierto la sesión (visto en el móvil, 2026-09-11).
  static constexpr int kTimeoutCuentaMs = 12000;
  //  Las seis, mismo patrón efímero que refrescarSalas()/listarGuardadas()
  //  (no tocan socket_, la conexión persistente de la partida) -- token_ se
  //  guarda internamente en las que dan sesión (registrar/iniciarSesion/
  //  iniciarSesionConToken), igual que nombre_ ya se actualiza solo con
  //  NOMBRE_ASIGNADO. A partir de ahí, conectar()/crearSala()/unirseASala()/
  //  cargarPartidaGuardada() ya mandan este token_ solos.

  Q_INVOKABLE void registrar(const QString& host, quint16 puerto, QString username, QString password) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::REGISTER, {
        {"username", username.toStdString()},
        {"password", password.toStdString()},
        {"con_codigo", "1"},
    }), [this](const std::string& payload, FalloEfimero fallo) {
      // Sin respuesta NO es un "no" del servidor: sin mensaje propio, el error
      // salía en blanco y parecía que el botón no hacía nada. Lo que se emite
      // es una CLAVE para Idioma.t() (ver docs/plan-idiomas.md), no una frase.
      if (fallo != FalloEfimero::Ninguno) {
        emit registroError(claveDeFallo(fallo));
        return;
      }
      if (net::jsonGetStr(payload, "evento") == "REGISTRO_OK") {
        token_ = QString::fromStdString(net::jsonGetStr(payload, "token"));
        nombre_ = QString::fromStdString(net::jsonGetStr(payload, "username"));
        emit registroOk(net::jsonGetInt(payload, "account_id"), nombre_, token_,
                        QString::fromStdString(net::jsonGetStr(payload, "codigo")));
      } else {
        emit registroError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    }, kTimeoutCuentaMs);
  }

  Q_INVOKABLE void iniciarSesion(const QString& host, quint16 puerto, QString username, QString password) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::LOGIN, {
        {"username", username.toStdString()},
        {"password", password.toStdString()},
    }), [this](const std::string& payload, FalloEfimero fallo) {
      // Ver registrar(): clave para Idioma.t(), y un mensaje distinto si lo que
      // falló fue la red (se arregla mirando la conexión) o el plazo (reintentar).
      if (fallo != FalloEfimero::Ninguno) {
        emit loginError(claveDeFallo(fallo));
        return;
      }
      if (net::jsonGetStr(payload, "evento") == "LOGIN_OK") {
        token_ = QString::fromStdString(net::jsonGetStr(payload, "token"));
        nombre_ = QString::fromStdString(net::jsonGetStr(payload, "username"));
        emit loginOk(net::jsonGetInt(payload, "account_id"), nombre_, token_);
      } else {
        emit loginError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    }, kTimeoutCuentaMs);
  }

  /// Contraseña nueva con un código de recuperación (el propio o uno del administrador).
  /// Si vale, deja la sesión abierta, como iniciarSesion().
  Q_INVOKABLE void recuperarPassword(const QString& host, quint16 puerto, QString username,
                                     QString codigo, QString passwordNueva) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::RECUPERAR_PASSWORD, {
        {"username",       username.toStdString()},
        {"codigo",         codigo.toStdString()},
        {"password_nueva", passwordNueva.toStdString()},
    }), [this](const std::string& payload, FalloEfimero fallo) {
      if (fallo != FalloEfimero::Ninguno) {
        emit loginError(claveDeFallo(fallo));
        return;
      }
      if (net::jsonGetStr(payload, "evento") == "RECUPERACION_OK") {
        token_ = QString::fromStdString(net::jsonGetStr(payload, "token"));
        nombre_ = QString::fromStdString(net::jsonGetStr(payload, "username"));
        emit recuperacionOk(net::jsonGetInt(payload, "account_id"), nombre_, token_,
                            QString::fromStdString(net::jsonGetStr(payload, "codigo")));
      } else {
        emit loginError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    }, kTimeoutCuentaMs);
  }

  /// Código de recuperación nuevo para la propia cuenta (el anterior deja de valer).
  Q_INVOKABLE void crearCodigoRecuperacion(const QString& host, quint16 puerto, QString token,
                                           QString password) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::CREAR_CODIGO_RECUPERACION, {
        {"token",    token.toStdString()},
        {"password", password.toStdString()},
    }), [this](const std::string& payload, FalloEfimero fallo) {
      if (net::jsonGetStr(payload, "evento") == "CODIGO_RECUPERACION_OK") {
        emit codigoRecuperacionCreado(QString::fromStdString(net::jsonGetStr(payload, "codigo")));
      } else {
        emit codigoRecuperacionError(fallo != FalloEfimero::Ninguno
                                         ? claveDeFallo(fallo)
                                         : QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    }, kTimeoutCuentaMs);
  }

  // ── Convivencia (Convivencia.cpp) ──────────────────────────────────────────
  // Todas contestan con convivenciaRespuesta(accion, ok, mensaje, accountId).
  Q_INVOKABLE void quitarAmigo(const QString& host, quint16 puerto, QString token, int accountId) {
    pedirConvivencia(host, puerto, "quitar", net::MsgType::QUITAR_AMIGO, token, accountId);
  }
  Q_INVOKABLE void bloquearJugador(const QString& host, quint16 puerto, QString token, int accountId) {
    pedirConvivencia(host, puerto, "bloquear", net::MsgType::BLOQUEAR, token, accountId);
  }
  Q_INVOKABLE void desbloquearJugador(const QString& host, quint16 puerto, QString token, int accountId) {
    pedirConvivencia(host, puerto, "desbloquear", net::MsgType::DESBLOQUEAR, token, accountId);
  }
  Q_INVOKABLE void denunciar(const QString& host, quint16 puerto, QString token, int accountId, QString que,
                             QString motivo, QString nota, bool bloquear) {
    pedirConvivencia(host, puerto, "denunciar", net::MsgType::DENUNCIAR, token, accountId,
                     {{"que", que.toStdString()},
                      {"motivo", motivo.toStdString()},
                      {"nota", nota.toStdString()},
                      {"bloquear", bloquear ? "1" : "0"}});
  }
  Q_INVOKABLE void marcarAvisoVisto(const QString& host, quint16 puerto, QString token, int id) {
    pedirConvivencia(host, puerto, "aviso", net::MsgType::MARCAR_AVISO_VISTO, token, 0,
                     {{"id", std::to_string(id)}});
  }
  /// Si sale bien llega logoutOk(), como al cerrar sesión: aquí tampoco queda nada de la cuenta.
  Q_INVOKABLE void borrarCuenta(const QString& host, quint16 puerto, QString token, QString password) {
    pedirConvivencia(host, puerto, "borrar", net::MsgType::BORRAR_CUENTA, token, 0,
                     {{"password", password.toStdString()}});
  }
  Q_INVOKABLE void listarBloqueados(const QString& host, quint16 puerto) {
    if (token_.isEmpty()) return;
    consultarCuenta(host, puerto, token_,
        net::buildMsg(net::MsgType::LISTAR_BLOQUEADOS, {{"token", token_.toStdString()}}),
        [this](const std::string& payload) {
          if (net::jsonGetStr(payload, "evento") != "BLOQUEADOS_LISTA") return;
          emit bloqueadosActualizados(
              parsearFilasChat(net::jsonGetStr(payload, "bloqueados"), {"accountId", "username"}));
        });
  }

  Q_INVOKABLE void adminDenuncias(const QString& host, quint16 puerto, QString token) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::ADMIN_DENUNCIAS, {{"token", token.toStdString()}}),
        [this](const std::string& payload) {
          if (net::jsonGetStr(payload, "evento") != "ADMIN_DENUNCIAS_LISTA") return;
          emit adminDenunciasActualizadas(
              parsearFilasChat(net::jsonGetStr(payload, "denuncias"),
                               {"id", "accountId", "que", "motivo", "fecha", "sanciones", "username", "de", "nota"}),
              parsearFilasChat(net::jsonGetStr(payload, "suspendidas"),
                               {"accountId", "username", "motivo", "desde", "hasta", "sanciones"}));
        });
  }
  /// La copia de lo denunciado: fotos (como "data:", vacías si no hay) y lo que dijo.
  Q_INVOKABLE void adminContenidoDenuncia(const QString& host, quint16 puerto, QString token, int id) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::ADMIN_DENUNCIA_CONTENIDO, {
        {"token", token.toStdString()}, {"id", std::to_string(id)},
    }), [this](const std::string& payload) {
      if (net::jsonGetStr(payload, "evento") != "ADMIN_DENUNCIA_CONTENIDO") return;
      const auto imagen = [&payload](const char* campo) {
        const std::string b64 = net::jsonGetStr(payload, campo);
        return b64.empty() ? QString() : "data:image/jpeg;base64," + QString::fromStdString(b64);
      };
      emit adminContenidoRecibido(net::jsonGetInt(payload, "id"), imagen("foto"), imagen("foto_mesa"),
                                  parsearFilasChat(net::jsonGetStr(payload, "texto"), {"hora", "sitio", "texto"}));
    }, kTimeoutCuentaMs);
  }
  /// @p minutos: "" = solo mirar, "-1" = dejarlo estar, "0" = ya; si no, lo que se espera a las mesas.
  Q_INVOKABLE void adminServidor(const QString& host, quint16 puerto, QString token, QString minutos) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::ADMIN_SERVIDOR,
                      {{"token", token.toStdString()}, {"minutos", minutos.toStdString()}}),
        [this](const std::string& payload) {
          if (net::jsonGetStr(payload, "evento") != "ADMIN_SERVIDOR_ESTADO") {
            emit adminServidorActualizado({{"responde", false}});
            return;
          }
          emit adminServidorActualizado(
              {{"responde", true},
               {"segundos", net::jsonGetInt(payload, "segundos")},
               {"desde", QString::fromStdString(net::jsonGetStr(payload, "desde")).toLongLong()},
               {"mesas", parsearFilasChat(net::jsonGetStr(payload, "mesas"), {"jugadores", "mano", "manos", "nombre"})}});
        });
  }
  Q_INVOKABLE void adminResolverDenuncia(const QString& host, quint16 puerto, QString token, int id, QString hacer,
                                         int dias) {
    pedirConvivencia(host, puerto, "admin", net::MsgType::ADMIN_RESOLVER_DENUNCIA, token, 0,
                     {{"id", std::to_string(id)}, {"hacer", hacer.toStdString()}, {"dias", std::to_string(dias)}});
  }
  /// @p dias: 0 = para siempre, -1 = levantar la suspensión.
  Q_INVOKABLE void adminSuspender(const QString& host, quint16 puerto, QString token, QString username, QString motivo,
                                  int dias) {
    pedirConvivencia(host, puerto, "admin", net::MsgType::ADMIN_SUSPENDER, token, 0,
                     {{"username", username.toStdString()},
                      {"motivo", motivo.toStdString()},
                      {"dias", std::to_string(dias)}});
  }

  /// Reautenticación silenciosa con el token que el cliente ya tenía
  /// guardado (Settings) -- se llama al arrancar, antes de mostrar Inicio.
  Q_INVOKABLE void iniciarSesionConToken(const QString& host, quint16 puerto, QString token) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::LOGIN_TOKEN, {
        {"token", token.toStdString()},
    }), [this](const std::string& payload) {
      // Sin respuesta NO es un token inválido: tratarlo así borraba el token
      // guardado ante un simple corte de red al arrancar. El token se queda
      // y QML reintenta cuando haya servidor (reautenticacionSinRespuesta).
      if (payload.empty()) { emit reautenticacionSinRespuesta(); return; }
      if (net::jsonGetStr(payload, "evento") == "LOGIN_OK") {
        token_ = QString::fromStdString(net::jsonGetStr(payload, "token"));
        nombre_ = QString::fromStdString(net::jsonGetStr(payload, "username"));
        emit loginOk(net::jsonGetInt(payload, "account_id"), nombre_, token_);
      } else {
        emit sesionInvalida(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    }, kTimeoutCuentaMs);
  }

  /// Cierra sesión: revoca el token en el servidor y lo olvida aquí --
  /// conectar()/crearSala()/etc. volverán a mandar "token" vacío (invitado)
  /// hasta el próximo login. No falla nunca de forma visible (ver LOGOUT
  /// en el servidor): token_ se limpia siempre, haya o no respuesta.
  Q_INVOKABLE void cerrarSesion(const QString& host, quint16 puerto, QString token) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::LOGOUT, {
        {"token", token.toStdString()},
    }), [this](const std::string& /*payload*/) {
      olvidarSesion();
      emit logoutOk();
    });
  }

  /// La parte de aquí de cerrarSesion(), sin preguntar al servidor: para cuando es él quien
  /// ya la ha cerrado (sesionCerrada()).
  Q_INVOKABLE void olvidarSesion() {
    token_.clear();
    desconectarPresencia();
    // Que la próxima cuenta no entre con el nivel, la mesa y el marco de esta.
    estadisticasCuenta_.clear();
    loadoutMarco_.clear();
    temporada_.clear();
    emit estadisticasCuentaCambiaron();
    emit loadoutMarcoCambiaron();
    emit temporadaCambio();
  }

  Q_INVOKABLE void cambiarNombreUsuario(const QString& host, quint16 puerto, QString token,
                                        QString nuevoUsername) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::CHANGE_USERNAME, {
        {"token",          token.toStdString()},
        {"nuevo_username", nuevoUsername.toStdString()},
    }), [this](const std::string& payload) {
      if (net::jsonGetStr(payload, "evento") == "USERNAME_CAMBIADO") {
        nombre_ = QString::fromStdString(net::jsonGetStr(payload, "username"));
        emit usernameCambiado(nombre_);
      } else {
        emit usernameError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  Q_INVOKABLE void cambiarPassword(const QString& host, quint16 puerto, QString token,
                                   QString passwordActual, QString passwordNueva) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::CHANGE_PASSWORD, {
        {"token",           token.toStdString()},
        {"password_actual", passwordActual.toStdString()},
        {"password_nueva",  passwordNueva.toStdString()},
    }), [this, host, puerto](const std::string& payload) {
      if (net::jsonGetStr(payload, "evento") == "PASSWORD_CAMBIADA") {
        // El servidor ha cortado la presencia de todas las sesiones: esta sigue valiendo.
        presenciaHost_ = host;
        presenciaPuerto_ = puerto;
        reconectarPresencia();
        emit passwordCambiada();
      } else {
        emit passwordError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  /// Estadísticas propias -- token vacío (invitado) ni se manda, el
  /// servidor respondería igualmente a cero pero no tiene sentido
  /// preguntar. Mismo patrón efímero que cambiarPassword() (token explícito
  /// en vez de token_ interno -- QML ya lo tiene en ventana.tokenSesion).
  //
  // QVariantMap vía Q_PROPERTY en vez de veinte parámetros en la señal --
  // MISMO motivo que estadisticasFinCambiaron/manosDisputadasFinal arriba
  // (bug real de Android: una señal con demasiados parámetros conectada
  // desde QML pierde los últimos SOLO en el APK, nunca en escritorio).
  // Aquí ni siquiera hacen falta propiedades sueltas por campo -- un único
  // QVariantMap ya evita el problema (una señal de UN parámetro) y QML lo
  // desestructura por nombre de campo, no por posición.
  /**
   * @brief Entrega al servidor el XP acumulado jugando SIN CONEXIÓN.
   *
   * El servidor NO se cree el número tal cual: lo acota a lo plausible para
   * el tiempo real transcurrido desde la última sincronización (ver
   * AccountManager::sincronizarXpOffline()). Por eso la respuesta trae
   * "acreditado" además de "reclamado" -- pueden no coincidir, y el cliente
   * debe descontar de su bolsa local lo que de verdad se acreditó, no lo
   * que pidió.
   */
  // ── Paridad con LocalGameClient ─────────────────────────────────────────
  //  QML llama a estas dos sobre "redcliente" solo en rutas donde ese
  //  objeto es el cliente LOCAL (justo después de modoJuego.activarModoLocal()).
  //  Existen aquí igualmente, como no-ops, para que una llamada por error
  //  desde el modo red sea inocua en vez de un TypeError silencioso en
  //  consola -- la parte cara de este proyecto ha sido justamente perseguir
  //  esa clase de fallo. La paridad va en los DOS sentidos: si mañana se
  //  añade un Q_INVOKABLE a uno de los dos clientes que QML pueda invocar,
  //  el otro lo necesita también.
  Q_INVOKABLE void iniciarPartidaLocal(const QString&, int, int, int, int, int, bool, int,
                                       int, bool, bool) {}
  Q_INVOKABLE void setAcumularXpOffline(bool) {}
  /// Paridad con LocalGameClient: las pausas de animación las pone el servidor, no el cliente.
  Q_INVOKABLE void setPausasAnimacion(bool) {}
  Q_INVOKABLE void setRetoEnCurso(const QString&) {}
  Q_INVOKABLE void continuarReto(const QString&, int) {}

  Q_INVOKABLE void sincronizarXpOffline(const QString& host, quint16 puerto, QString token,
                                        int xp) {
    if (token.isEmpty() || xp <= 0) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::SINCRONIZAR_XP_OFFLINE,
                      {{"token", token.toStdString()}, {"xp", std::to_string(xp)}}),
        [this](const std::string& payload) {
          emit xpOfflineSincronizado(
              net::jsonGetInt(payload, "acreditado"),
              net::jsonGetInt(payload, "reclamado"),
              QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
        });
  }

  /**
   * @brief Entrega al servidor victoria básica/logros/contador ganados SIN
   * CONEXIÓN -- análogo a sincronizarXpOffline() pero para lo que un humano
   * ya consigue HOY jugando solo contra bots ONLINE sin ningún umbral
   * antifarm (ver AccountManager::sincronizarProgresoOffline()): el marco
   * de Hierro y los logros "trasnochador"/"la_corona"/"escalera_color"/
   * "poker_ases". No se envía nada si no hay nada pendiente.
   */
  Q_INVOKABLE void sincronizarProgresoOffline(const QString& host, quint16 puerto, QString token,
                                              bool ganoPartida, QStringList logros,
                                              int boteSinShowdown, QString manosMostradas) {
    if (token.isEmpty()) return;
    if (!ganoPartida && logros.isEmpty() && boteSinShowdown <= 0 && manosMostradas.isEmpty()) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::SINCRONIZAR_PROGRESO_OFFLINE,
                      {{"token", token.toStdString()},
                       {"gano_partida", ganoPartida ? "1" : "0"},
                       {"logros", logros.join(',').toStdString()},
                       {"bote_sin_showdown", std::to_string(boteSinShowdown)},
                       {"manos_mostradas", manosMostradas.toStdString()}}),
        [this](const std::string& payload) {
          QStringList logrosDesbloqueados =
              QString::fromStdString(net::jsonGetStr(payload, "logros_desbloqueados"))
                  .split(',', Qt::SkipEmptyParts);
          emit progresoOfflineSincronizado(
              net::jsonGetInt(payload, "marco_basico_otorgado") != 0, logrosDesbloqueados,
              net::jsonGetInt(payload, "bote_sin_showdown_acreditado"),
              QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
        });
  }

  Q_INVOKABLE void consultarEstadisticas(const QString& host, quint16 puerto, QString token) {
    if (token.isEmpty()) return;
    consultarCuenta(host, puerto, token,
        net::buildMsg(net::MsgType::CONSULTAR_ESTADISTICAS, {{"token", token.toStdString()}}),
        [this, token](const std::string& payload) {
          if (net::jsonGetInt(payload, "sesion_cerrada") == 1) {
            emit sesionCerrada(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
            return;
          }
          QVariantMap m;
          m["esAdmin"] = net::jsonGetInt(payload, "es_admin") != 0;
          m["denuncias"] = net::jsonGetInt(payload, "denuncias");
          // Un administrador pudo cambiarlo (Convivencia.cpp).
          m["username"] = QString::fromStdString(net::jsonGetStr(payload, "username"));
          if (!m["username"].toString().isEmpty() && token == token_) nombre_ = m["username"].toString();
          m["aviso"] = QString::fromStdString(net::jsonGetStr(payload, "aviso"));  // "id|tipo|motivo"
          // Un servidor anterior no lo manda: sin la clave, no se ofrece ni se avisa.
          const std::string codigoEn = net::jsonGetStr(payload, "codigo_recuperacion");
          if (!codigoEn.empty()) m["codigoRecuperacionEn"] = QString::fromStdString(codigoEn).toLongLong();
          m["xpTotal"] = net::jsonGetInt(payload, "xp_total");
          m["treboles"] = net::jsonGetInt(payload, "treboles");
          m["tieneMarcoBasico"] = net::jsonGetInt(payload, "tiene_marco_basico") != 0;
          m["vecesGanoSinShowdown"] = net::jsonGetInt(payload, "veces_gano_sin_showdown");
          m["rachaManosGanadas"] = net::jsonGetInt(payload, "racha_manos_ganadas");
          m["manosJugadas"] = net::jsonGetInt(payload, "manos_jugadas");
          m["manosGanadas"] = net::jsonGetInt(payload, "manos_ganadas");
          m["partidasJugadas"] = net::jsonGetInt(payload, "partidas_jugadas");
          m["partidasGanadas"] = net::jsonGetInt(payload, "partidas_ganadas");
          m["rachaActual"] = net::jsonGetInt(payload, "racha_actual");
          m["rachaMaxima"] = net::jsonGetInt(payload, "racha_maxima");
          m["mayorBote"] = net::jsonGetInt(payload, "mayor_bote");
          m["mejorManoNombre"] = QString::fromStdString(net::jsonGetStr(payload, "mejor_mano_nombre"));
          m["mejorManoFecha"] = net::jsonGetInt(payload, "mejor_mano_fecha");
          m["vecesCartaAlta"] = net::jsonGetInt(payload, "veces_carta_alta");
          m["vecesPareja"] = net::jsonGetInt(payload, "veces_pareja");
          m["vecesDoblePareja"] = net::jsonGetInt(payload, "veces_doble_pareja");
          m["vecesTrio"] = net::jsonGetInt(payload, "veces_trio");
          m["vecesEscalera"] = net::jsonGetInt(payload, "veces_escalera");
          m["vecesColor"] = net::jsonGetInt(payload, "veces_color");
          m["vecesFullHouse"] = net::jsonGetInt(payload, "veces_full_house");
          m["vecesPoker"] = net::jsonGetInt(payload, "veces_poker");
          m["vecesEscaleraColor"] = net::jsonGetInt(payload, "veces_escalera_color");
          m["vecesEscaleraReal"] = net::jsonGetInt(payload, "veces_escalera_real");
          // Retos > Diario y Racha (docs/plan-retos-diario-racha.md, 2026-09-22) -- para
          // pintar el calendario y saber si el reto de hoy ya se reclamó sin una consulta aparte.
          m["rachaUltimoDia"] = net::jsonGetInt(payload, "racha_ultimo_dia");
          m["rachaDiaActual"] = net::jsonGetInt(payload, "racha_dia_actual");
          m["retoDiarioUltimoDia"] = net::jsonGetInt(payload, "reto_diario_ultimo_dia");
          // Bloque de logros 2026-10-01, expuestas 2026-10-02 para "cuánto
          // te queda" en Logros (Milenario/Racha invencible/Racha de
          // faroles/Cobarde detectado/Se fue por tabaco).
          m["rachaFaroles"] = net::jsonGetInt(payload, "racha_faroles");
          m["vecesRetirado"] = net::jsonGetInt(payload, "veces_retirado");
          m["vecesAbandonada"] = net::jsonGetInt(payload, "veces_abandonada");
          estadisticasCuenta_ = m;
          emit estadisticasCuentaCambiaron();
        });
  }

  /// Fase 1 del sistema de progresión (ver memoria qt_progression_system_design)
  /// -- dispara la herramienta de estadísticas mínima. Solo tiene efecto si
  /// la cuenta del token es admin (accounts.es_admin, ver
  /// AccountManager::migrarEsquema v6); el botón de QML que llama a esto ya
  /// se oculta si estadisticasCuenta.esAdmin es false, pero el servidor es
  /// quien de verdad lo hace cumplir.
  Q_INVOKABLE void exportarEstadisticas(const QString& host, quint16 puerto, QString token) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::EXPORTAR_ESTADISTICAS, {{"token", token.toStdString()}}),
        [this](const std::string& payload) {
          if (net::jsonGetStr(payload, "evento") == "ESTADISTICAS_EXPORTADAS") {
            emit estadisticasExportadas(QString::fromStdString(net::jsonGetStr(payload, "archivo")));
          } else {
            emit estadisticasExportadasError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
          }
        });
  }

  /// Fase 4 del sistema de progresión (ver memoria qt_progression_system_design)
  /// -- catálogo completo de logros + cuáles tiene desbloqueados la cuenta
  /// del token. Exige sesión (a diferencia de consultarRanking()) -- token
  /// vacío ni se manda, mismo criterio que consultarEstadisticas().
  Q_INVOKABLE void consultarLogros(const QString& host, quint16 puerto, QString token) {
    if (token.isEmpty()) return;
    consultarCuenta(host, puerto, token,
        net::buildMsg(net::MsgType::CONSULTAR_LOGROS, {{"token", token.toStdString()}}),
        [this](const std::string& payload) {
          static const QStringList campos = {"codigo", "rareza", "xpRecompensa",
                                              "desbloqueado", "desbloqueadoEn",
                                              "nombre", "descripcion", "reclamado"};
          emit logrosActualizados(
              parsearFilasChat(net::jsonGetStr(payload, "logros"), campos));
        });
  }

  /// Reclama un logro ya desbloqueado: el servidor concede su XP y objetos.
  /// El cliente no manda nunca qué se concede.
  Q_INVOKABLE void reclamarLogro(const QString& host, quint16 puerto, QString token, QString codigo) {
    if (token.isEmpty()) return;
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::RECLAMAR_LOGRO, {
        {"token",  token.toStdString()},
        {"codigo", codigo.toStdString()},
    }), [this, codigo](const std::string& payload) {
      if (payload.empty()) {
        emit logroReclamarError(QStringLiteral("error_conexion_timeout"));
        return;
      }
      if (net::jsonGetStr(payload, "evento") == "LOGRO_RECLAMADO") {
        emit logroReclamado(codigo);
      } else {
        emit logroReclamarError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  // ── Fase 5 del sistema de progresión: marcos v2 + tienda ────────────────
  //  Mismo criterio de sesión obligatoria que consultarLogros().

  Q_INVOKABLE void consultarTienda(const QString& host, quint16 puerto, QString token) {
    if (token.isEmpty()) return;
    consultarCuenta(host, puerto, token,
        net::buildMsg(net::MsgType::CONSULTAR_TIENDA, {
            {"token", token.toStdString()},
            {"temporadas", "1"},  // este cliente sabe dibujar los objetos de temporada
        }),
        [this](const std::string& payload) {
          static const QStringList campos = {"codigo", "categoria", "precioTreboles",
                                              "nivelMinimo", "esDeLogro", "poseido",
                                              "equipado", "nombre", "rareza", "logroNombre",
                                              "temporada", "via"};
          emit tiendaActualizada(
              parsearFilasChat(net::jsonGetStr(payload, "tienda"), campos));
        });
  }

  Q_INVOKABLE void comprarObjeto(const QString& host, quint16 puerto, QString token, QString codigo) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::COMPRAR_OBJETO, {
        {"token",  token.toStdString()},
        {"codigo", codigo.toStdString()},
    }), [this](const std::string& payload) {
      if (net::jsonGetStr(payload, "evento") == "OBJETO_COMPRADO") {
        emit objetoComprado(QString::fromStdString(net::jsonGetStr(payload, "codigo")));
      } else {
        emit objetoCompraError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  /// @param codigo vacío desequipa ese slot.
  /// @param acabado solo para decoraciones: un metal de marco igual o por
  /// debajo del propio, o "" = sigue al marco (fase 2 del material).
  Q_INVOKABLE void equiparObjeto(const QString& host, quint16 puerto, QString token,
                                  QString slot, QString codigo, QString acabado = QString()) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::EQUIPAR_OBJETO, {
        {"token",   token.toStdString()},
        {"slot",    slot.toStdString()},
        {"codigo",  codigo.toStdString()},
        {"acabado", acabado.toStdString()},
    }), [this](const std::string& payload) {
      if (net::jsonGetStr(payload, "evento") == "OBJETO_EQUIPADO") {
        emit objetoEquipado(QString::fromStdString(net::jsonGetStr(payload, "slot")),
                             QString::fromStdString(net::jsonGetStr(payload, "codigo")));
      } else {
        emit objetoEquiparError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  /// Torneos > Solitario (Fase 6, ver docs/plan-torneos-solitario.md):
  /// reclama la recompensa de @p codigoReto ("reto_solitario_N") -- exige
  /// conexión real a propósito, a diferencia de JUGAR el reto (motor local,
  /// sin servidor). El cliente NUNCA manda cuántos Tréboles son -- los fija
  /// el servidor (ver kRetosSolitario, AccountManager.cpp).
  Q_INVOKABLE void reclamarRecompensaReto(const QString& host, quint16 puerto, QString token,
                                          QString codigoReto) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::RECLAMAR_RECOMPENSA_RETO, {
        {"token",  token.toStdString()},
        {"codigo", codigoReto.toStdString()},
    }), [this, codigoReto](const std::string& payload) {
      if (payload.empty()) {
        emit retoReclamarError(QStringLiteral("error_conexion_timeout"));  // clave para Idioma.t()
        return;
      }
      if (net::jsonGetStr(payload, "evento") == "RETO_RECLAMADO") {
        emit retoReclamado(codigoReto, net::jsonGetInt(payload, "treboles"));
      } else {
        emit retoReclamarError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  /// Retos > Diario (docs/plan-retos-diario-racha.md, 2026-09-22): reclama la victoria
  /// de @p codigoReto ("reto_diario_..."), uno del pool fijo -- sin orden ni predecesor
  /// (a diferencia de la escalera), con tope SEMANAL (3 reclamos, ver el servidor). El
  /// cliente nunca manda cuántos Tréboles son (fijo, 10).
  Q_INVOKABLE void reclamarRetoDiario(const QString& host, quint16 puerto, QString token,
                                      QString codigoReto) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::RECLAMAR_RETO_DIARIO, {
        {"token",  token.toStdString()},
        {"codigo", codigoReto.toStdString()},
    }), [this, codigoReto](const std::string& payload) {
      if (payload.empty()) {
        emit retoDiarioReclamarError(QStringLiteral("error_conexion_timeout"));
        return;
      }
      if (net::jsonGetStr(payload, "evento") == "RETO_DIARIO_RECLAMADO") {
        emit retoDiarioReclamado(codigoReto, net::jsonGetInt(payload, "treboles"));
      } else {
        emit retoDiarioReclamarError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  /// Retos > Racha (docs/plan-retos-diario-racha.md): reclamo manual diario, sin jugar
  /// nada -- calendario de 7 días, se rompe si falta un día. El servidor decide el día
  /// alcanzado y los Tréboles (3, o 20 + título el día 7); el cliente no manda nada más
  /// que el token.
  Q_INVOKABLE void reclamarRachaSemanal(const QString& host, quint16 puerto, QString token) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::RECLAMAR_RACHA_SEMANAL, {
        {"token", token.toStdString()},
    }), [this](const std::string& payload) {
      if (payload.empty()) {
        emit rachaReclamarError(QStringLiteral("error_conexion_timeout"));
        return;
      }
      if (net::jsonGetStr(payload, "evento") == "RACHA_RECLAMADA") {
        emit rachaReclamada(net::jsonGetInt(payload, "treboles"), net::jsonGetInt(payload, "dia"));
      } else {
        emit rachaReclamarError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  // ── Temporadas (docs/plan-temporadas.md) ──────────────────────────────────

  /// Cómo va la temporada y las ya cerradas. Sin sesión (token vacío) también vale. Deja el
  /// resultado en la Q_PROPERTY "temporada"; un servidor anterior no contesta y se queda vacía.
  Q_INVOKABLE void consultarTemporada(const QString& host, quint16 puerto, QString token) {
    consultarCuenta(host, puerto, token,
        net::buildMsg(net::MsgType::CONSULTAR_TEMPORADA, {{"token", token.toStdString()}}),
        [this](const std::string& payload) {
          const QString tema = QString::fromStdString(net::jsonGetStr(payload, "tema"));
          if (tema.isEmpty()) return;
          QVariantMap m;
          m["tema"] = tema;
          for (const char* campo : {"min_partidas", "min_rivales", "jugadores", "partidas", "victorias",
                                    "elo", "rivales", "puesto", "retos", "sin_ver"}) {
            m[campo] = net::jsonGetInt(payload, campo);
          }
          // La cuenta atrás se mide con el reloj de aquí: se guarda cuánto se lleva con el del
          // servidor, que es quien cierra.
          const qint64 ahora = QString::fromStdString(net::jsonGetStr(payload, "ahora")).toLongLong();
          const qint64 desfase = ahora - QDateTime::currentSecsSinceEpoch();
          m["termina"] = static_cast<double>(
              QString::fromStdString(net::jsonGetStr(payload, "termina")).toLongLong() - desfase);
          m["iniciada"] = static_cast<double>(
              QString::fromStdString(net::jsonGetStr(payload, "iniciada")).toLongLong());
          QVariantList cerradas;
          const QStringList filas = QString::fromStdString(net::jsonGetStr(payload, "cerradas"))
                                        .split(QChar(0x1E), Qt::SkipEmptyParts);
          for (const QString& fila : filas) {
            const QStringList c = fila.split(QChar(0x1F));
            if (c.size() < 9) continue;
            QVariantMap t;
            t["id"] = c[0].toInt();
            t["tema"] = c[1];
            t["iniciada"] = c[2].toDouble();
            t["cerrada"] = c[3].toDouble();
            t["puesto"] = c[4].toInt();
            t["elo"] = c[5].toInt();
            t["partidas"] = c[6].toInt();
            t["jugadores"] = c[7].toInt();
            t["treboles"] = c[8].toInt();
            QVariantList podio;
            for (int i = 9; i + 1 < c.size(); i += 2) {
              podio.append(QVariantMap{{"nombre", c[i]}, {"elo", c[i + 1].toInt()}});
            }
            t["podio"] = podio;
            cerradas.append(t);
          }
          m["cerradas"] = cerradas;
          temporada_ = m;
          emit temporadaCambio();
        });
  }

  Q_INVOKABLE void marcarTemporadaVista(const QString& host, quint16 puerto, QString token, int id) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::MARCAR_TEMPORADA_VISTA, {
        {"token", token.toStdString()}, {"id", std::to_string(id)},
    }), [](const std::string&) {});
  }

  /// @p codigo "temporada_<tema>_<1-5>".
  Q_INVOKABLE void reclamarRetoTemporada(const QString& host, quint16 puerto, QString token, QString codigo) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::RECLAMAR_RETO_TEMPORADA, {
        {"token", token.toStdString()}, {"codigo", codigo.toStdString()},
    }), [this, codigo](const std::string& payload) {
      if (net::jsonGetStr(payload, "evento") == "RETO_TEMPORADA_RECLAMADO") {
        emit retoTemporadaReclamado(codigo, net::jsonGetInt(payload, "treboles"));
      } else {
        emit retoTemporadaError(codigo, payload.empty() ? QStringLiteral("error_conexion_timeout")
                                                        : QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    });
  }

  /// @p accion "cerrar" | "fin" (con @p termina en segundos Unix). Solo administradores.
  Q_INVOKABLE void adminTemporada(const QString& host, quint16 puerto, QString token, QString accion,
                                  double termina) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::ADMIN_TEMPORADA, {
        {"token", token.toStdString()}, {"accion", accion.toStdString()},
        {"termina", std::to_string(static_cast<long long>(termina))},
    }), [this](const std::string& payload) {
      emit adminTemporadaRespuesta(net::jsonGetStr(payload, "evento") == "ADMIN_TEMPORADA_OK",
                                   QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
    });
  }

  Q_INVOKABLE void consultarLoadout(const QString& host, quint16 puerto, QString token) {
    if (token.isEmpty()) return;
    consultarCuenta(host, puerto, token,
        net::buildMsg(net::MsgType::CONSULTAR_LOADOUT, {{"token", token.toStdString()}}),
        [this](const std::string& payload) {
          QVariantMap m;
          m["textura"] = QString::fromStdString(net::jsonGetStr(payload, "textura"));
          m["efecto"] = QString::fromStdString(net::jsonGetStr(payload, "efecto"));
          m["decoracionLateral1"] = QString::fromStdString(net::jsonGetStr(payload, "decoracion_lateral_1"));
          m["decoracionLateral2"] = QString::fromStdString(net::jsonGetStr(payload, "decoracion_lateral_2"));
          m["decoracionSuperior"] = QString::fromStdString(net::jsonGetStr(payload, "decoracion_superior"));
          m["titulo"] = QString::fromStdString(net::jsonGetStr(payload, "titulo"));
          m["acabadoLateral1"] = QString::fromStdString(net::jsonGetStr(payload, "acabado_lateral_1"));
          m["acabadoLateral2"] = QString::fromStdString(net::jsonGetStr(payload, "acabado_lateral_2"));
          m["acabadoSuperior"] = QString::fromStdString(net::jsonGetStr(payload, "acabado_superior"));
          m["reversoCarta"] = QString::fromStdString(net::jsonGetStr(payload, "reverso_carta"));
          m["tapete"] = QString::fromStdString(net::jsonGetStr(payload, "tapete"));
          m["tapeteBorde"] = QString::fromStdString(net::jsonGetStr(payload, "tapete_borde"));
          m["efectoAllIn"] = QString::fromStdString(net::jsonGetStr(payload, "efecto_allin"));
          loadoutMarco_ = m;
          emit loadoutMarcoCambiaron();
        });
  }

  /// Herramienta de pruebas/admin, punto 2 de la prioridad confirmada
  /// (2026-09-01, ver memoria qt_progression_review_2026_09_01) -- concede
  /// @p codigo (marco/logro/objeto de tienda, ver
  /// AccountManager::adminConcederItem()) a @p usernameDestino de un
  /// tirón. El permiso real (es_admin) lo comprueba el servidor.
  Q_INVOKABLE void adminConcederItem(const QString& host, quint16 puerto, QString token,
                                      QString usernameDestino, QString codigo) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::ADMIN_CONCEDER_ITEM, {
        {"token",            token.toStdString()},
        {"username_destino", usernameDestino.toStdString()},
        {"codigo",           codigo.toStdString()},
    }), [this](const std::string& payload) {
      QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
      if (net::jsonGetStr(payload, "evento") == "ADMIN_CONCEDER_OK") {
        emit adminConcederOk(mensaje);
      } else {
        emit adminConcederError(mensaje);
      }
    });
  }

  /// Código de un solo uso para quien perdió su contraseña (ver AccountManager).
  Q_INVOKABLE void adminCodigoRecuperacion(const QString& host, quint16 puerto, QString token,
                                           QString usernameDestino) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::ADMIN_CODIGO_RECUPERACION, {
        {"token",            token.toStdString()},
        {"username_destino", usernameDestino.toStdString()},
    }), [this](const std::string& payload, FalloEfimero fallo) {
      const bool ok = net::jsonGetStr(payload, "evento") == "ADMIN_CODIGO_OK";
      emit adminCodigoRespuesta(ok, QString::fromStdString(net::jsonGetStr(payload, "username")),
                                ok ? QString::fromStdString(net::jsonGetStr(payload, "codigo"))
                                : fallo != FalloEfimero::Ninguno ? claveDeFallo(fallo)
                                : QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
    });
  }

  /// Segunda mitad del punto 2 (mismo día) -- fabrica @p cantidad cuentas
  /// de prueba con partidas/elo variados. El permiso real (es_admin) lo
  /// comprueba el servidor.
  Q_INVOKABLE void adminFabricarCuentasPrueba(const QString& host, quint16 puerto, QString token,
                                               int cantidad) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::ADMIN_FABRICAR_CUENTAS, {
        {"token",    token.toStdString()},
        {"cantidad", std::to_string(cantidad)},
    }), [this](const std::string& payload) {
      QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
      if (net::jsonGetStr(payload, "evento") == "ADMIN_FABRICAR_OK") {
        emit adminFabricarOk(mensaje);
      } else {
        emit adminFabricarError(mensaje);
      }
    });
  }

  /// Pedido explícito 2026-09-16 -- borra TODAS las cuentas que creó
  /// adminFabricarCuentasPrueba() de un tirón. El permiso real (es_admin)
  /// lo comprueba el servidor.
  Q_INVOKABLE void adminBorrarCuentasPrueba(const QString& host, quint16 puerto, QString token) {
    enviarPeticionEfimera(host, puerto, net::buildMsg(net::MsgType::ADMIN_BORRAR_CUENTAS_PRUEBA, {
        {"token", token.toStdString()},
    }), [this](const std::string& payload) {
      QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
      if (net::jsonGetStr(payload, "evento") == "ADMIN_BORRAR_PRUEBA_OK") {
        emit adminBorrarPruebaOk(mensaje);
      } else {
        emit adminBorrarPruebaError(mensaje);
      }
    });
  }

  // ── Social ────────────────────────────────────────────────────────────────
  //  Las seis, mismo patrón efímero que las de cuentas de arriba -- token_
  //  interno, ninguna toca socket_ (la conexión persistente de la partida).
  //  Respuestas en forma de lista van a parsearFilasSocial() (ver más abajo)
  //  para no repetir el mismo split frágil aquí Y en las dos ramas QML.

  /// Busca cuentas por username (coincidencia parcial). Sin resultados con
  /// invitado (token_ vacío) -- ni siquiera se manda la petición.
  Q_INVOKABLE void buscarJugadores(const QString& host, quint16 puerto, QString consulta) {
    if (token_.isEmpty()) return;
    const int turno = ++ultimaBusqueda_;  // se pide una por letra: solo vale la última
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::BUSCAR_JUGADORES, {
            {"token", token_.toStdString()},
            {"consulta", consulta.toStdString()},
        }),
        [this, turno](const std::string& payload) {
          if (turno != ultimaBusqueda_) return;
          emit jugadoresBusquedaActualizados(parsearFilasSocial(
              net::jsonGetStr(payload, "jugadores"), {"accountId", "pendiente", "username"}));
        });
  }

  Q_INVOKABLE void enviarSolicitudAmistad(const QString& host, quint16 puerto,
                                          QString usernameDestino) {
    if (token_.isEmpty()) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::ENVIAR_SOLICITUD_AMISTAD, {
            {"token", token_.toStdString()},
            {"username_destino", usernameDestino.toStdString()},
        }),
        [this](const std::string& payload) {
          if (net::jsonGetStr(payload, "evento") == "SOLICITUD_ENVIADA") {
            emit solicitudAmistadEnviada();
          } else {
            emit solicitudAmistadError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
          }
        });
  }

  /// Acepta (aceptar=true) o rechaza una solicitud ENTRANTE.
  Q_INVOKABLE void responderSolicitud(const QString& host, quint16 puerto, int solicitudId,
                                      bool aceptar) {
    if (token_.isEmpty()) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::RESPONDER_SOLICITUD, {
            {"token", token_.toStdString()},
            {"solicitud_id", std::to_string(solicitudId)},
            {"aceptar", aceptar ? "1" : "0"},
        }),
        [this](const std::string& payload) {
          if (net::jsonGetStr(payload, "evento") == "SOLICITUD_RESPONDIDA") {
            emit solicitudRespondida();
          } else {
            emit solicitudRespondidaError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
          }
        });
  }

  /// Amigos y qué está haciendo cada uno: "CONECTADO" (en los menús), "EN_PARTIDA", "EN_RETO",
  /// "CON_BOTS" o "DESCONECTADO". Los cambios posteriores llegan solos: amigoEstadoCambio().
  Q_INVOKABLE void listarAmigos(const QString& host, quint16 puerto) {
    if (token_.isEmpty()) return;
    const int alPedir = ++ordenPresencia_;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::LISTAR_AMIGOS, {{"token", token_.toStdString()}, {"estados", "2"}}),
        [this, alPedir](const std::string& payload) {
          if (payload.empty()) return;  // sin respuesta no es "sin amigos": se queda lo que había
          QVariantList amigos = parsearFilasSocial(
              net::jsonGetStr(payload, "amigos"), {"accountId", "estado", "username"});
          // Personalización de cada amigo (campo "avatares", ver el servidor):
          // se fusiona aquí, por accountId, para que QML reciba una sola fila
          // por amigo. Un servidor anterior no lo manda -- las filas quedan
          // tal cual y QML usa valores por defecto.
          const QVariantList avatares = parsearFilasSocial(
              net::jsonGetStr(payload, "avatares"),
              {"accountId", "partidasGanadas", "tieneMarcoBasico", "textura", "efecto",
               "decoracionLateral1", "decoracionLateral2", "decoracionSuperior",
               "acabadoLateral1", "acabadoLateral2", "acabadoSuperior"});
          QHash<int, QVariantMap> avatarPorId;
          for (const QVariant& v : avatares) {
            QVariantMap m = v.toMap();
            avatarPorId.insert(m.value("accountId").toInt(), m);
          }
          for (QVariant& v : amigos) {
            QVariantMap fila = v.toMap();
            const QVariantMap av = avatarPorId.value(fila.value("accountId").toInt());
            for (auto it = av.constBegin(); it != av.constEnd(); ++it) {
              if (it.key() != "accountId") fila.insert(it.key(), it.value());
            }
            // Un aviso recibido después de pedir la lista es más nuevo que ella.
            const auto aviso = avisosPresencia_.constFind(fila.value("accountId").toInt());
            if (aviso != avisosPresencia_.constEnd() && aviso->first > alPedir) fila["estado"] = aviso->second;
            v = fila;
          }
          emit amigosActualizados(amigos);
        });
  }

  /// Solicitudes de amistad ENTRANTES pendientes.
  Q_INVOKABLE void listarSolicitudesPendientes(const QString& host, quint16 puerto) {
    if (token_.isEmpty()) return;
    consultarCuenta(host, puerto, token_,
        net::buildMsg(net::MsgType::LISTAR_SOLICITUDES, {{"token", token_.toStdString()}}),
        [this](const std::string& payload) {
          emit solicitudesActualizadas(parsearFilasSocial(
              net::jsonGetStr(payload, "solicitudes"),
              {"solicitudId", "fromAccountId", "creadoEn", "fromUsername"}));
        });
  }

  /// Cuentas con las que compartiste mesa en las últimas 24h (sin amigos ya).
  Q_INVOKABLE void listarJugadoresRecientes(const QString& host, quint16 puerto) {
    if (token_.isEmpty()) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::LISTAR_JUGADORES_RECIENTES, {{"token", token_.toStdString()}}),
        [this](const std::string& payload) {
          if (payload.empty()) return;
          emit jugadoresRecientesActualizados(parsearFilasSocial(
              net::jsonGetStr(payload, "recientes"), {"accountId", "pendiente", "username"}));
        });
  }

  // ── Cerrar Social v1: chat directo, invitar a sala, perfil ────────────────
  //  Mismo patrón efímero que el resto de Social. CONVERSACION_LISTA/
  //  RESUMEN_CHATS_LISTA llevan texto libre de chat -- parsearFilasChat()
  //  (más abajo) usa separadores de control ('\x1F'/'\x1E'), NO ':'/';'
  //  como parsearFilasSocial(), porque un mensaje real puede contener
  //  cualquiera de esos dos caracteres (ver el comentario de esos MsgType
  //  en Protocol.hpp).

  /// Manda un mensaje directo -- requiere ser amigos (lo valida el
  /// servidor). token_ interno, igual que el resto de Social.
  Q_INVOKABLE void enviarMensajeDirecto(const QString& host, quint16 puerto, int toAccountId,
                                        QString texto) {
    if (token_.isEmpty()) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::ENVIAR_MENSAJE_DIRECTO, {
            {"token", token_.toStdString()},
            {"to_account_id", std::to_string(toAccountId)},
            {"texto", texto.toStdString()},
        }),
        [this](const std::string& payload) {
          if (net::jsonGetStr(payload, "evento") == "MENSAJE_DIRECTO_ENVIADO") {
            emit mensajeDirectoEnviado();
          } else {
            emit mensajeDirectoError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
          }
        });
  }

  /// Historial con un amigo (últimos 50) -- efecto colateral del lado
  /// servidor: marca sus mensajes entrantes como leídos.
  Q_INVOKABLE void listarConversacion(const QString& host, quint16 puerto, int conAccountId) {
    if (token_.isEmpty()) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::LISTAR_CONVERSACION, {
            {"token", token_.toStdString()},
            {"con_account_id", std::to_string(conAccountId)},
        }),
        [this](const std::string& payload) {
          emit conversacionActualizada(parsearFilasChat(
              net::jsonGetStr(payload, "mensajes"),
              {"id", "fromAccountId", "creadoEn", "leido", "texto"}));
        });
  }

  /// Un resumen por interlocutor (último mensaje + no leídos), para la
  /// pestaña "Chats".
  Q_INVOKABLE void listarResumenChats(const QString& host, quint16 puerto) {
    if (token_.isEmpty()) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::LISTAR_RESUMEN_CHATS, {{"token", token_.toStdString()}}),
        [this](const std::string& payload) {
          if (payload.empty()) return;
          emit resumenChatsActualizado(parsearFilasChat(
              net::jsonGetStr(payload, "chats"),
              {"accountId", "ultimoEsMio", "noLeidos", "ultimoEn", "username", "ultimoTexto"}));
        });
  }

  /// Invita a un amigo a @p salaId -- solo llega si ese amigo está
  /// CONECTADO a presencia ahora mismo (ver el plan, no se persiste como
  /// pendiente si no lo está).
  Q_INVOKABLE void invitarASala(const QString& host, quint16 puerto, int toAccountId,
                                QString salaId) {
    if (token_.isEmpty()) return;
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::INVITAR_A_SALA, {
            {"token", token_.toStdString()},
            {"to_account_id", std::to_string(toAccountId)},
            {"sala_id", salaId.toStdString()},
        }),
        [this](const std::string& payload) {
          if (net::jsonGetStr(payload, "evento") == "INVITACION_ENVIADA") {
            emit invitacionEnviada();
          } else {
            emit invitacionError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
          }
        });
  }

  /// Perfil público de OTRA cuenta -- sin exigir sesión iniciada, igual
  /// que consultarRanking(). Rellena la Q_PROPERTY perfilJugador, NUNCA
  /// estadisticasCuenta (esa es siempre la propia).
  Q_INVOKABLE void consultarPerfilJugador(const QString& host, quint16 puerto, int accountId) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::CONSULTAR_PERFIL_JUGADOR, {
            {"account_id", std::to_string(accountId)},
        }),
        [this](const std::string& payload) {
          QVariantMap m;
          m["existe"] = net::jsonGetInt(payload, "existe") != 0;
          m["accountId"] = net::jsonGetInt(payload, "account_id");
          m["username"] = QString::fromStdString(net::jsonGetStr(payload, "username"));
          m["manosJugadas"] = net::jsonGetInt(payload, "manos_jugadas");
          m["manosGanadas"] = net::jsonGetInt(payload, "manos_ganadas");
          m["partidasJugadas"] = net::jsonGetInt(payload, "partidas_jugadas");
          m["partidasGanadas"] = net::jsonGetInt(payload, "partidas_ganadas");
          m["rachaActual"] = net::jsonGetInt(payload, "racha_actual");
          m["rachaMaxima"] = net::jsonGetInt(payload, "racha_maxima");
          m["mayorBote"] = net::jsonGetInt(payload, "mayor_bote");
          m["mejorManoNombre"] = QString::fromStdString(net::jsonGetStr(payload, "mejor_mano_nombre"));
          m["mejorManoFecha"] = net::jsonGetInt(payload, "mejor_mano_fecha");
          m["vecesCartaAlta"] = net::jsonGetInt(payload, "veces_carta_alta");
          m["vecesPareja"] = net::jsonGetInt(payload, "veces_pareja");
          m["vecesDoblePareja"] = net::jsonGetInt(payload, "veces_doble_pareja");
          m["vecesTrio"] = net::jsonGetInt(payload, "veces_trio");
          m["vecesEscalera"] = net::jsonGetInt(payload, "veces_escalera");
          m["vecesColor"] = net::jsonGetInt(payload, "veces_color");
          m["vecesFullHouse"] = net::jsonGetInt(payload, "veces_full_house");
          m["vecesPoker"] = net::jsonGetInt(payload, "veces_poker");
          m["vecesEscaleraColor"] = net::jsonGetInt(payload, "veces_escalera_color");
          m["vecesEscaleraReal"] = net::jsonGetInt(payload, "veces_escalera_real");
          // Visibilidad a otros jugadores (2026-09-01) -- marco/loadout
          // completo y % de logros de ESTA cuenta (no la propia). Mismos
          // nombres de campo que loadoutMarco (Q_PROPERTY) para poder
          // reutilizar el mismo Avatar/CajaTitulo en QML sin traducir.
          m["tieneMarcoBasico"] = net::jsonGetInt(payload, "tiene_marco_basico") != 0;
          m["textura"] = QString::fromStdString(net::jsonGetStr(payload, "textura"));
          m["efecto"] = QString::fromStdString(net::jsonGetStr(payload, "efecto"));
          m["decoracionLateral1"] = QString::fromStdString(net::jsonGetStr(payload, "decoracion_lateral_1"));
          m["decoracionLateral2"] = QString::fromStdString(net::jsonGetStr(payload, "decoracion_lateral_2"));
          m["decoracionSuperior"] = QString::fromStdString(net::jsonGetStr(payload, "decoracion_superior"));
          m["titulo"] = QString::fromStdString(net::jsonGetStr(payload, "titulo"));
          m["acabadoLateral1"] = QString::fromStdString(net::jsonGetStr(payload, "acabado_lateral_1"));
          m["acabadoLateral2"] = QString::fromStdString(net::jsonGetStr(payload, "acabado_lateral_2"));
          m["acabadoSuperior"] = QString::fromStdString(net::jsonGetStr(payload, "acabado_superior"));
          m["logrosDesbloqueados"] = net::jsonGetInt(payload, "logros_desbloqueados");
          m["logrosTotal"] = net::jsonGetInt(payload, "logros_total");
          m["podios"] = QString::fromStdString(net::jsonGetStr(payload, "podios"));
          perfilJugador_ = m;
          emit perfilJugadorCambiaron();
        });
  }

  /// Foto de avatar (2026-10-02) -- pública (como consultarPerfilJugador()),
  /// efímera, cacheada en memoria por accountId (fotosCache_) para no volver
  /// a pedir los mismos bytes si ya se tienen (mesa reemite GAME_STATE en
  /// cada turno, pero el fotoHash de cada asiento solo cambia si alguien
  /// sube una foto nueva). QML no lee la respuesta como señal con payload --
  /// mira el caché vía fotoBase64Cacheada()/fotoHashCacheada() tras recibir
  /// fotoPerfilActualizada(accountId), mismo motivo que loadoutMarco: un
  /// QVariantMap por cuenta sería una Q_PROPERTY más para N cuentas a la
  /// vez, que no es lo que es esto.
  Q_INVOKABLE void consultarFotoPerfil(const QString& host, quint16 puerto, int accountId) {
    consultarFoto(host, puerto, accountId, false);
  }

  /// La llama cada Avatar que muestra esa cuenta: pide su foto si no se tiene, o pregunta si
  /// sigue siendo la misma cuando hace rato que no se comprueba (ver fotoAlDia()). Muchas vistas
  /// a la vez generan una única petición.
  Q_INVOKABLE void pedirFotoSiFalta(int accountId) {
    if (accountId <= 0 || fotoAlDia(fotosCache_, accountId) || fotosPendientes_.contains(accountId)) return;
    fotosPendientes_.insert(accountId);
    consultarFotoPerfil(QString::fromUtf8(net::SERVER_HOST), net::SERVER_PORT, accountId);
  }

  /// @return base64 cacheada de @p accountId, o "" si no se tiene (no se ha
  /// pedido todavía, o la cuenta no tiene foto). Nunca dispara una petición
  /// por sí sola -- quien ya conoce host/puerto (Main.qml) decide cuándo
  /// llamar a consultarFotoPerfil(), Avatar.qml solo lee el resultado.
  Q_INVOKABLE QString fotoBase64Cacheada(int accountId) const {
    return fotosCache_.value(accountId).value("base64").toString();
  }
  /// ¿Ha contestado ya el servidor por esta foto? (aunque sea "no tiene").
  bool tieneFotoPedida(int accountId, bool mesa) const { return (mesa ? fotosMesaCache_ : fotosCache_).contains(accountId); }
  Q_INVOKABLE QString fotoHashCacheada(int accountId) const {
    return fotosCache_.value(accountId).value("hash").toString();
  }

  /// Foto de MESA (2026-10-03, docs/plan-mesa-con-foto.md) -- mismo contrato
  /// que la de avatar, pero en su propia caché (fotosMesaCache_): un mismo
  /// accountId puede tener las dos y no deben pisarse. Las respuestas emiten
  /// fotoPerfilActualizada igual que las de avatar, y ambas suben fotosCambios.
  Q_INVOKABLE void consultarFotoMesa(const QString& host, quint16 puerto, int accountId) {
    consultarFoto(host, puerto, accountId, true);
  }
  Q_INVOKABLE void pedirFotoMesaSiFalta(int accountId) {
    if (accountId <= 0 || fotoAlDia(fotosMesaCache_, accountId) || fotosMesaPendientes_.contains(accountId)) return;
    fotosMesaPendientes_.insert(accountId);
    consultarFotoMesa(QString::fromUtf8(net::SERVER_HOST), net::SERVER_PORT, accountId);
  }
  Q_INVOKABLE QString fotoMesaBase64Cacheada(int accountId) const {
    return fotosMesaCache_.value(accountId).value("base64").toString();
  }
  Q_INVOKABLE QString fotoMesaHashCacheada(int accountId) const {
    return fotosMesaCache_.value(accountId).value("hash").toString();
  }

  /// Sube (o reemplaza) la foto de avatar propia -- ya recortada/
  /// redimensionada/codificada en JPEG por FotoAvatarHelper, aquí solo se
  /// manda. El servidor modera en bloqueante (fail-closed) antes de
  /// aceptar -- ver SUBIR_FOTO_PERFIL en el servidor. Éxito o error llegan
  /// por GAME_EVENT (mismo patrón que equiparObjeto/comprarObjeto).
  Q_INVOKABLE void subirFotoPerfil(const QString& host, quint16 puerto, QString token,
                                    QString imagenBase64) {
    subirFoto(host, puerto, token, imagenBase64, false);
  }

  /// Sube la foto de mesa a un preset (@p slot 1-4) y la deja ACTIVA. El
  /// servidor exige haber comprado tapete_foto; si no, rechaza con
  /// error_tapete_no_comprado.
  Q_INVOKABLE void subirFotoMesa(const QString& host, quint16 puerto, QString token,
                                 QString imagenBase64, int slot) {
    subirFoto(host, puerto, token, imagenBase64, true, slot);
  }

  /// Pide los 4 presets de la cuenta. Respuesta: fotosMesaListadas(activa,
  /// hashes) con 4 entradas (una por hueco, "" si está vacío).
  Q_INVOKABLE void listarFotosMesa(const QString& host, quint16 puerto, QString token) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::LISTAR_FOTOS_MESA, {
            {"token", token.toStdString()},
        }),
        [this](const std::string& payload) {
          if (payload.empty()) return;
          if (net::jsonGetStr(payload, "evento") != "FOTOS_MESA_LISTA") {
            emit fotoMesaSubidaError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
            return;
          }
          QStringList hashes = QString::fromStdString(net::jsonGetStr(payload, "hashes")).split(',');
          while (hashes.size() < 4) hashes << QString();
          emit fotosMesaListadas(net::jsonGetInt(payload, "activa"), hashes);
        });
  }

  /// Hace activo un preset ya subido. Respuesta: fotoMesaActivada(slot) o
  /// fotoMesaSubidaError(mensaje).
  Q_INVOKABLE void activarFotoMesa(const QString& host, quint16 puerto, QString token, int slot) {
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::ACTIVAR_FOTO_MESA, {
            {"token", token.toStdString()},
            {"slot", std::to_string(slot)},
        }),
        [this](const std::string& payload) {
          if (payload.empty()) {
            emit fotoMesaSubidaError(QStringLiteral("error_conexion_timeout"));
            return;
          }
          if (net::jsonGetStr(payload, "evento") == "FOTO_MESA_ACTIVADA") {
            emit fotoMesaActivada(net::jsonGetInt(payload, "activa"));
          } else {
            emit fotoMesaSubidaError(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
          }
        });
  }

  /// Miniatura de un preset de mesa (@p slot 1-4) de @p accountId. Se cachea
  /// por hueco; @p hash es el que anunció listarFotosMesa() y, si no coincide
  /// con el cacheado, se vuelve a pedir. Llega como fotoPerfilActualizada.
  Q_INVOKABLE void pedirMiniaturaMesa(int accountId, int slot, const QString& hash) {
    if (accountId <= 0 || slot < 1 || slot > 4 || hash.isEmpty()) return;
    const QString clave = miniaturaClave(accountId, slot);
    if (miniaturasMesaCache_.value(clave).value("hash").toString() == hash) return;
    if (miniaturasMesaPendientes_.contains(clave)) return;
    miniaturasMesaPendientes_.insert(clave);
    enviarPeticionEfimera(QString::fromUtf8(net::SERVER_HOST), net::SERVER_PORT,
        net::buildMsg(net::MsgType::CONSULTAR_FOTO_PERFIL, {
            {"account_id", std::to_string(accountId)},
            {"tipo", "mesa"},
            {"slot", std::to_string(slot)},
        }),
        [this, clave, accountId](const std::string& payload) {
          miniaturasMesaPendientes_.remove(clave);
          if (payload.empty()) return;
          QVariantMap m;
          m["base64"] = QString::fromStdString(net::jsonGetStr(payload, "imagen_base64"));
          m["hash"] = QString::fromStdString(net::jsonGetStr(payload, "hash"));
          miniaturasMesaCache_.insert(clave, m);
          ++fotosCambios_;
          emit fotoPerfilActualizada(accountId);
        });
  }
  Q_INVOKABLE QString miniaturaMesaBase64(int accountId, int slot) const {
    return miniaturasMesaCache_.value(miniaturaClave(accountId, slot)).value("base64").toString();
  }

  /**
   * @brief Abre la conexión de presencia: la que hace que te vean en línea y por la que llegan
   * mensajes, solicitudes, invitaciones y cambios de los amigos.
   *
   * Basta con llamarla al entrar en la cuenta. Desde ahí se cuida sola hasta cerrar sesión, en
   * los menús, en una mesa y también en una partida local: late cada 20 s y, si se cae o el
   * servidor deja de contestar, vuelve a conectar (vigilarPresencia()). Un corte de red no
   * siempre cierra el socket: sin el latido, se quedaba "conectada" para siempre sin estarlo.
   */
  Q_INVOKABLE void conectarPresencia(const QString& host, quint16 puerto) {
    if (token_.isEmpty()) return;
    presenciaHost_ = host;
    presenciaPuerto_ = puerto;
    if (presenciaConectada_) return;
    presenciaLista_ = false;
    latidoContestado_ = false;
    esperaLatido_.stop();

    if (!presenciaSenalesConectadas_) {
      presenciaSenalesConectadas_ = true;
      connect(&presenciaSocket_, &SocketRed::encrypted, this, [this]() {
        if (!certificadoValido(&presenciaSocket_)) return;
        net::Message msg = net::buildMsg(net::MsgType::PRESENCIA_CONECTAR,
                                         {{"token", token_.toStdString()}});
        uint32_t len = qToBigEndian<uint32_t>(static_cast<uint32_t>(msg.payload.size()));
        presenciaSocket_.write(reinterpret_cast<const char*>(&len), 4);
        presenciaSocket_.write(msg.payload.data(), static_cast<qint64>(msg.payload.size()));
      });
      // Framer PROPIO, más pequeño que el de enviarPeticionEfimera()/socket_
      // a propósito -- no se reutiliza el de socket_ (atado a sus propios
      // miembros y el camino más probado/sensible del cliente, duplicar
      // ~10 líneas es más seguro que arriesgar una regresión ahí). En bucle
      // porque, a diferencia de una petición efímera, aquí pueden llegar
      // varios mensajes seguidos antes de que el bucle de eventos procese
      // el primero.
      connect(&presenciaSocket_, &SocketRed::readyRead, this, [this]() {
        bufferPresencia_ += presenciaSocket_.readAll();
        while (bufferPresencia_.size() >= 4) {
          uint32_t n = qFromBigEndian<uint32_t>(
              reinterpret_cast<const uchar*>(bufferPresencia_.constData()));
          if (bufferPresencia_.size() < static_cast<int>(4 + n)) break;
          std::string payload(bufferPresencia_.constData() + 4, n);
          bufferPresencia_.remove(0, static_cast<int>(4 + n));
          despacharPushPresencia(payload);
        }
      });
      connect(&presenciaSocket_, &SocketRed::disconnected, this,
              [this]() { presenciaCaidaSiCerrada(); });
      connect(&presenciaSocket_, &SocketRed::errorOccurred, this,
              [this]() { presenciaCaidaSiCerrada(); });
      timerPresencia_.setInterval(20000);
      connect(&timerPresencia_, &QTimer::timeout, this, &NetworkClient::vigilarPresencia);
      esperaLatido_.setSingleShot(true);
      esperaLatido_.setInterval(8000);
      connect(&esperaLatido_, &QTimer::timeout, this, [this]() {
        // Un servidor anterior no contesta nunca: ahí no hay nada que deducir del silencio.
        if (latidoContestado_) reconectarPresencia();
      });
    }
    timerPresencia_.start();
    presenciaSocket_.abort();
    presenciaConectada_ = true;  // abort() de una anterior pasa por presenciaCaida()
    bufferPresencia_.clear();  // por si quedaba algo a medio leer de una conexión anterior
    presenciaSocket_.connectToHostEncrypted(host, puerto);
  }

  /// Qué se está haciendo, para que lo vean los amigos: "" (menús), "mesa", "reto" o "bots".
  void setActividadPresencia(const QString& actividad) {
    if (actividad == actividad_) return;
    actividad_ = actividad;
    if (presenciaLista_) latir();
  }

  /// Late, o reconecta si se había caído. La app vuelve del segundo plano por aquí
  /// (ModoJuegoCoordinador): los temporizadores han estado parados y no se sabe qué queda vivo.
  void vigilarPresencia() {
    if (presenciaHost_.isEmpty() || token_.isEmpty()) return;
    if (!presenciaConectada_) {
      conectarPresencia(presenciaHost_, presenciaPuerto_);
    } else if (presenciaLista_) {
      latir();
    } else if (++vueltasSinPresencia_ >= 2) {
      reconectarPresencia();  // lleva más de 20 s intentando entrar
    }
  }

  /// @param canal "sala" (se ve en la sala de espera y también en la
  /// partida — quien esté esperando a sentarse lo recibe igual) o
  /// "partida" (solo llega a los jugadores ya sentados). Ver
  /// NetworkObserver::relayPendingChat()/broadcastASala() en el servidor.
  Q_INVOKABLE void enviarChat(const QString& texto, const QString& canal) {
    enviarMensaje(net::buildMsg(
        net::MsgType::CHAT,
        {{"de", nombre_.toStdString()},
         {"texto", texto.toStdString()},
         {"canal", canal.toStdString()}}));
  }

  Q_INVOKABLE void enviarAccion(const QString& accion, int cantidad) {
    if (reconectando_) return;  // sin conexión de verdad: el servidor no lo recibiría (o llegaría fuera de su momento)
    enviarMensaje(net::buildMsg(net::MsgType::ACTION,
                                {{"accion", accion.toStdString()},
                                 {"cantidad", std::to_string(cantidad)}}));
  }

  /// El host pide arrancar la partida ya, sin esperar a que se llene el
  /// cupo de humanos — el servidor valida que quien lo pide sea de verdad
  /// el host (server/main.cpp, ejecutarSala).
  Q_INVOKABLE void empezarPartida() {
    enviarMensaje(net::buildMsg(net::MsgType::ACTION, {{"accion", "EMPEZAR_PARTIDA"}}));
  }

  /// Pide recomprar (volver con el saldo inicial) tras quedarte sin
  /// fichas — solo tiene efecto si la sala lo permite; se aplica una vez
  /// por mano (ver Partida::iniciarPartida()/onComprobarRecompras).
  Q_INVOKABLE void pedirRecompra() {
    if (reconectando_) return;  // sin conexión de verdad: el servidor no lo recibiría (o llegaría fuera de su momento)
    enviarMensaje(net::buildMsg(net::MsgType::ACTION, {{"accion", "RECOMPRA"}}));
  }

  /// Enseñar la mano por decisión propia (solo si el servidor avisó con puedesMostrar()).
  Q_INVOKABLE void mostrarCartas() {
    if (reconectando_) return;
    enviarMensaje(net::buildMsg(net::MsgType::ACTION, {{"accion", "MOSTRAR_CARTAS"}}));
  }

  Q_INVOKABLE void votar() {
    if (reconectando_) return;  // sin conexión de verdad: el servidor no lo recibiría (o llegaría fuera de su momento)
    enviarMensaje(net::buildMsg(net::MsgType::ACTION, {{"accion", "VOTO"}}));
  }

  Q_INVOKABLE void votarExtension(bool siExtender) {
    if (reconectando_) return;  // sin conexión de verdad: el servidor no lo recibiría (o llegaría fuera de su momento)
    enviarMensaje(net::buildMsg(
        net::MsgType::ACTION,
        {{"accion", siExtender ? "EXTENDER" : "NO_EXTENDER"}}));
  }

  /// Solo lo llama el host, tras ELEGIR_MANOS_EXTRA (todos ya aceptaron
  /// continuar) -- cuántas manos más quiere añadir.
  Q_INVOKABLE void elegirManosExtra(int cantidad) {
    if (reconectando_) return;  // sin conexión de verdad: el servidor no lo recibiría (o llegaría fuera de su momento)
    enviarMensaje(net::buildMsg(
        net::MsgType::ACTION,
        {{"accion", "MANOS_EXTRA"}, {"cantidad", std::to_string(cantidad)}}));
  }

  Q_INVOKABLE void abandonar() {
    desconexionEsperada_ = true;  // el servidor va a cerrar nuestro socket a propósito
    marcarEspectador(false);
    enviarMensaje(net::buildMsg(net::MsgType::ACTION, {{"accion", "LEAVE"}}));
    olvidarSesionEnDisco();
  }

  Q_INVOKABLE void guardarYSalir() {
    desconexionEsperada_ = true;
    enviarMensaje(net::buildMsg(net::MsgType::ACTION, {{"accion", "SAVE_AND_EXIT"}}));
    olvidarSesionEnDisco();
  }

 signals:
  // ── Cuentas de usuario ──────────────────────────────────────────────────
  /// Cuenta creada con éxito -- token_/nombre_ ya están al día
  /// internamente, listos para el próximo conectar()/crearSala()/etc.
  /// @param codigo el de recuperación, para enseñarlo: no se puede volver a pedir.
  void registroOk(int accountId, QString username, QString token, QString codigo);
  void registroError(QString mensaje);
  void loginOk(int accountId, QString username, QString token);
  void loginError(QString mensaje);
  /// Como loginOk(), tras recuperarPassword(). Su fallo llega por loginError().
  void recuperacionOk(int accountId, QString username, QString token, QString codigo);
  void codigoRecuperacionCreado(QString codigo);
  void codigoRecuperacionError(QString mensaje);
  /// La sesión abierta ha dejado de valer: se cambió la contraseña en otro sitio, o la cuenta está
  /// suspendida. @p mensaje dice cuál ("" con un servidor anterior).
  void sesionCerrada(QString mensaje);
  /// accion: "quitar", "bloquear", "desbloquear", "denunciar", "aviso", "borrar" o "admin".
  void convivenciaRespuesta(QString accion, bool ok, QString mensaje, int accountId);
  void bloqueadosActualizados(QVariantList bloqueados);
  void adminDenunciasActualizadas(QVariantList denuncias, QVariantList suspendidas);
  void adminContenidoRecibido(int id, QString foto, QString fotoMesa, QVariantList lineas);
  /// Respuesta a iniciarSesionConToken() con un token caducado/inválido --
  /// limpiar el token guardado en Settings y quedarse en Inicio/Login.
  void sesionInvalida(QString mensaje);
  /// iniciarSesionConToken() sin respuesta (red caída o lenta): el token
  /// puede seguir siendo bueno, así que NO se olvida -- a diferencia de
  /// sesionInvalida(). QML lo reintenta en cuanto vuelve a haber servidor.
  void reautenticacionSinRespuesta();
  void logoutOk();
  void usernameCambiado(QString nuevoUsername);
  void usernameError(QString mensaje);
  void passwordCambiada();
  void passwordError(QString mensaje);

  void conectado();
  void error(QString msg);
  void lobbyActualizado(QString jugadoresCsv, int listos, int esperados, QString host,
                        QString esperadosNombresCsv);
  /// @param canal "sala" o "partida" — ver enviarChat(). Vacío (mensajes
  /// del lobby previo a esta funcionalidad, o de la fase de lobby anterior
  /// al arranque de la partida, que no etiqueta el campo) se trata igual
  /// que "sala" en el cliente.
  void chatRecibido(QString de, QString texto, QString canal);
  /// Se aceptó tu JOIN_GAME a mitad de partida pero todavía no tienes
  /// asiento — llegará PARTIDA_INICIADA cuando de verdad te sienten.
  void enEspera(QString mensaje);
  /// Roster de quién está esperando a sentarse en esta sala ahora mismo
  /// (puede estar vacío si nadie espera).
  void salaEsperandoActualizada(QStringList nombres);
  /**
   * @brief La partida empieza — además de la señal, ahora trae las
   * reglas de la sala (fijas toda la sesión) para la sección "Mesa
   * actual" del cajón de ajustes.
   * @param manos Objetivo de manos de la sesión (0 si no llegó, por
   * compatibilidad con GAME_EVENT/PARTIDA_INICIADA sin estos campos).
   * @param tipoLimite 0=Sin límite, 1=Límite bote, 2=Límite fijo (mismo
   * enum que TipoLimite en GameTypes.hpp).
   * @param host Nombre del jugador host, resuelto por el servidor (ver
   * server/main.cpp) -- QML lo compara contra el nombre propio para fijar
   * "soyHost" en vez de asumirlo localmente (ver el comentario histórico
   * de creadorDeLaSala en Main.qml).
   */
  void partidaIniciada(int manos, int tipoLimite, bool permitirRecompra, bool rellenarConBots,
                       bool preguntarExtension, QString host);
  void estadoMesaActualizado(QString ronda, int bote, QString turno,
                             QString jugadoresStr, int timeoutMs,
                             QString dealer, QString sb, QString bb,
                             bool soloVsBots);
  /// Tapete de mesa del ANFITRIÓN, tal como lo manda GAME_STATE ("" = ninguno).
  /// Señal aparte para no ensanchar estadoMesaActualizado(), que atraviesa
  /// también el modo offline (LocalGameClient la declara igual, sin emitirla:
  /// paridad de API, ver docs/plan-modo-offline.md). "borde": capas de
  /// tapete (2026-09-30) -- segundo valor en la MISMA señal en vez de una
  /// nueva, mismo criterio que otros campos añadidos después (solo_vs_bots).
  void tapeteAnfitrionActualizado(QString tapete, QString borde);
  /// Foto de mesa del anfitrión (2026-10-03): solo el accountId, para que
  /// Main.qml lea fotoMesaBase64Cacheada() tras fotosCambios. 0 = sin dueño.
  void tapeteFotoAnfitrionActualizado(int accountId);
  /**
   * @brief Una línea para el historial de partida.
   * @param tipo Categoría para colorear el punto de la entrada en Main.qml:
   * "separador" (Mano N / FLOP-TURN-RIVER), "sistema" (ciegas, conexión,
   * modo espectador...), "error" (ERROR_JUGADA/ERROR_SISTEMA/eliminado/
   * recompra), "fold", "agresion" (raise/all-in), "accion" (check/call,
   * el resto por defecto) o "showdown" (bote, cartas, ganador).
   * @param jugador Nombre del jugador protagonista de esta línea, si lo
   * hay ("" si no aplica, p. ej. separadores o avisos generales) — Main.qml
   * lo pinta aparte del resto de la línea (dorado si es el propio jugador,
   * otro color si es cualquier otro) para que los nombres destaquen.
   */
  void eventoJuego(QString evento, QString tipo = "accion", QString jugador = "");
  void accionRealizada(QString jugador, QString accion);
  /// Fichas que acaban de irse al bote desde el asiento de @p jugador
  /// (apuestas y ciegas) -- para la animación de la mesa.
  void fichasApostadas(QString jugador, int cantidad);
  /// Alguien se queda sin fichas (evento ALL_IN; "porCiega": lo dejó a cero una ciega).
  void jugadorAllIn(QString jugador, int cantidad, bool porCiega);
  void nuevaMano(int mano, int ciega);
  /// Cartas propias, justo al repartir — antes solo llegaban dentro de
  /// esMiTurno(), así que no se conocían hasta el primer turno propio.
  void misCartasRepartidas(QString c1, QString c2);
  void esMiTurno(int bote, int igualar, int miSaldo, int miApuesta, int timeoutMs, int minSubida,
                 int maxSubida, QString c1, QString c2, QString comboActual,
                 QString comboProbable, QString comboMaxima);
  /// COMBO_UPDATE: el servidor ya lo manda en cada turno (de cualquiera,
  /// no solo el propio) para que la predicción de mano no se quede
  /// congelada hasta que vuelva a tocarte — antes se ignoraba en el
  /// cliente, que solo actualizaba comboActual/etc. dentro de esMiTurno().
  void comboActualizado(QString actual, QString probable, QString maxima);
  void esperandoVoto(QString mensaje);
  /// FASE 1 de la extensión de partida: todos votan si quieren seguir
  /// jugando o no (sin número de manos todavía, eso lo decide el host
  /// solo si la votación sale que sí -- ver elegirManosExtraPedido()).
  void esperandoVotoExtension(QString mensaje);
  /// FASE 2, solo para el HOST: la votación salió que sí, hay que elegir
  /// cuántas manos más añadir (con elegirManosExtra()).
  void elegirManosExtraPedido(QString mensaje);
  /// FASE 2, para el RESTO (no host): aviso de que se está esperando a que
  /// el host termine de elegir, para no dejarlos mirando una pantalla
  /// muda sin saber qué pasa.
  void esperandoEleccionManos(QString mensaje, QString host);
  /// La partida se extendió de verdad -- nuevoObjetivoManos ya incluye las
  /// manos añadidas (no hay que sumarlas a mano en QML).
  void partidaExtendida(int manosExtra, int nuevoObjetivoManos);
  void mesaActualizada(QString mesa);
  /// @param manosDisputadas Total de manos jugadas en la sesión.
  /// @param mejorMano Nombre de la mejor combinación conseguida en toda la
  /// partida (ej. "Escalera de Color"), o "" si nadie llegó a showdown.
  /// @param mejorManoJugador Quién la consiguió, o "" si mejorMano está vacío.
  /// @param eliminacionesCsv "nombre1:mano1;nombre2:mano2;..." -- "mano" es
  /// el número de mano en que ese jugador quedó eliminado, o "X" si
  /// terminó la partida todavía en juego (mismo formato que ya usa
  /// Interfaz::mostrarDetallePartida() en ncurses).
  void finDePartida(QString ganador, int saldo, bool porLimite);
  /// Avisa de que manosDisputadasFinal/mejorManoFinal/mejorManoJugadorFinal/
  /// eliminacionesFinalCsv ya están al día -- se emite justo antes de
  /// finDePartida, así que para cuando ese llega, estas propiedades ya
  /// tienen el valor de la partida que acaba de terminar.
  void estadisticasFinCambiaron();
  void plazoVotoCambiado();
  void abandonaste(QString mensaje);
  /// Ack del servidor a votar() (fin de mano) -- QML cierra el panel de
  /// voto SOLO al recibir esto, no de forma optimista al pulsar el botón.
  void votoConfirmado();
  /// El host efectivo cambió a mitad de partida (ver
  /// NetworkObserver::reasignarHostSiHaceFalta()) -- QML recalcula soyHost.
  void hostCambiado(QString host);
  void saldosActualizados(QString jugadoresStr);
  void partidaGuardada(QString archivo);
  /// Se ha perdido la conexión y se está reintentando; segundosRestantes cuenta hacia 0.
  void reconectando(int segundosRestantes);
  /// Reconexión conseguida — la partida sigue igual, no hace falta volver al Lobby.
  void reconectado();
  /// El servidor acaba de mandar el estado completo tras una reconexión (RESYNC_INICIO):
  /// QML descarta las pantallas transitorias (showdown, voto, turno) y se reconstruye
  /// con lo que llega a continuación.
  void resincronizado();
  /// Se agotó la ventana de reconexión (60s) sin éxito.
  /// @p motivo: lo que contestó el servidor si dijo que no (la partida ya
  /// no existe); vacío si solo se agotaron los 60 s.
  void reconexionFallida(QString motivo);
  /// El servidor rechazó el nombre (hoy solo al cargar una partida guardada).
  void nombreRechazado(QString mensaje);
  /// El nombre efectivo con el que el servidor nos identifica (puede
  /// diferir del que escribimos: llegó vacío o se sanitizó).
  void nombreAsignado(QString nombre);
  /// CREATE_GAME aceptado: id de la sala nueva y código (vacío si es pública).
  void salaCreada(QString salaId, QString codigo);
  /// Cambió esEspectador (ver la Q_PROPERTY).
  void esEspectadorCambio();
  /// JOIN_GAME rechazado (sala inexistente, llena o ya empezada).
  void errorSala(QString mensaje);
  /// Respuesta a refrescarSalas(): "id:nombre:conectados:esperados;..." (puede ser "").
  void salasActualizadas(QString salasCsv);
  /// El servidor se va a reiniciar: segundos hasta que las mesas se guarden (0 = al acabar esta
  /// mano), o -1 si no. Llega con la lista de salas, en la mesa y al rechazar una entrada.
  void cierreServidor(int segundos);
  /// estado = { responde, segundos, desde, mesas: [{ jugadores, mano, manos, nombre }] }. Sin
  /// respuesta (reiniciándose), solo responde = false.
  void adminServidorActualizado(QVariantMap estado);
  /// Respuesta a comprobarConexion(): true si el servidor respondió algo,
  /// false si la conexión falló (host caído, puerto cerrado, sin red...).
  void conexionComprobada(bool conectado);
  /// Respuesta a listarGuardadas(): "archivo:fecha:humanos:bots;..." (puede ser "").
  void guardadasActualizadas(QString guardadasCsv);
  /// Respuesta a consultarRanking(): "accountId:partidasJugadas:partidasGanadas:elo:
  /// tieneMarcoBasico:textura:efecto:decoracionLateral1:decoracionLateral2:
  /// decoracionSuperior:titulo:username;..." (puede ser ""). El loadout
  /// completo se añadió 2026-09-01 para el podio de Ranking (ver memoria
  /// qt_progression_review_2026_09_01) -- username se queda el último a
  /// propósito, por si acaso lleva ':'. @p acabadosCsv: "accountId:
  /// acabadoLateral1:acabadoLateral2:acabadoSuperior;..." -- aparte y no en
  /// rankingCsv para no mover el username (ver CONSULTAR_RANKING en el
  /// servidor); "" con un servidor anterior a la fase 2 del material.
  /// @p temporadaCsv la temporada abierta, en orden ("" con un servidor anterior).
  void rankingActualizado(QString rankingCsv, QString acabadosCsv, QString temporadaCsv);
  /// Avisa de que la propiedad estadisticasCuenta ya está al día --
  /// respuesta a consultarEstadisticas() (las propias). Ver el comentario
  /// largo junto a consultarEstadisticas() para el porqué de un
  /// QVariantMap en vez de parámetros sueltos.
  void estadisticasCuentaCambiaron();
  /// Respuesta a exportarEstadisticas() -- ver la Fase 1 del sistema de
  /// progresión. "archivo" es solo el nombre (vive en data/ del servidor,
  /// no viaja por el protocolo).
  void estadisticasExportadas(QString archivo);
  void estadisticasExportadasError(QString mensaje);
  /// Respuesta a consultarLogros() -- ya parseado (parsearFilasChat(), ver
  /// LOGROS_LISTA en Protocol.hpp), un QVariantMap por logro con
  /// codigo/rareza/xpRecompensa/desbloqueado/desbloqueadoEn/nombre/descripcion.
  /// "desbloqueado" llega como int (0/1), no bool -- mismo motivo que
  /// ultimoEsMio en el chat, coerce con !! en QML si hace falta.
  void logrosActualizados(QVariantList logros);
  /// Respuesta a reclamarLogro(): éxito (la recompensa ya está concedida) o error.
  void logroReclamado(QString codigo);
  void logroReclamarError(QString mensaje);
  /// Push por presencia: un amigo entra, sale o cambia lo que está haciendo (ver listarAmigos()).
  void amigoEstadoCambio(int accountId, QString estado);
  /// Push por presencia: un amigo (o esta cuenta, desde otro dispositivo) ha cambiado de foto,
  /// nombre o aspecto, o acaba de aceptar tu solicitud. Las fotos ya se están pidiendo.
  void perfilCambiado(int accountId);
  /// La conexión de presencia acaba de abrirse, por primera vez o tras un corte.
  void presenciaAbierta();
  /// Push por presencia: alguien te ha enviado una solicitud de amistad.
  void solicitudAmistadRecibida(int fromAccountId, QString fromUsername);

  // Fase 5 del sistema de progresión -- ver consultarTienda()/
  // comprarObjeto()/equiparObjeto()/consultarLoadout().
  void tiendaActualizada(QVariantList tienda);
  void objetoComprado(QString codigo);
  void objetoCompraError(QString mensaje);
  void objetoEquipado(QString slot, QString codigo);
  void objetoEquiparError(QString mensaje);
  /// Avisa de que la propiedad loadoutMarco ya está al día -- mismo
  /// criterio que estadisticasCuentaCambiaron().
  void loadoutMarcoCambiaron();
  void temporadaCambio();
  void retoTemporadaReclamado(QString codigo, int treboles);
  void retoTemporadaError(QString codigo, QString mensaje);
  void adminTemporadaRespuesta(bool ok, QString mensaje);
  /// Respuesta a reclamarRecompensaReto() -- éxito, con los Tréboles
  /// concedidos (los fija el servidor, nunca el cliente).
  void retoReclamado(QString codigoReto, int treboles);
  void retoReclamarError(QString mensaje);
  /// Retos > Diario y Racha (docs/plan-retos-diario-racha.md, 2026-09-22).
  void retoDiarioReclamado(QString codigoReto, int treboles);
  void retoDiarioReclamarError(QString mensaje);
  void rachaReclamada(int treboles, int dia);
  void rachaReclamarError(QString mensaje);
  /// Respuesta a adminConcederItem() -- herramienta de pruebas/admin
  /// (2026-09-01, ver memoria qt_progression_review_2026_09_01).
  void adminConcederOk(QString mensaje);
  void adminConcederError(QString mensaje);
  /// @param resultado el código, o la clave del error si no @p ok.
  void adminCodigoRespuesta(bool ok, QString username, QString resultado);
  /// Respuesta a adminFabricarCuentasPrueba() -- misma herramienta.
  void adminFabricarOk(QString mensaje);
  void adminFabricarError(QString mensaje);
  /// Respuesta a adminBorrarCuentasPrueba() -- misma herramienta,
  /// 2026-09-16.
  void adminBorrarPruebaOk(QString mensaje);
  void adminBorrarPruebaError(QString mensaje);
  /// Respuesta a renombrarGuardada() — mensaje vacío si fue bien.
  void guardadaRenombrada(QString mensaje);
  /// Respuesta a borrarGuardada() — mensaje vacío si fue bien.
  void guardadaBorrada(QString mensaje);
  /// Te quedaste sin fichas; indica si la sala permite pedir recompra.
  void avisoRecompra(bool puedeRecomprar);
  /// Empieza el showdown — cartasCsv son las comunitarias finales
  /// ("AS,KH,..."). Dispara la pantalla dedicada en Main.qml.
  void showdownIniciado(QString cartasCsv);
  /// Se empieza a resolver un bote (0 = principal, 1+ = side pots) — antes
  /// de saber quién gana. "jugadoresCsv": nombres de quienes compiten por
  /// ESTE bote en concreto, separados por comas — para mostrar de forma
  /// transparente quién puede ganarlo, no solo el monto.
  void boteEvaluado(int numBote, int cantidad, QString jugadoresCsv);
  /// Quiénes enseñan por obligación y en qué orden (nombres separados por comas): la mesa los
  /// prepara a todos a la vez (avatar pequeño, cartas grandes) y luego los revela de uno en uno.
  void ordenShowdown(QString jugadoresCsv);
  /// Dealer y ciegas de la mano que empieza (antes de las ciegas): los marcadores viajan a su asiento.
  void botonesAsignados(QString dealer, QString sb, QString bb);
  /// Cuánto puso cada uno en un bote ("Ana:200,Bot3:200"), justo antes de resolverlo.
  void detalleBote(int numBote, QString aportesCsv);
  /// Se han quedado sin fichas (nombres separados por comas).
  void jugadoresEliminados(QString jugadoresCsv);
  /// Al acabar la mano: puedes enseñar tu mano si quieres (te retiraste, o ganaste sin showdown).
  void puedesMostrar();
  /// Una mano se revela en la mesa. "temprana": runout (sin combinación aún); si no, showdown
  /// (con la combinación y "mejoresCsv": las 5 cartas de la mejor mano, para resaltarlas).
  void manoRevelada(QString jugador, QString cartasCsv, QString combo, QString mejoresCsv,
                    bool temprana);
  /// Un jugador enseña su mano en el showdown (cartasCsv: "AS,KH").
  void cartasMostradas(QString jugador, QString cartasCsv, QString combo);
  /// Un jugador se lleva un bote (principal o side pot) en el showdown.
  void boteGanado(QString jugador, int premio, int numBote, QString combo);
  /// Todos se retiraron menos uno — se lleva el bote sin mostrar cartas
  /// (no hay MUESTRA_CARTAS). Main.qml reutiliza el overlay de showdown
  /// para este caso también, con una única tarjeta sin cartas.
  void ganadorSinShowdown(QString jugador, int bote);

  // ── Social ──────────────────────────────────────────────────────────────
  void jugadoresBusquedaActualizados(QVariantList jugadores);
  void amigosActualizados(QVariantList amigos);
  void solicitudesActualizadas(QVariantList solicitudes);
  void jugadoresRecientesActualizados(QVariantList recientes);
  void solicitudAmistadEnviada();
  void solicitudAmistadError(QString mensaje);
  void solicitudRespondida();
  void solicitudRespondidaError(QString mensaje);

  // ── Cerrar Social v1: chat directo, invitar a sala, perfil ────────────────
  /// Respuesta a enviarMensajeDirecto().
  void mensajeDirectoEnviado();
  void mensajeDirectoError(QString mensaje);
  /// Respuesta a listarConversacion() -- filas {id,fromAccountId,creadoEn,leido,texto}.
  void conversacionActualizada(QVariantList mensajes);
  /// Respuesta a listarResumenChats() -- filas
  /// {accountId,ultimoEsMio,noLeidos,ultimoEn,username,ultimoTexto}.
  void resumenChatsActualizado(QVariantList chats);
  /// PUSH por el socket de presencia: llegó un mensaje directo mientras
  /// estábamos en menús (ver el framer de presenciaSocket_ más abajo).
  void mensajeDirectoRecibido(int fromAccountId, QString fromUsername, QString texto,
                              int creadoEn, int mensajeId);
  /// Respuesta a invitarASala().
  void invitacionEnviada();
  void invitacionError(QString mensaje);
  /// PUSH por el socket de presencia: un amigo te invitó a su sala.
  void invitacionSalaRecibida(int fromAccountId, QString fromUsername, QString salaId,
                              QString codigo, QString nombreSala);
  /// Respuesta a consultarPerfilJugador() -- ver Q_PROPERTY perfilJugador.
  void perfilJugadorCambiaron();
  /// Respuesta a consultarFotoPerfil() -- @p accountId ya está en
  /// fotosCache_, leer con fotoBase64Cacheada()/fotoHashCacheada().
  void fotoPerfilActualizada(int accountId);
  /// Respuesta a subirFotoPerfil(): éxito (hash nuevo) o rechazo (clave de
  /// error del servidor -- fail-closed, incluye fallos de moderación).
  void fotoPerfilSubida(QString hash);
  void fotoPerfilSubidaError(QString mensaje);
  /// Respuesta a subirFotoMesa() -- mismo contrato que las de avatar.
  void fotoMesaSubida(QString hash);
  void fotoMesaSubidaError(QString mensaje);
  /// Respuesta a listarFotosMesa(): hueco activo (0 = ninguno) y los 4 hashes.
  void fotosMesaListadas(int activa, QStringList hashes);
  /// Respuesta a activarFotoMesa(): el hueco que ya es el activo.
  void fotoMesaActivada(int slot);
  /// Respuesta a sincronizarXpOffline(). "acreditado" puede ser MENOR que
  /// "reclamado" (topes del servidor); "mensaje" explica el recorte si lo
  /// hubo, y va vacío si se acreditó todo.
  void xpOfflineSincronizado(int acreditado, int reclamado, QString mensaje);
  /// Respuesta a sincronizarProgresoOffline(). "logrosDesbloqueados" solo
  /// trae los códigos que de verdad se desbloquearon AHORA (un código ya
  /// desbloqueado antes, o inválido, no aparece). "boteSinShowdownAcreditado"
  /// puede ser MENOR que lo reclamado, mismo motivo que el XP.
  void progresoOfflineSincronizado(bool marcoBasicoOtorgado, QStringList logrosDesbloqueados,
                                   int boteSinShowdownAcreditado, QString mensaje);

 private:
  /**
   * @brief Parsea una lista en el formato plano delimitado del protocolo
   * ("campo1:campo2:...;campo1:campo2:...;...", el último campo de cada
   * fila absorbe cualquier ':' que le quede -- mismo criterio que el resto
   * del protocolo con texto libre, ver Protocol.hpp) a un QVariantList de
   * QVariantMap, UNA sola vez en C++ -- evita repetir el mismo split
   * frágil en las dos ramas QML. Detección numérica igual que
   * buildMsg()/jsonGetInt() del lado servidor: un campo compuesto solo de
   * dígitos se guarda como int, cualquier otra cosa como QString.
   */
  static QVariantList parsearFilasSocial(const std::string& csv, const QStringList& campos) {
    QVariantList filas;
    if (csv.empty()) return filas;
    const QStringList filasStr = QString::fromStdString(csv).split(';', Qt::SkipEmptyParts);
    for (const QString& filaStr : filasStr) {
      QVariantMap fila;
      int inicio = 0;
      for (int i = 0; i < campos.size(); ++i) {
        int fin = (i == campos.size() - 1) ? filaStr.size() : filaStr.indexOf(':', inicio);
        if (fin < 0) fin = filaStr.size();
        QString valor = filaStr.mid(inicio, fin - inicio);
        bool esNumero = false;
        int numero = valor.toInt(&esNumero);
        fila[campos[i]] = esNumero ? QVariant(numero) : QVariant(valor);
        inicio = fin + 1;
      }
      filas.push_back(fila);
    }
    return filas;
  }

  /**
   * @brief Mismo propósito que parsearFilasSocial() pero para
   * CONVERSACION_LISTA/RESUMEN_CHATS_LISTA (texto LIBRE de chat) y, desde
   * la Fase 4 del sistema de progresión, LOGROS_LISTA (nombre/descripcion
   * de cada logro) -- separadores de control '\x1F' (campo) / '\x1E'
   * (fila) en vez de ':'/';' , porque un mensaje real puede contener
   * cualquiera de esos dos caracteres (ver el comentario de esos MsgType
   * en Protocol.hpp; los de logros son texto fijo de la app, no entrada
   * de usuario, pero se reutiliza el mismo framing por si algún día no lo
   * son). Sin el truco de "el último campo absorbe el resto": no hace
   * falta, '\x1F' nunca aparece en texto normal, un split exacto ya
   * basta. Los campos de texto libre ("texto"/"ultimoTexto"/"username"/
   * "nombre"/"descripcion"/"rareza"/"codigo") NUNCA se auto-detectan como
   * número (a diferencia de parsearFilasSocial()) -- un mensaje o código
   * que sea solo dígitos debe seguir siendo una QString, no un int.
   */
  static QVariantList parsearFilasChat(const std::string& csv, const QStringList& campos) {
    QVariantList filas;
    if (csv.empty()) return filas;
    const QString sepCampo(QChar(0x1F));
    const QString sepFila(QChar(0x1E));
    const QStringList filasStr = QString::fromStdString(csv).split(sepFila, Qt::SkipEmptyParts);
    for (const QString& filaStr : filasStr) {
      const QStringList valores = filaStr.split(sepCampo);
      QVariantMap fila;
      for (int i = 0; i < campos.size() && i < valores.size(); ++i) {
        const QString& nombreCampo = campos[i];
        const QString& valor = valores[i];
        if (nombreCampo == QLatin1String("texto") || nombreCampo == QLatin1String("ultimoTexto") ||
            nombreCampo == QLatin1String("username") || nombreCampo == QLatin1String("nombre") ||
            nombreCampo == QLatin1String("descripcion") || nombreCampo == QLatin1String("rareza") ||
            nombreCampo == QLatin1String("codigo")) {
          fila[nombreCampo] = valor;
          continue;
        }
        bool esNumero = false;
        int numero = valor.toInt(&esNumero);
        fila[nombreCampo] = esNumero ? QVariant(numero) : QVariant(valor);
      }
      filas.push_back(fila);
    }
    return filas;
  }

  /// Emite cierreServidor() con lo que diga @p campo. true si se está cerrando. Un servidor
  /// anterior no lo manda: no se está cerrando. Sin respuesta no se sabe, y no se dice nada.
  bool avisarCierre(const std::string& payload, const std::string& campo) {
    if (payload.empty()) return false;
    const QString valor = QString::fromStdString(net::jsonGetStr(payload, campo));
    const int segundos = valor.isEmpty() ? -1 : valor.toInt();
    emit cierreServidor(segundos);
    return segundos >= 0;
  }

  void pedirConvivencia(const QString& host, quint16 puerto, const QString& accion, net::MsgType tipo,
                        const QString& token, int accountId, net::JsonFields datos = {}) {
    datos.emplace_back("token", token.toStdString());
    if (accountId != 0) datos.emplace_back("account_id", std::to_string(accountId));
    enviarPeticionEfimera(host, puerto, net::buildMsg(tipo, datos),
        [this, accion, accountId](const std::string& payload, FalloEfimero fallo) {
          const bool ok = net::jsonGetStr(payload, "evento") == "CONVIVENCIA_OK";
          if (ok && accion == "borrar") {
            olvidarSesion();
            emit logoutOk();
          }
          emit convivenciaRespuesta(accion, ok,
                                    fallo != FalloEfimero::Ninguno ? claveDeFallo(fallo)
                                                                   : QString::fromStdString(net::jsonGetStr(payload, "mensaje")),
                                    accountId);
        }, kTimeoutCuentaMs);
  }

  /// Despacha un mensaje llegado por presenciaSocket_. Lo que no conoce, se ignora.
  void despacharPushPresencia(const std::string& payload) {
    net::MsgType tipo = net::strToMsgType(net::jsonGetStr(payload, "type"));
    if (tipo == net::MsgType::MENSAJE_DIRECTO_ENTRANTE) {
      emit mensajeDirectoRecibido(
          net::jsonGetInt(payload, "from_account_id"),
          QString::fromStdString(net::jsonGetStr(payload, "from_username")),
          QString::fromStdString(net::jsonGetStr(payload, "texto")),
          net::jsonGetInt(payload, "creado_en"),
          net::jsonGetInt(payload, "mensaje_id"));
    } else if (tipo == net::MsgType::SOLICITUD_AMISTAD_ENTRANTE) {
      emit solicitudAmistadRecibida(
          net::jsonGetInt(payload, "from_account_id"),
          QString::fromStdString(net::jsonGetStr(payload, "from_username")));
    } else if (tipo == net::MsgType::INVITACION_SALA_ENTRANTE) {
      emit invitacionSalaRecibida(
          net::jsonGetInt(payload, "from_account_id"),
          QString::fromStdString(net::jsonGetStr(payload, "from_username")),
          QString::fromStdString(net::jsonGetStr(payload, "sala_id")),
          QString::fromStdString(net::jsonGetStr(payload, "codigo")),
          QString::fromStdString(net::jsonGetStr(payload, "nombre_sala")));
    } else {
      const std::string evento = net::jsonGetStr(payload, "evento");
      if (evento == "LATIDO") {
        latidoContestado_ = true;
        esperaLatido_.stop();
      } else if (evento == "AMIGO_ESTADO") {
        const int accountId = net::jsonGetInt(payload, "account_id");
        const QString estado = QString::fromStdString(net::jsonGetStr(payload, "estado"));
        avisosPresencia_.insert(accountId, {++ordenPresencia_, estado});
        emit amigoEstadoCambio(accountId, estado);
      } else if (evento == "PERFIL_CAMBIADO") {
        const int accountId = net::jsonGetInt(payload, "account_id");
        for (const bool mesa : {false, true}) {
          if ((mesa ? fotosMesaCache_ : fotosCache_).contains(accountId))
            consultarFoto(presenciaHost_, presenciaPuerto_, accountId, mesa);
        }
        emit perfilCambiado(accountId);
      } else if (evento == "PRESENCIA_OK") {
        presenciaLista_ = true;
        vueltasSinPresencia_ = 0;
        latir();
        // Mientras no había conexión pudieron cambiar cosas sin aviso.
        emit presenciaAbierta();
      } else if (evento == "PRESENCIA_ERROR") {
        emit sesionCerrada(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
      }
    }
  }

  void latir() {
    const net::Message msg = net::buildMsg(net::MsgType::GAME_EVENT, {
        {"evento", "LATIDO"}, {"actividad", actividad_.toStdString()}});
    const uint32_t len = qToBigEndian<uint32_t>(static_cast<uint32_t>(msg.payload.size()));
    presenciaSocket_.write(reinterpret_cast<const char*>(&len), 4);
    presenciaSocket_.write(msg.payload.data(), static_cast<qint64>(msg.payload.size()));
    if (!esperaLatido_.isActive()) esperaLatido_.start();
  }

  void presenciaCaida() {
    presenciaConectada_ = false;
    presenciaLista_ = false;
    bufferPresencia_.clear();
    esperaLatido_.stop();
  }

  /// En la web, el aviso de que se cerró la anterior llega cuando ya se está abriendo la nueva.
  void presenciaCaidaSiCerrada() {
    if (presenciaSocket_.state() == QAbstractSocket::UnconnectedState) presenciaCaida();
  }

  void reconectarPresencia() {
    presenciaSocket_.abort();
    presenciaCaida();
    vueltasSinPresencia_ = 0;
    conectarPresencia(presenciaHost_, presenciaPuerto_);
  }

  void enviarMensaje(const net::Message& msg) {
    uint32_t len =
        qToBigEndian<uint32_t>(static_cast<uint32_t>(msg.payload.size()));
    socket_.write(reinterpret_cast<const char*>(&len), 4);
    socket_.write(msg.payload.data(), static_cast<qint64>(msg.payload.size()));
  }

  /**
   * @brief *Pinning* de certificado -- verificación MANUAL desde
   * encrypted(), no vía sslErrors()/ignoreSslErrors().
   *
   * Versión anterior (hasta 2026-09-16): se conectaba sslErrors() de cada
   * socket y solo se llamaba a ignoreSslErrors() si el ÚNICO error era
   * "certificado autofirmado" y la clave pública coincidía con el pin.
   * Funcionaba con el backend OpenSSL (Linux/Android) pero NUNCA con
   * Schannel (Windows, backend TLS nativo desde main.cpp) -- bug real:
   * el cliente de Windows dejó de poder conectarse al servidor desde que
   * se introdujo TLS, incluso ya con el backend Schannel activo de
   * verdad. Causa: Schannel valida la cadena de confianza a nivel del
   * propio sistema operativo, y esa comprobación puede abortar el
   * *handshake* ANTES de que sslErrors()/ignoreSslErrors() tengan ocasión
   * de intervenir -- ese mecanismo depende de cómo cada backend reporte
   * sus errores, y no es igual de fiable en los tres.
   *
   * Solución backend-agnóstica: cada socket se configura con
   * QSslSocket::VerifyNone (ver el constructor y enviarPeticionEfimera())
   * -- así ningún backend aborta el *handshake* por el certificado, sea
   * cual sea el motivo. La comprobación de verdad pasa DESPUÉS, aquí, una
   * vez que encrypted() confirma que el *handshake* ya terminó: si la
   * clave pública del certificado recibido no coincide EXACTAMENTE
   * (SHA-256) con net::SERVER_CERT_PIN_SHA256 (ver ServerConfig.hpp),
   * esta función aborta el socket ella misma -- ya no depende de que Qt
   * decida abortar solo. Sigue siendo *pinning* real, no un "aceptar
   * cualquier certificado": VerifyNone solo apaga la comprobación
   * AUTOMÁTICA de Qt, no la sustituye por ninguna, así que sin este
   * chequeo manual cualquier certificado colaría.
   *
   * @return true si el certificado coincide con el pin y la conexión
   *   puede seguir usándose; false si NO coincide -- @p sock YA ha sido
   *   abortado por esta función, el llamador no debe seguir usándolo.
   */
  static bool certificadoValido(SocketRed* sock) {
#if defined(Q_OS_WASM)
    // Web: el navegador ya verificó el certificado de la pasarela contra su
    // CA antes de abrir el WebSocket (wss://). No hay pin que comprobar aquí.
    Q_UNUSED(sock);
    return true;
#else
    QByteArray huella = QCryptographicHash::hash(
        sock->peerCertificate().publicKey().toDer(), QCryptographicHash::Sha256).toHex();
    if (huella == QByteArray(net::SERVER_CERT_PIN_SHA256)) return true;
    sock->abort();
    return false;
#endif
  }

  /**
   * @brief Socket efímero: manda @p msgSaliente, espera UNA respuesta y
   * cierra — mismo patrón que ya usaba refrescarSalas() a mano, extraído
   * aquí porque ahora lo reutilizan cuatro operaciones distintas (listar/
   * renombrar/borrar partidas guardadas, además de listar salas). NO usa
   * socket_/la conexión persistente: son consultas puntuales de antes de
   * unirse a nada, y el servidor cierra el fd tras responder.
   * @param alRecibir Recibe el payload JSON completo ("" si falló la
   * conexión); construye el signal Qt correspondiente.
   */
  /// Versión de siempre: al que llama solo le importa el payload. Delega en
  /// la de abajo descartando el motivo del fallo. Las dos conviven a propósito
  /// -- migrar los ~45 sitios que no distinguen nada sería ruido.
  void enviarPeticionEfimera(const QString& host, quint16 puerto,
                             const net::Message& msgSaliente,
                             std::function<void(const std::string&)> alRecibir,
                             int timeoutMs = 4000) {
    enviarPeticionEfimera(host, puerto, msgSaliente,
        [alRecibir](const std::string& payload, FalloEfimero) { alRecibir(payload); },
        timeoutMs);
  }

  /// ¿Se puede enseñar esta foto sin preguntar? Las de los amigos avisan cuando cambian
  /// (PERFIL_CAMBIADO); las del resto (ranking, buscador) se vuelven a comprobar pasado un rato.
  /// Las sembradas de la sesión anterior (sembrarFoto()) no llevan "vista": siempre se piden.
  static bool fotoAlDia(const QHash<int, QVariantMap>& cache, int accountId) {
    constexpr qint64 kValidezMs = 2 * 60 * 1000;
    return QDateTime::currentMSecsSinceEpoch() - cache.value(accountId).value("vista").toLongLong() < kValidezMs;
  }

  /// Ejecuta @p tarea ya, o en cuanto acabe la animación en curso (setEscenaOcupada()) y de
  /// una en una: procesar una respuesta (rehacer la tienda, la vitrina...) ocupa el hilo que
  /// mueve la interfaz, y a mitad de una animación es un tirón.
  void entregar(std::function<void()> tarea) {
    if (!escenaOcupada_ && pendientes_.isEmpty()) { tarea(); return; }
    pendientes_.append(std::move(tarea));
    if (!escenaOcupada_) timerPendientes_.start();
  }

  /// Consulta de solo lectura que se repite si no hay respuesta (al segundo, a los 3 y a
  /// los 8). Al entrar se piden muchas cosas a la vez y basta con que una se pierda para
  /// jugar sin tu mesa o sin tu marco. Sin @p sigueValiendo se rinde ahí y @p alRecibir
  /// recibe ""; con él insiste cada 15 s mientras diga que sí.
  void consultarConReintentos(const QString& host, quint16 puerto, const net::Message& msgSaliente,
                              std::function<void(const std::string&)> alRecibir,
                              std::function<bool()> sigueValiendo = {}, int intento = 0) {
    static constexpr int kEsperasMs[] = {1000, 3000, 8000, 15000};
    enviarPeticionEfimera(host, puerto, msgSaliente,
        [this, host, puerto, msgSaliente, alRecibir, sigueValiendo, intento](const std::string& payload) {
          if (!payload.empty() || (intento >= 3 && !sigueValiendo)) { alRecibir(payload); return; }
          QTimer::singleShot(kEsperasMs[std::min(intento, 3)], this,
              [this, host, puerto, msgSaliente, alRecibir, sigueValiendo, intento]() {
                if (sigueValiendo && !sigueValiendo()) return;
                consultarConReintentos(host, puerto, msgSaliente, alRecibir, sigueValiendo, intento + 1);
              });
        },
        intento == 0 ? 4000 : kTimeoutCuentaMs);
  }

  /// Lo mismo para los datos de la cuenta de @p token, hasta que lleguen: un corte largo
  /// también se recupera solo. Sin respuesta NO llama a @p alRecibir: se conserva lo que
  /// había, en vez de darlo por vacío (que además borraba la copia para jugar sin conexión).
  /// Deja de insistir si se cierra la sesión o si se vuelve a pedir lo mismo.
  void consultarCuenta(const QString& host, quint16 puerto, const QString& token,
                       const net::Message& msgSaliente,
                       std::function<void(const std::string&)> alRecibir) {
    const int tipo = static_cast<int>(msgSaliente.tipo);
    const int turno = ++ultimaConsultaCuenta_[tipo];
    consultarConReintentos(host, puerto, msgSaliente,
        [alRecibir](const std::string& payload) { if (!payload.empty()) alRecibir(payload); },
        [this, token, tipo, turno]() { return token == token_ && ultimaConsultaCuenta_.value(tipo) == turno; });
  }

  void enviarPeticionEfimera(const QString& host, quint16 puerto,
                             const net::Message& msgSaliente,
                             std::function<void(const std::string&, FalloEfimero)> alRecibir,
                             int timeoutMs = 4000) {
    auto* sock = new SocketRed(this);
    // Ver el comentario grande de certificadoValido() -- VerifyNone antes
    // de conectar, en vez de sslErrors()/ignoreSslErrors(), backend-agnóstico.
    sock->setPeerVerifyMode(SocketRed::VerifyNone);
    auto buffer = std::make_shared<QByteArray>();
    // Evita que alRecibir() se dispare dos veces (p. ej. el timeout de
    // abajo Y un errorOccurred casi simultáneo al hacer sock->abort()).
    auto respondido = std::make_shared<bool>(false);
    // encrypted(), no connected(): connected() solo confirma el TCP
    // crudo -- mandar el mensaje ahí sería mandarlo antes de que el
    // *handshake* TLS termine.
    connect(sock, &SocketRed::encrypted, sock, [sock, msgSaliente]() {
      if (!certificadoValido(sock)) return;
      uint32_t len = qToBigEndian<uint32_t>(static_cast<uint32_t>(msgSaliente.payload.size()));
      sock->write(reinterpret_cast<const char*>(&len), 4);
      sock->write(msgSaliente.payload.data(), static_cast<qint64>(msgSaliente.payload.size()));
    });
    connect(sock, &SocketRed::readyRead, sock, [this, sock, buffer, alRecibir, respondido]() {
      *buffer += sock->readAll();
      if (buffer->size() < 4) return;
      uint32_t n = qFromBigEndian<uint32_t>(
          reinterpret_cast<const uchar*>(buffer->constData()));
      if (buffer->size() < static_cast<int>(4 + n)) return;
      std::string payload(buffer->constData() + 4, n);
      if (!*respondido) {
        *respondido = true;
        entregar([alRecibir, payload]() { alRecibir(payload, FalloEfimero::Ninguno); });
      }
      sock->disconnectFromHost();
    });
    connect(sock, &SocketRed::errorOccurred, sock, [sock, alRecibir, respondido]() {
      // Fallo silencioso: quien llama decide qué mostrar. El payload vacío se
      // mantiene por compatibilidad con la versión de un solo parámetro, y el
      // motivo dice que fue la RED, no un plazo agotado.
      if (!*respondido) { *respondido = true; alRecibir("", FalloEfimero::ErrorDeRed); }
      sock->deleteLater();
    });
    connect(sock, &SocketRed::disconnected, sock, &QObject::deleteLater);
    // Timeout explícito -- sin esto, connectToHost() contra una IP
    // inalcanzable de verdad (p. ej. la IP de Tailscale tras apagar la
    // VPN, sin RST ni ICMP de vuelta) se queda colgado lo que tarde el
    // SO en agotar sus reintentos de SYN -- en Linux, con los valores por
    // defecto, más de un minuto. El indicador de conexión de Inicio
    // sondea cada 12s sin cancelar el intento anterior, así que sin este
    // timeout se quedaba pegado en "conectado" mucho más de lo esperable
    // tras cortar la VPN (bug real reportado: quitar la VPN no hacía
    // volver el indicador a "sin conexión").
    // (4 s por defecto; las peticiones de cuenta piden más, ver
    // kTimeoutCuentaMs.)
    QTimer::singleShot(timeoutMs, sock, [sock, alRecibir, respondido]() {
      if (*respondido) return;
      *respondido = true;
      alRecibir("", FalloEfimero::SinRespuesta);
      sock->abort();
    });
    sock->connectToHostEncrypted(host, puerto);
  }

  /// Da la reconexión por perdida: para los reintentos, olvida la sala
  /// guardada y avisa a QML. @p motivo: lo que contestó el servidor si dijo
  /// que no (la partida ya no existe); vacío si solo se agotó el minuto.
  void rendirseReconexion(const QString& motivo) {
    timerReintento_.stop();
    reconectando_ = false;
    esperandoConfirmacionTrasReconectar_ = false;
    // Si esto venía de un arranque en frío (intentarRecuperarSesion()), la
    // sala guardada ya no sirve para nada: olvidarla evita reintentar la
    // misma sala muerta la próxima vez que se abra la app.
    olvidarSesionEnDisco();
    emit reconexionFallida(motivo);
  }

  /**
   * @brief Detecta una conexión "viva" que en realidad está muerta.
   *
   * Un móvil que cambia de red o sale de segundo plano deja el socket
   * abierto y mudo: el cliente no recibe ningún error y sigue "en partida"
   * sin que llegue nada -- justo lo que se vio como "la partida estuvo muerta
   * dos manos". El servidor manda un LATIDO cada 4 s durante la partida; si
   * pasan más de 20 s sin NINGÚN mensaje (y este servidor sí manda latidos),
   * se da la conexión por perdida y se entra en la reconexión normal -- que ahora
   * el servidor acepta aunque aún no se hubiera enterado de la caída.
   */
  void vigilarConexion() {
    // Si el propio bucle de eventos estuvo parado (el hilo de la interfaz bloqueado por el audio, un
    // tirón, el móvil suspendido...), el silencio que se mide es NUESTRO, no de la red: los mensajes
    // llegaron pero aún no se han procesado. Este temporizador es de 5 s, así que si llega con mucho
    // más retraso hubo un parón: se da otra ventana completa antes de dudar de la conexión (una
    // conexión de verdad muerta se detecta igualmente 20 s después).
    if (ultimaVigilancia_.isValid() && ultimaVigilancia_.elapsed() > 9000 && ultimaActividad_.isValid())
      ultimaActividad_.restart();
    ultimaVigilancia_.restart();
    if (!enPartida_ || reconectando_ || desconexionEsperada_ || !latidoVisto_) return;
    if (socket_.state() != QAbstractSocket::ConnectedState) return;
    if (!ultimaActividad_.isValid() || ultimaActividad_.elapsed() < 20000) return;
    socket_.abort();
    if (conectadoAlgunaVez_) iniciarReconexion();
  }

  /// Arranca (o reinicia) la ventana de reintentos de 60s tras perder la conexión.
  void iniciarReconexion() {
    reconectando_ = true;
    relojReconexion_.start();
    segundosReconexionRestantes_ = 60;
    emit reconectando(segundosReconexionRestantes_);
    timerReintento_.start();
  }

  /// Segundos reales restantes de la ventana de 60s, medidos contra
  /// relojReconexion_ (reloj de pared) en vez de contar "ticks" del
  /// QTimer de 2s — ver el porqué en intentarReconexionAhora().
  int segundosRealesRestantes() const {
    return std::max(0, 60 - static_cast<int>(relojReconexion_.elapsed() / 1000));
  }

 public:
  /**
   * @brief Un intento de reconexión, ahora mismo — comparte lógica entre
   * el QTimer de 2s y la llamada explícita al volver de segundo plano
   * (ver aplicarPantallaInmersiva()/applicationStateChanged en
   * main-mobile.cpp).
   *
   * Antes, la ventana de 60s se llevaba restando "2" a un contador cada
   * vez que el QTimer disparaba — asumiendo que cada disparo representa
   * siempre 2 segundos reales. En Android, un móvil suspendido (pantalla
   * apagada) puede congelar el bucle de eventos de la app entero durante
   * la suspensión: ningún QTimer dispara mientras tanto. Al volver, el
   * temporizador se reanuda con normalidad, pero como el contador nunca
   * avanzó durante la suspensión, la ventana de 60s "efectivos" podía
   * alargarse muchísimo más allá de 60 segundos reales — el bucle de
   * "reconectando" que se ve en el móvil, disparando cada 2s sin llegar
   * nunca a agotarse. El reemplazo mide contra relojReconexion_ (reloj de
   * pared real, con QElapsedTimer, que SÍ seguía corriendo mientras la
   * app estaba suspendida) en vez de contar disparos — así la ventana de
   * 60s es de verdad 60 segundos de reloj, pase lo que pase con el bucle
   * de eventos mientras tanto. Además, llamarlo explícitamente al
   * reanudar la app fuerza un intento inmediato en vez de esperar a que
   * el próximo tick del QTimer (que pudo quedar con retraso) dispare.
   */
  void intentarReconexionAhora() {
    if (!reconectando_) return;  // nada que reintentar ahora mismo
    int restantes = segundosRealesRestantes();
    if (restantes <= 0) {
      rendirseReconexion(QString());  // se agotaron los 60s de verdad
      return;
    }
    segundosReconexionRestantes_ = restantes;
    emit reconectando(restantes);
    if (esperandoConfirmacionTrasReconectar_) {
      // Bug real encontrado en vivo: este método se llama cada 2s pase lo
      // que pase, y ANTES hacía socket_.abort()+connectToHost() sin mirar
      // si ya había un intento en curso -- en una red con latencia real
      // (RTT + hasta 300ms de poll del lado servidor antes de que
      // comprobarReconexiones() procese el JOIN_LOBBY), la vuelta completa
      // podía tardar más de 2s. El propio timer entonces abortaba SU
      // PROPIO intento a medias antes de que la confirmación llegara,
      // reiniciando el handshake una y otra vez sin dejarlo nunca
      // completarse -- el temporizador de 60s bajaba con normalidad pero
      // la reconexión, en la práctica, nunca tenía ocasión real de
      // terminar. Mientras esperandoConfirmacionTrasReconectar_ sea true
      // ya hay un socket conectado y un JOIN_LOBBY en camino: dejarlo
      // seguir en vez de cortarlo. Si ESTE intento en concreto vuelve a
      // caer antes de confirmar, errorOccurred() (más abajo) limpia el
      // flag para que el próximo tick sí reintente desde cero.
      return;
    }
    socket_.abort();
    socket_.connectToHostEncrypted(hostGuardado_, puertoGuardado_);
  }

  /**
   * @brief Recupera una sesión de sala/partida tras un arranque en frío —
   * Android puede matar el proceso entero al mandar la app a segundo
   * plano (cambiar de app un momento, una notificación...), no solo
   * suspenderlo: en ese caso NO hay nada que "reanudar" en memoria, la
   * próxima vez que el usuario abre la app es un proceso nuevo desde
   * cero, con salaIdActual_/token_/enPartida_/etc. todos a su valor por
   * defecto — la reconexión normal (intentarReconexionAhora(), pensada
   * para una caída de socket con el proceso vivo) no tiene nada que
   * reintentar. android.app.background_running=true (ver AndroidManifest)
   * reduce cuánto pasa esto, pero no lo elimina.
   *
   * Se llama desde QML justo después de que iniciarSesionConToken() haya
   * validado el token (onLoginOk) -- token_/nombre_ ya están al día en
   * ese punto. Lo que había en juego antes de que el proceso muriera lo
   * lee esta función sola, de disco (ver guardarSesionEnDisco() más
   * abajo) -- QML no guarda ni pasa nada de la sala a propósito: la
   * escritura vive aquí, junto al resto del estado de sesión, para poder
   * forzar sync() a disco en el momento exacto en que cambia (ver esa
   * función) sin depender de cuándo decida escribir Qt.labs.settings del
   * lado QML.
   *
   * @return Un mapa con "recuperando" (bool) y, si es true, "enPartida"
   * (bool) -- para que QML decida a qué pantalla ir (Lobby/Partida) sin
   * necesitar una señal aparte. Si de verdad intenta algo, emite
   * reconectando() igual que cualquier otra reconexión (mismo overlay).
   * Reutiliza el mismo camino JOIN_GAME/JOIN_LOBBY que ya usa la
   * reconexión normal (ver el bloque "reconectando_" en
   * iniciarConexionConMensaje()) en vez de duplicar esa lógica — la única
   * diferencia real es de dónde sale el estado a recuperar (memoria viva,
   * en el caso normal; disco, en un arranque en frío).
   *
   * Si el servidor ya no reconoce la sala (la ventana de reconexión de
   * 60s hace tiempo que expiró, o la sala en lobby ya no existe), esto
   * termina igual que cualquier reconexión fallida: reconexionFallida(),
   * que ya limpia lo persistido (ver más abajo) para no reintentar la
   * misma sala muerta en el próximo arranque.
   */
  Q_INVOKABLE QVariantMap intentarRecuperarSesion(const QString& host, quint16 puerto) {
    QSettings ajustes;
    ajustes.beginGroup(QStringLiteral("sesionSala"));
    QString salaId = ajustes.value(QStringLiteral("salaId")).toString();
    QString codigo = ajustes.value(QStringLiteral("codigo")).toString();
    bool enPartida = ajustes.value(QStringLiteral("enPartida"), false).toBool();
    ajustes.endGroup();

    if (salaId.isEmpty() && codigo.isEmpty()) return {{"recuperando", false}};

    salaIdActual_ = salaId;
    codigoActual_ = codigo;
    iniciarConexionConMensaje(host, puerto, nombre_,
        net::buildMsg(net::MsgType::JOIN_LOBBY, {{"nombre", nombre_.toStdString()},
                                                  {"token", token_.toStdString()}}));
    // iniciarConexionConMensaje() acaba de resetear enPartida_ a false y
    // dejar salaIdActual_/codigoActual_ tal cual (asume una sesión NUEVA,
    // no una que se está recuperando) -- se restauran aquí los valores
    // reales de antes de que el proceso muriera.
    salaIdActual_ = salaId;
    codigoActual_ = codigo;
    enPartida_ = enPartida;
    iniciarReconexion();
    return {{"recuperando", true}, {"enPartida", enPartida}};
  }

 private:
  /// Núcleo de consultarFotoPerfil()/consultarFotoMesa(): @p mesa elige la
  /// caché, el pendiente y la señal de respuesta.
  void consultarFoto(const QString& host, quint16 puerto, int accountId, bool mesa) {
    if (accountId <= 0) return;
    // Con el hash de la que ya se tiene, el servidor solo manda la imagen si es otra.
    const QString conocido = (mesa ? fotosMesaCache_ : fotosCache_).value(accountId).value("hash").toString();
    consultarConReintentos(host, puerto,
        net::buildMsg(net::MsgType::CONSULTAR_FOTO_PERFIL, {
            {"account_id", std::to_string(accountId)},
            {"tipo", mesa ? "mesa" : "perfil"},
            {"hash_conocido", conocido.toStdString()},
        }),
        [this, accountId, mesa](const std::string& payload) {
          (mesa ? fotosMesaPendientes_ : fotosPendientes_).remove(accountId);
          // Sin respuesta ni reintentando no se cachea nada: la próxima vez que
          // se pida, se vuelve a intentar.
          if (payload.empty()) return;
          auto& cache = mesa ? fotosMesaCache_ : fotosCache_;
          const qint64 ahora = QDateTime::currentMSecsSinceEpoch();
          if (net::jsonGetStr(payload, "sin_cambios") == "1") {
            cache[accountId]["vista"] = ahora;
            return;
          }
          QVariantMap m;
          m["vista"] = ahora;
          m["base64"] = QString::fromStdString(net::jsonGetStr(payload, "imagen_base64"));
          m["hash"] = QString::fromStdString(net::jsonGetStr(payload, "hash"));
          cache.insert(accountId, m);
          ++fotosCambios_;
          emit fotoPerfilActualizada(accountId);
        });
  }

  /// Pide la foto de mesa del anfitrión SOLO si el hash que anuncia GAME_STATE
  /// no coincide con el cacheado: así un cambio de foto del anfitrión llega a
  /// la mesa en el siguiente turno sin volver a pedir bytes en cada turno.
  void sincronizarFotoMesa(int accountId, const QString& hash) {
    if (accountId <= 0 || hash.isEmpty() || fotosMesaPendientes_.contains(accountId)) return;
    if (fotosMesaCache_.value(accountId).value("hash").toString() == hash) return;
    fotosMesaPendientes_.insert(accountId);
    consultarFotoMesa(QString::fromUtf8(net::SERVER_HOST), net::SERVER_PORT, accountId);
  }

  /// Núcleo de subirFotoPerfil()/subirFotoMesa(): mismo mensaje, el campo
  /// "tipo" decide la tabla del servidor y la señal de respuesta.
  /// Clave de la caché de miniaturas: un hueco concreto de una cuenta.
  static QString miniaturaClave(int accountId, int slot) {
    return QString::number(accountId) + ":" + QString::number(slot);
  }

  void subirFoto(const QString& host, quint16 puerto, const QString& token,
                 const QString& imagenBase64, bool mesa, int slot = 0) {
    // Más margen que el 4 s por defecto: la imagen viaja en base64 y el
    // servidor espera a que se revise antes de contestar (25 s como mucho).
    enviarPeticionEfimera(host, puerto,
        net::buildMsg(net::MsgType::SUBIR_FOTO_PERFIL, {
            {"token", token.toStdString()},
            {"imagen_base64", imagenBase64.toStdString()},
            {"tipo", mesa ? "mesa" : "perfil"},
            {"slot", std::to_string(slot)},
        }),
        [this, mesa](const std::string& payload) {
          if (payload.empty()) {
            const QString error = QStringLiteral("error_conexion_timeout");
            if (mesa) emit fotoMesaSubidaError(error);
            else emit fotoPerfilSubidaError(error);
            return;
          }
          std::string evento = net::jsonGetStr(payload, "evento");
          if (evento == "FOTO_PERFIL_SUBIDA") {
            const QString hash = QString::fromStdString(net::jsonGetStr(payload, "hash"));
            if (mesa) emit fotoMesaSubida(hash);
            else emit fotoPerfilSubida(hash);
          } else {
            const QString error = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
            if (mesa) emit fotoMesaSubidaError(error);
            else emit fotoPerfilSubidaError(error);
          }
        }, 30000);
  }

  /// Escribe a disco (con sync() explícito, ver el porqué abajo) lo que
  /// hace falta para intentarRecuperarSesion() tras un arranque en frío:
  /// sala/código/si ya empezó la partida, y el host/puerto donde estaba
  /// conectado (salaIdActual_/codigoActual_/enPartida_ + hostGuardado_/
  /// puertoGuardado_, todos ya al día para cuando se llama esto). Se
  /// llama en cada punto donde ese estado cambia de verdad (unirseASala(),
  /// SALA_CREADA, PARTIDA_INICIADA) -- nunca desde QML, ver el comentario
  /// largo de intentarRecuperarSesion().
  ///
  /// sync() explícito, no confiar en el volcado periódico/al destruirse
  /// que hace QSettings por defecto: el escenario que esto cubre es
  /// EXACTAMENTE un proceso al que no le da tiempo a hacer nada al morir
  /// (Android lo mata sin aviso) -- sin forzar la escritura ahora mismo,
  /// el cambio más reciente (justo el que más importa, el que se acaba
  /// de producir) podría no haber llegado a disco todavía cuando el
  /// proceso desaparece.
  void guardarSesionEnDisco() {
    QSettings ajustes;
    ajustes.beginGroup(QStringLiteral("sesionSala"));
    ajustes.setValue(QStringLiteral("salaId"), salaIdActual_);
    ajustes.setValue(QStringLiteral("codigo"), codigoActual_);
    ajustes.setValue(QStringLiteral("enPartida"), enPartida_);
    ajustes.endGroup();
    ajustes.sync();
  }

  /// Contrapartida de guardarSesionEnDisco() -- se llama en cada punto
  /// donde la sala guardada deja de ser válida para recuperar (fin de
  /// partida, guardar y salir, abandonar, sesión legacy sin sala,
  /// reconexión que se da por perdida, o el servidor rechazando la sala
  /// de plano). Mismo sync() explícito y mismo motivo.
  void olvidarSesionEnDisco() {
    QSettings ajustes;
    ajustes.beginGroup(QStringLiteral("sesionSala"));
    ajustes.remove(QStringLiteral(""));
    ajustes.endGroup();
    ajustes.sync();
  }

  /// Contrapartida de conectarPresencia(): al cerrar sesión, y ya no vuelve sola.
  void desconectarPresencia() {
    timerPresencia_.stop();
    presenciaHost_.clear();
    presenciaSocket_.abort();
    presenciaCaida();
  }

  /**
   * @brief Conexión persistente compartida por conectar()/crearSala()/unirseASala().
   *
   * Las tres solo difieren en el PRIMER mensaje que mandan al conectar
   * (JOIN_LOBBY / CREATE_GAME / JOIN_GAME) — todo lo demás (reconexión,
   * framing, despacho de mensajes entrantes) es idéntico, así que vive una
   * sola vez aquí en vez de triplicarse.
   */
  void iniciarConexionConMensaje(const QString& host, quint16 puerto,
                                 QString nombre, net::Message primerMensaje) {
    marcarEspectador(false);
    nombre_ = nombre;
    hostGuardado_ = host;
    puertoGuardado_ = puerto;
    // Sesión nueva: un "cierre a propósito" de la anterior (abandonar,
    // guardar y salir) ya no pinta nada. Nada lo devolvía a false, así que
    // tras salir de una partida una vez, cualquier caída en la siguiente se
    // tomaba por un cierre a propósito y ni se intentaba reconectar
    // (2026-09-11).
    desconexionEsperada_ = false;
    // Nueva sesión de verdad (no un reintento de reconexión, que no pasa
    // por aquí -- ver intentarReconexionAhora()): todavía no hay
    // PARTIDA_INICIADA para ESTA sesión. salaIdActual_/codigoActual_ los
    // gestiona cada Q_INVOKABLE (conectar/crearSala/unirseASala) por su
    // cuenta, antes de llamar aquí -- tocarlos en este punto compartido
    // pisaría el valor que unirseASala() ya dejó puesto justo antes.
    enPartida_ = false;
    // Miembro, no capturado por valor en la lambda de "connected": esta
    // función puede llamarse varias veces (reintentar tras un ERROR_NOMBRE
    // con otro nombre, por ejemplo) — si las señales de socket_ solo se
    // conectan UNA vez (ver el "if" de abajo), la lambda ya conectada tiene
    // que leer el mensaje ACTUAL, no el que había la primera vez que se
    // llamó. Antes, cada llamada añadía una conexión más sin quitar la
    // anterior: al reconectar, TODAS disparaban a la vez y se reenviaba
    // también el primer intento (con el nombre ya rechazado).
    primerMensajePendiente_ = std::move(primerMensaje);

    if (senalesConectadas_) {
      // abort() primero: si ya hay un intento en curso (doble clic, o un
      // "Refrescar"/conexión anterior que no ha terminado de resolverse),
      // connectToHost() sobre un socket todavía conectando/conectado
      // dispara el aviso de Qt "called when already looking up or
      // connecting/connected" y se queda sin hacer nada. abort() lo
      // resetea a UnconnectedState de forma segura antes de reintentar.
      socket_.abort();
      socket_.connectToHostEncrypted(host, puerto);
      return;
    }
    senalesConectadas_ = true;

    // encrypted(), no connected(): connected() solo confirma el TCP
    // crudo -- el resto de este bloque (reconexión, primer mensaje...)
    // no debe correr hasta que el *handshake* TLS termine de verdad.
    connect(&socket_, &SocketRed::encrypted, this, [this]() {
      if (!certificadoValido(&socket_)) return;
      buffer_.clear();
      esperandoHeader_ = true;
      ultimaActividad_.restart();
      latidoVisto_ = false;  // esta conexión todavía no ha demostrado que el servidor manda latidos
      if (reconectando_) {
        // OJO: un connected() aquí es solo el handshake TCP -- NO significa
        // que ya estemos reconectados de verdad. Antes esto ponía
        // reconectando_ = false y emitía reconectado() en este mismo punto;
        // en una red inestable el socket podía conectar y caerse otra vez
        // milisegundos después, antes de que el servidor llegara siquiera a
        // leer el JOIN_LOBBY -- errorOccurred() encontraba reconectando_ ya
        // en false y lo trataba como una caída COMPLETAMENTE NUEVA,
        // reiniciando la ventana de 60s desde cero. Resultado real, visto
        // en el móvil: el aviso de "reconectando" parpadeando y
        // reiniciándose cada 1-2s sin avanzar nunca. reconectando_ se deja
        // en true (y el reintento sigue vivo) hasta que llega la
        // confirmación de verdad: el primer mensaje real del servidor tras
        // el JOIN_LOBBY (ver el bloque que marca esperandoConfirmacionTrasReconectar_
        // más abajo, en el bucle de readyRead).
        esperandoConfirmacionTrasReconectar_ = true;
        // "token": si somos una cuenta, comprobarReconexiones() en el
        // servidor ya exige que coincida con la cuenta que tenía asignada
        // este nombre antes de caerse (ver AccountManager::tokenPerteneceACuenta) --
        // sin mandarlo aquí, una cuenta real nunca podría reconectar sola.
        //
        // JOIN_GAME en vez de JOIN_LOBBY si la caída fue mientras
        // seguíamos en el lobby (partida sin empezar todavía): el
        // dispatcher solo sabe reconectar a una sala EN_CURSO
        // (buscarSalaDeJugadorEnCurso, ver RoomRegistry) -- una sala
        // todavía en LOBBY es invisible por ese camino, así que JOIN_LOBBY
        // ahí no tiene forma de encontrarla nunca (bug real, visto en
        // producción: el temporizador de 60s se agotaba sin ninguna
        // posibilidad real de éxito). JOIN_GAME con el sala_id/código
        // recordados sí la encuentra (estaEnLobbyYHayHueco()), y si para
        // entonces la sala ya pasó a EN_CURSO (el host pulsó "Empezar"
        // justo en ese momento), el dispatcher también lo cubre (ver la
        // rama nueva con tieneJugador() en el bloque JOIN_GAME de
        // server/main.cpp). Una vez PARTIDA_INICIADA llega de verdad,
        // enPartida_ pasa a true y el resto de caídas usa JOIN_LOBBY como
        // siempre (ese camino ya funciona, no se toca).
        if (!enPartida_ && (!salaIdActual_.isEmpty() || !codigoActual_.isEmpty())) {
          // "acepta_rechazo": este cliente entiende un "no" del servidor al
          // reconectar (ver el bloque de confirmación en readyRead); sin él,
          // el servidor cierra en silencio, que es lo único que sabe llevar
          // un cliente anterior sin entrar en un bucle de reintentos.
          enviarMensaje(net::buildMsg(net::MsgType::JOIN_GAME, {
              {"nombre",  nombre_.toStdString()},
              {"sala_id", salaIdActual_.toStdString()},
              {"codigo",  codigoActual_.toStdString()},
              {"token",   token_.toStdString()},
              {"acepta_rechazo", "1"},
          }));
        } else {
          enviarMensaje(net::buildMsg(net::MsgType::JOIN_LOBBY,
                                      {{"nombre", nombre_.toStdString()},
                                       {"token", token_.toStdString()},
                                       {"acepta_rechazo", "1"}}));
        }
      } else {
        conectadoAlgunaVez_ = true;
        emit conectado();
        enviarMensaje(primerMensajePendiente_);
      }
    });

    connect(&socket_, &SocketRed::errorOccurred, this, [this]() {
      if (reconectando_) {
        // Este intento concreto (con o sin TCP ya establecido) acaba de
        // fallar -- limpiar el flag de "esperando confirmación" para que
        // el PRÓXIMO tick de timerReintento_ vuelva a intentar
        // socket_.abort()+connectToHost() en vez de quedarse callado para
        // siempre esperando una confirmación que ya no va a llegar por
        // este socket (ver el comentario largo en intentarReconexionAhora()).
        esperandoConfirmacionTrasReconectar_ = false;
        return;
      }
      if (desconexionEsperada_) return;  // salida a propósito (LEAVE/SAVE_AND_EXIT) — no es una caída
      if (conectadoAlgunaVez_) {
        iniciarReconexion();
      } else {
        emit error(socket_.errorString());  // fallo en la conexión inicial
      }
    });

    // Reintentos de reconexión: mismo ritmo que el cliente ncurses
    // (src/client/main.cpp) — un intento cada 2s, hasta 60s en total,
    // igual que la ventana que espera el servidor (NetworkObserver::waitReconnect).
    timerReintento_.setInterval(2000);
    connect(&timerReintento_, &QTimer::timeout, this,
            [this]() { intentarReconexionAhora(); });
    // Vigilancia de conexión medio muerta (ver vigilarConexion()).
    timerVigilancia_.setInterval(5000);
    connect(&timerVigilancia_, &QTimer::timeout, this, [this]() { vigilarConexion(); });
    timerVigilancia_.start();
    connect(&socket_, &SocketRed::readyRead, this, [this]() {
      buffer_ += socket_.readAll();  // todo lo que ha llegado se ACUMULA aquí

      while (true) {
        if (esperandoHeader_ && buffer_.size() >= 4) {
          longitudEsperada_ = qFromBigEndian<uint32_t>(
              reinterpret_cast<const uchar*>(buffer_.constData()));
          buffer_.remove(0, 4);  // ya leídos, fuera del buffer
          esperandoHeader_ = false;
        }
        if (!esperandoHeader_ &&
            buffer_.size() >= static_cast<int>(longitudEsperada_)) {
          std::string payload(buffer_.constData(), longitudEsperada_);
          buffer_.remove(0, longitudEsperada_);
          esperandoHeader_ = true;  // listo para el próximo mensaje
          ultimaActividad_.restart();  // cualquier mensaje prueba que la conexión vive

          // Confirmación real de reconexión: el primer mensaje que de
          // verdad llega del servidor tras el connected()+JOIN_LOBBY de
          // más arriba. Solo AQUÍ se puede dar la reconexión por buena
          // (ver el porqué en el comentario de connected()).
          //
          // Salvo que el servidor conteste al intento con un "no": la partida
          // ya no existe (PARTIDA_NO_ENCONTRADA, por JOIN_LOBBY) o la sala no
          // admite (ERROR_SALA, por JOIN_GAME). Antes cualquier primer
          // mensaje contaba como "reconectado", también estos; y al cerrar el
          // servidor el socket justo después, se tomaba por una caída nueva.
          if (esperandoConfirmacionTrasReconectar_) {
            const std::string eventoRecon = net::jsonGetStr(payload, "evento");
            if (eventoRecon == "PARTIDA_NO_ENCONTRADA" || eventoRecon == "ERROR_SALA") {
              desconexionEsperada_ = true;  // el cierre que viene es a propósito
              socket_.abort();
              rendirseReconexion(QString::fromStdString(net::jsonGetStr(payload, "mensaje")));
              return;
            }
          }
          if (esperandoConfirmacionTrasReconectar_) {
            esperandoConfirmacionTrasReconectar_ = false;
            reconectando_ = false;
            timerReintento_.stop();
            emit reconectado();
          }

          std::string tipo = net::jsonGetStr(payload, "type");
          if (tipo == "LOBBY_UPDATE") {
            QString jugadores =
                QString::fromStdString(net::jsonGetStr(payload, "jugadores"));
            int listos = net::jsonGetInt(payload, "listos");
            int esperados = net::jsonGetInt(payload, "esperados");
            QString host = QString::fromStdString(net::jsonGetStr(payload, "host"));
            // Solo viene relleno al reanudar una partida guardada — los
            // nombres humanos que grabó el snapshot, para que quien entra
            // sepa con qué nombre unirse aunque no lo recuerde.
            QString esperadosNombres =
                QString::fromStdString(net::jsonGetStr(payload, "esperados_nombres"));
            emit lobbyActualizado(jugadores, listos, esperados, host, esperadosNombres);
          } else if (tipo == "CHAT") {
            QString de = QString::fromStdString(net::jsonGetStr(payload, "de"));
            QString texto =
                QString::fromStdString(net::jsonGetStr(payload, "texto"));
            QString canal =
                QString::fromStdString(net::jsonGetStr(payload, "canal"));
            emit chatRecibido(de, texto, canal);
          } else if (tipo == "GAME_EVENT") {
            std::string evento = net::jsonGetStr(payload, "evento");
            if (evento == "PARTIDA_INICIADA") {
              // A partir de aquí, si la conexión se cae, la reconexión
              // debe usar JOIN_LOBBY (camino ya probado, ver
              // intentarReconexionAhora()) en vez de JOIN_GAME -- la sala
              // ya no está en lobby.
              enPartida_ = true;
              guardarSesionEnDisco();
              int manos = net::jsonGetInt(payload, "manos");
              int tipoLimite = net::jsonGetInt(payload, "tipo_limite");
              bool permitirRecompra = net::jsonGetInt(payload, "permitir_recompra") == 1;
              bool rellenarConBots = net::jsonGetInt(payload, "rellenar_con_bots") == 1;
              // jsonGetInt da 0 (false) si el servidor no manda el campo
              // (partida legacy vieja) -- pero el comportamiento de
              // siempre en la sala legacy SIEMPRE pregunta, así que
              // tratar "ausente" como true (no false, a diferencia de los
              // otros campos de arriba) es lo que de verdad coincide con
              // lo que esa sala hace.
              bool preguntarExtension = net::jsonGetStr(payload, "preguntar_extension").empty()
                                             ? true
                                             : net::jsonGetInt(payload, "preguntar_extension") == 1;
              QString host = QString::fromStdString(net::jsonGetStr(payload, "host"));
              emit partidaIniciada(manos, tipoLimite, permitirRecompra, rellenarConBots,
                                   preguntarExtension, host);
            } else if (evento == "NOMBRE_ASIGNADO") {
              // El nombre con el que el servidor nos identifica de verdad
              // (puede diferir del que escribimos, si llegó vacío o el
              // servidor lo sanitizó) — sin esto, enviarChat()/comprobar si
              // somos el host seguían usando la copia local, desincronizada.
              nombre_ = QString::fromStdString(net::jsonGetStr(payload, "nombre"));
              emit nombreAsignado(nombre_);
            } else if (evento == "EN_ESPERA") {
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              emit enEspera(mensaje);
            } else if (evento == "SALA_ESPERANDO_UPDATE") {
              QString csv = QString::fromStdString(net::jsonGetStr(payload, "jugadores"));
              QStringList nombres = csv.isEmpty() ? QStringList{} : csv.split(',');
              emit salaEsperandoActualizada(nombres);
            } else if (evento == "TUS_CARTAS") {
              QString c1 = QString::fromStdString(net::jsonGetStr(payload, "c1"));
              QString c2 = QString::fromStdString(net::jsonGetStr(payload, "c2"));
              emit misCartasRepartidas(c1, c2);
            } else if (evento == "SALA_CREADA" || evento == "SALA_UNIDA") {
              // SALA_UNIDA: mismos campos que SALA_CREADA, mismo manejo --
              // cierra el hueco de que hasta ahora solo quien CREA una sala
              // conocía su propio sala_id (ver el plan "Cerrar Social v1"),
              // necesario para poder invitar a alguien desde una sala a la
              // que uno mismo se unió.
              QString salaId = QString::fromStdString(net::jsonGetStr(payload, "sala_id"));
              QString codigo = QString::fromStdString(net::jsonGetStr(payload, "codigo"));
              marcarEspectador(net::jsonGetStr(payload, "rol") == "espectador");
              // Igual que en unirseASala(): recordados para poder mandar
              // JOIN_GAME (no JOIN_LOBBY) si la conexión se cae mientras
              // seguimos en el lobby de ESTA sala recién creada.
              salaIdActual_ = salaId;
              codigoActual_ = codigo;
              guardarSesionEnDisco();
              emit salaCreada(salaId, codigo);
            } else if (evento == "ERROR_SALA") {
              // También llega aquí si intentarRecuperarSesion() (arranque
              // en frío) apuntaba a una sala que el servidor ya no
              // reconoce -- olvidarla evita reintentar la misma sala
              // muerta en el próximo arranque.
              olvidarSesionEnDisco();
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              if (avisarCierre(payload, "cierre")) mensaje = "salas_actualizando";
              // Mismo motivo que ERROR_NOMBRE más abajo: el servidor cierra
              // el socket justo después — no hay nada que reconectar.
              conectadoAlgunaVez_ = false;
              desconexionEsperada_ = true;  // si no, ese cierre se enseña como error y tapa el motivo
              emit errorSala(mensaje);
            } else if (evento == "ERROR_NOMBRE") {
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              // El servidor cierra el socket justo después de este evento
              // (nombre no reconocido en una partida guardada). Sin esto,
              // el cierre que sigue dispararía el reintento de reconexión
              // de 60s por error — aquí no hay nada que reconectar, solo
              // hay que dejar que el usuario pruebe otro nombre.
              conectadoAlgunaVez_ = false;
              desconexionEsperada_ = true;
              emit nombreRechazado(mensaje);
            } else if (evento == "INICIO_MANO") {
              int mano = net::jsonGetInt(payload, "mano");
              int ciega = net::jsonGetInt(payload, "ciega");
              emit nuevaMano(mano, ciega);
              emit eventoJuego("── Mano " + QString::number(mano) + " · Ciega " +
                                QString::number(ciega / 2) + "/" + QString::number(ciega) +
                                " ──", "separador");
            } else if (evento == "CIEGAS") {
              QString jPequena =
                  QString::fromStdString(net::jsonGetStr(payload, "jp"));
              int montoPequena = net::jsonGetInt(payload, "mp");
              QString jGrande =
                  QString::fromStdString(net::jsonGetStr(payload, "jg"));
              int montoGrande = net::jsonGetInt(payload, "mg");
              emit eventoJuego(": ciega pequeña (" + QString::number(montoPequena) + ")",
                                "sistema", jPequena);
              emit eventoJuego(": ciega grande (" + QString::number(montoGrande) + ")",
                                "sistema", jGrande);
              emit fichasApostadas(jPequena, montoPequena);
              emit fichasApostadas(jGrande, montoGrande);
            } else if (evento == "COMUNITARIAS") {
              QString fase = QString::fromStdString(net::jsonGetStr(payload, "fase"));
              emit eventoJuego("── " + fase + " ──", "separador");
            } else if (evento == "REPARTO_INICIAL") {
              // Puramente técnico / sin información útil para el
              // historial del jugador — antes caía en el genérico de más
              // abajo y dejaba una línea sin sentido ("REPARTO_INICIAL")
              // en medio del historial. "COMBO_UPDATE" ya NO va aquí: caía
              // en esta rama por delante de la suya propia (más abajo, ver
              // "BUG corregido") y la dejaba inalcanzable -- por eso la
              // predicción de mano nunca se refrescaba con las cartas
              // comunitarias, solo en el propio turno.
            } else if (evento == "SHOWDOWN") {
              // No va al historial de texto (ya queda anunciado de sobra
              // por las líneas de EVALUANDO_BOTE/MUESTRA_CARTAS que le
              // siguen) — dispara la pantalla de showdown dedicada.
              QString mesa = QString::fromStdString(net::jsonGetStr(payload, "mesa"));
              emit showdownIniciado(mesa);
            } else if (evento == "MODO_ESPECTADOR") {
              emit eventoJuego("El resto de la mano la juegan los bots — no quedan humanos activos.", "sistema");
            } else if (evento == "LATIDO") {
              latidoVisto_ = true;  // solo sirve para vigilarConexion(); ultimaActividad_ ya se refrescó arriba
            } else if (evento == "RESYNC_INICIO") {
              emit resincronizado();
            } else if (evento == "AVISO_RECOMPRA") {
              bool puedeRecomprar = net::jsonGetInt(payload, "puede_recomprar") == 1;
              emit eventoJuego(puedeRecomprar
                                    ? "Te has quedado sin fichas — puedes pedir recompra."
                                    : "Te has quedado sin fichas.", "error");
              emit avisoRecompra(puedeRecomprar);
            } else if (evento == "ELIMINADOS") {
              QString jugadores =
                  QString::fromStdString(net::jsonGetStr(payload, "jugadores"));
              emit eventoJuego("☠ " + jugadores + " se ha quedado sin fichas", "error");
              emit jugadoresEliminados(jugadores);
            } else if (evento == "ERROR_JUGADA") {
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              emit eventoJuego("⚠ " + mensaje, "error");
            } else if (evento == "ERROR_SISTEMA") {
              QString categoria =
                  QString::fromStdString(net::jsonGetStr(payload, "categoria"));
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              emit eventoJuego("⚠ [" + categoria + "] " + mensaje, "error");
            } else if (evento == "ACCION") {
              QString jugador =
                  QString::fromStdString(net::jsonGetStr(payload, "jugador"));
              QString accion =
                  QString::fromStdString(net::jsonGetStr(payload, "accion"));
              int cantidad = net::jsonGetInt(payload, "cantidad");
              QString linea = ": " + accion;
              if (cantidad > 0) linea += " " + QString::number(cantidad);
              QString tipoAccion = "accion";
              if (accion == "FOLD") tipoAccion = "fold";
              else if (accion == "RAISE" || accion == "ALL_IN") tipoAccion = "agresion";
              emit eventoJuego(linea, tipoAccion, jugador);
              emit accionRealizada(jugador, accion);
              if (cantidad > 0 && accion != "FOLD") emit fichasApostadas(jugador, cantidad);
            } else if (evento == "ALL_IN") {
              emit jugadorAllIn(QString::fromStdString(net::jsonGetStr(payload, "jugador")),
                                net::jsonGetInt(payload, "cantidad"),
                                net::jsonGetStr(payload, "ciega") == "1");
            } else if (evento == "ESPERAR_VOTO") {
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              // Servidor sin actualizar: no manda el campo, y entonces siempre había plazo (60 s).
              plazoVotoMs_ = net::jsonGetStr(payload, "plazo_ms").empty() ? 60000
                                                                          : net::jsonGetInt(payload, "plazo_ms");
              emit plazoVotoCambiado();
              emit esperandoVoto(mensaje);
            } else if (evento == "ESPERAR_VOTO_EXTENSION") {
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              emit esperandoVotoExtension(mensaje);
            } else if (evento == "ELEGIR_MANOS_EXTRA") {
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              emit elegirManosExtraPedido(mensaje);
            } else if (evento == "ESPERANDO_ELECCION_MANOS") {
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              QString host = QString::fromStdString(net::jsonGetStr(payload, "host"));
              emit esperandoEleccionManos(mensaje, host);
            } else if (evento == "MESA_UPDATE") {
              QString mesa = QString::fromStdString(net::jsonGetStr(payload, "mesa"));
              emit mesaActualizada(mesa);
            } else if (evento == "EVALUANDO_BOTE") {
              int numBote = net::jsonGetInt(payload, "num_bote");
              int cantidad = net::jsonGetInt(payload, "cantidad");
              // "jugadores" es un campo de texto libre (nombres separados
              // por comas) — va último en el payload por la misma razón de
              // siempre en este protocolo (evitar que un nombre con
              // caracteres raros desalinee campos numéricos detrás suyo).
              QString jugadoresCsv =
                  QString::fromStdString(net::jsonGetStr(payload, "jugadores"));
              QString linea = numBote == 0
                                  ? "── Bote principal (" + QString::number(cantidad) + ")"
                                  : "── Side pot " + QString::number(numBote) + " (" +
                                        QString::number(cantidad) + ")";
              emit eventoJuego(linea, "showdown");
              emit boteEvaluado(numBote, cantidad, jugadoresCsv);
            } else if (evento == "MUESTRA_CARTAS") {
              QString jugador =
                  QString::fromStdString(net::jsonGetStr(payload, "jugador"));
              QString combo = QString::fromStdString(net::jsonGetStr(payload, "combo"));
              QString cartas = QString::fromStdString(net::jsonGetStr(payload, "cartas"));
              QString mejores = QString::fromStdString(net::jsonGetStr(payload, "mejores"));
              bool temprana = net::jsonGetStr(payload, "temprana") == "1";
              emit eventoJuego(": " + cartas + "  " + combo, "showdown", jugador);
              emit manoRevelada(jugador, cartas, combo, mejores, temprana);
              if (!temprana) emit cartasMostradas(jugador, cartas, combo);
            } else if (evento == "BOTONES") {
              emit botonesAsignados(QString::fromStdString(net::jsonGetStr(payload, "dealer")),
                                    QString::fromStdString(net::jsonGetStr(payload, "sb")),
                                    QString::fromStdString(net::jsonGetStr(payload, "bb")));
            } else if (evento == "DETALLE_BOTE") {
              emit detalleBote(net::jsonGetInt(payload, "num_bote"),
                               QString::fromStdString(net::jsonGetStr(payload, "aportes")));
            } else if (evento == "PUEDES_MOSTRAR") {
              emit puedesMostrar();
            } else if (evento == "SHOWDOWN_ORDEN") {
              emit ordenShowdown(QString::fromStdString(net::jsonGetStr(payload, "jugadores")));
            } else if (evento == "GANADOR_BOTE") {
              QString jugador =
                  QString::fromStdString(net::jsonGetStr(payload, "jugador"));
              QString combo = QString::fromStdString(net::jsonGetStr(payload, "combo"));
              int premio = net::jsonGetInt(payload, "premio");
              int numBote = net::jsonGetInt(payload, "num_bote");
              emit eventoJuego(": +" + QString::number(premio) + "  (" + combo + ")",
                                "showdown", jugador);
              emit boteGanado(jugador, premio, numBote, combo);
            } else if (evento == "GANADOR_SIN_SHOWDOWN") {
              QString jugador =
                  QString::fromStdString(net::jsonGetStr(payload, "jugador"));
              int bote = net::jsonGetInt(payload, "bote");
              emit eventoJuego(": +" + QString::number(bote), "showdown", jugador);
              emit ganadorSinShowdown(jugador, bote);
            } else if (evento == "PARTIDA_EXTENDIDA") {
              int manos = net::jsonGetInt(payload, "manos");
              int nuevoObjetivo = net::jsonGetInt(payload, "objetivo_nuevo");
              emit eventoJuego("Partida extendida por otras " + QString::number(manos) +
                                " manos", "sistema");
              emit partidaExtendida(manos, nuevoObjetivo);
            } else if (evento == "FIN_PARTIDA" || evento == "FIN_PARTIDA_LIMITE") {
              // Bug real reportado (2026-09-30): al terminar la partida el
              // servidor no cierra el socket, simplemente abandona la
              // conexión al salir el hilo de la sala (ver ejecutarSala()) --
              // pero este evento SÍ es el aviso de que lo que viene a
              // continuación (el cierre real) es esperado, igual que
              // GUARDANDO_PARTIDA/ABANDONASTE ya hacen. Sin esto,
              // desconexionEsperada_ se quedaba en false tras un fin de
              // partida normal, y el siguiente error de socket (o el
              // vigilante de latido, a los 20s) lanzaba una reconexión de
              // verdad -- que el servidor rechazaba con "la partida ya
              // había terminado" unos segundos después de haber salido ya
              // con normalidad.
              desconexionEsperada_ = true;
              QString ganador =
                  QString::fromStdString(net::jsonGetStr(payload, "ganador"));
              int saldo = net::jsonGetInt(payload, "saldo");
              manosDisputadasFinal_ = net::jsonGetInt(payload, "manos_disputadas");
              mejorManoFinal_ =
                  QString::fromStdString(net::jsonGetStr(payload, "mejor_mano"));
              mejorManoJugadorFinal_ =
                  QString::fromStdString(net::jsonGetStr(payload, "mejor_mano_jugador"));
              eliminacionesFinalCsv_ =
                  QString::fromStdString(net::jsonGetStr(payload, "eliminaciones"));
              emit estadisticasFinCambiaron();
              olvidarSesionEnDisco();
              emit finDePartida(ganador, saldo, evento == "FIN_PARTIDA_LIMITE");
            } else if (evento == "ABANDONASTE") {
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              olvidarSesionEnDisco();
              emit abandonaste(mensaje);
            } else if (evento == "JUGADOR_SALE") {
              QString jugador =
                  QString::fromStdString(net::jsonGetStr(payload, "jugador"));
              emit eventoJuego(" ha abandonado la partida", "sistema", jugador);
            } else if (evento == "RECONECTANDO") {
              QString jugador =
                  QString::fromStdString(net::jsonGetStr(payload, "jugador"));
              int secs = net::jsonGetInt(payload, "secs");
              emit eventoJuego(" se ha desconectado — reconectando (" +
                                QString::number(secs) + "s)", "sistema", jugador);
            } else if (evento == "RECONECTANDO_TICK") {
              // Cuenta atrás segundo a segundo de la reconexión de OTRO
              // jugador — se ignora a propósito (sin este "else if" caería
              // en el genérico de abajo y spamearía el historial una línea
              // por segundo durante toda la ventana de reconexión).
            } else if (evento == "RECONECTADO") {
              QString jugador =
                  QString::fromStdString(net::jsonGetStr(payload, "jugador"));
              emit eventoJuego(" se ha reconectado", "sistema", jugador);
            } else if (evento == "VOTO_RECIBIDO") {
              // Ack del servidor a votar() -- QML ya no cierra el panel de
              // voto de fin de mano al pulsar "Continuar", espera a esto
              // (ver PanelVoto.qml/onVotoConfirmado). Antes cerraba el
              // panel al instante sin confirmación real; si el voto se
              // escribía en un socket ya muerto sin detectar aún la
              // caída, el usuario se quedaba con el overlay de showdown
              // abierto y sin panel dentro (softlock real reportado).
              emit votoConfirmado();
            } else if (evento == "HOST_CAMBIO") {
              // El host efectivo cambió a mitad de partida (el anterior se
              // fue/cayó, o el creador original volvió a recuperar el
              // puesto) -- QML recalcula soyHost comparando contra el
              // nombre propio, igual que en LOBBY_UPDATE/PARTIDA_INICIADA.
              QString host = QString::fromStdString(net::jsonGetStr(payload, "host"));
              emit hostCambiado(host);
            } else if (evento == "SALDOS_UPDATE") {
              QString jugadoresStr =
                  QString::fromStdString(net::jsonGetStr(payload, "jugadores"));
              emit saldosActualizados(jugadoresStr);
            } else if (evento == "CIERRE_SERVIDOR") {
              avisarCierre(payload, "segundos");
            } else if (evento == "GUARDANDO_PARTIDA") {
              // El host lo pidió, pero el servidor cierra el socket de
              // TODOS los clientes al terminar de guardar — no solo del que
              // lo solicitó — así que cualquiera que reciba esto debe dejar
              // de tratar el cierre que viene a continuación como una caída.
              desconexionEsperada_ = true;
              QString mensaje = QString::fromStdString(net::jsonGetStr(payload, "mensaje"));
              emit eventoJuego(mensaje, "sistema");
            } else if (evento == "PARTIDA_GUARDADA") {
              QString archivo = QString::fromStdString(net::jsonGetStr(payload, "archivo"));
              emit partidaGuardada(archivo);
            } else if (evento == "COMBO_UPDATE") {
              // BUG corregido: esta rama quedaba inalcanzable -- un "else
              // if" anterior (ver "REPARTO_INICIAL" arriba) también
              // matcheaba "COMBO_UPDATE" y ganaba siempre por ir primero,
              // así que la predicción de mano solo se actualizaba dentro
              // de esMiTurno() y se quedaba congelada hasta que volvía a
              // tocarte, en cada ronda.
              QString actual = QString::fromStdString(net::jsonGetStr(payload, "combo_actual"));
              QString probable = QString::fromStdString(net::jsonGetStr(payload, "combo_probable"));
              QString maxima = QString::fromStdString(net::jsonGetStr(payload, "combo_maxima"));
              emit comboActualizado(actual, probable, maxima);
            } else {
              // Antes esto volcaba el nombre crudo del evento al historial
              // ("COMUNITARIAS"...) para CUALQUIER tipo no
              // contemplado explícitamente arriba — ruido garantizado cada
              // vez que se añadía un evento nuevo al protocolo sin acordarse
              // de tratarlo aquí. Mejor lista blanca: lo que no se reconoce
              // se ignora en vez de mostrarse tal cual.
            }
          } else if (tipo == "GAME_STATE") {
            QString ronda =
                QString::fromStdString(net::jsonGetStr(payload, "ronda"));
            int bote = net::jsonGetInt(payload, "bote");
            QString turno =
                QString::fromStdString(net::jsonGetStr(payload, "turno"));
            QString jugadoresStr =
                QString::fromStdString(net::jsonGetStr(payload, "jugadores"));
            // jsonGetInt devuelve 0 si el servidor no manda "timeout_ms" (el
            // GAME_STATE que precede a onPreTurnoHumano no lo incluye); 0
            // nunca es un valor real (siempre TURNO_TIMEOUT_MS, 30000), así
            // que Main.qml lo trata como "sin temporizador para este turno".
            int timeoutMs = net::jsonGetInt(payload, "timeout_ms");
            QString dealer =
                QString::fromStdString(net::jsonGetStr(payload, "dealer"));
            QString sb = QString::fromStdString(net::jsonGetStr(payload, "sb"));
            QString bb = QString::fromStdString(net::jsonGetStr(payload, "bb"));
            // "1"/"0" -- ver el comentario de emitirGameState() en
            // NetworkObserver.cpp. jsonGetInt devuelve 0 si el campo no
            // viniera (no debería pasar, pero deja el valor por defecto en
            // "no soy el único humano" en vez de forzar el reverso propio
            // por error).
            bool soloVsBots = net::jsonGetInt(payload, "solo_vs_bots") != 0;
            emit estadoMesaActualizado(ronda, bote, turno, jugadoresStr, timeoutMs,
                                       dealer, sb, bb, soloVsBots);
            emit tapeteAnfitrionActualizado(
                QString::fromStdString(net::jsonGetStr(payload, "tapete")),
                QString::fromStdString(net::jsonGetStr(payload, "tapete_borde")));
            // Foto de mesa del anfitrión (2026-10-03): el hash decide si hay
            // que pedir bytes (sincronizarFotoMesa), la señal solo lleva el
            // accountId para que QML lea la caché tras fotosCambios.
            const int fotoAccountId = net::jsonGetInt(payload, "tapete_foto_account_id");
            sincronizarFotoMesa(fotoAccountId,
                                QString::fromStdString(net::jsonGetStr(payload, "tapete_foto_hash")));
            emit tapeteFotoAnfitrionActualizado(fotoAccountId);
          } else if (tipo == "TU_TURNO") {
            int bote = net::jsonGetInt(payload, "bote");
            int igualar = net::jsonGetInt(payload, "igualar");
            int miSaldo = net::jsonGetInt(payload, "mi_saldo");
            int miApuesta = net::jsonGetInt(payload, "mi_apuesta");
            int timeoutMs = net::jsonGetInt(payload, "timeout_ms");
            int minSubida = net::jsonGetInt(payload, "min_subida");
            int maxSubida = net::jsonGetInt(payload, "max_subida");
            QString c1 = QString::fromStdString(net::jsonGetStr(payload, "c1"));
            QString c2 = QString::fromStdString(net::jsonGetStr(payload, "c2"));
            QString comboActual =
                QString::fromStdString(net::jsonGetStr(payload, "combo_actual"));
            QString comboProbable =
                QString::fromStdString(net::jsonGetStr(payload, "combo_probable"));
            QString comboMaxima =
                QString::fromStdString(net::jsonGetStr(payload, "combo_maxima"));
            emit esMiTurno(bote, igualar, miSaldo, miApuesta, timeoutMs, minSubida, maxSubida, c1,
                           c2, comboActual, comboProbable, comboMaxima);
          }
        } else {
          break;  // no hay bytes suficientes todavía — esperar al próximo
                  // readyRead
        }
      }
    });
    socket_.connectToHostEncrypted(host, puerto);
  }

  bool senalesConectadas_ = false;  // connect() de socket_ solo se hace una vez, ver iniciarConexionConMensaje()
  net::Message primerMensajePendiente_;
  QString nombre_;
  /// Token de sesión de la cuenta activa ("" = invitado). Lo fijan
  /// registrar()/iniciarSesion()/iniciarSesionConToken() al tener éxito y
  /// lo limpia cerrarSesion() -- conectar()/crearSala()/unirseASala()/
  /// cargarPartidaGuardada() lo mandan siempre, vacío o no.
  QString token_;
  QString hostGuardado_;
  quint16 puertoGuardado_ = 0;
  // Sala actual, para poder reconectar con JOIN_GAME (no JOIN_LOBBY) si la
  // caída fue mientras seguíamos en su lobby -- ver
  // intentarReconexionAhora() y el comentario largo ahí. Los rellenan
  // conectar()/crearSala()/unirseASala()/cargarPartidaGuardada() (limpios)
  // y el handler de SALA_CREADA (rellenos, en cuanto se conoce el id real).
  QString salaIdActual_;
  QString codigoActual_;
  // true en cuanto llega GAME_EVENT/PARTIDA_INICIADA de verdad -- a partir
  // de ahí una reconexión ya debe usar JOIN_LOBBY como siempre (la sala ya
  // no está en lobby). false de nuevo al arrancar cualquier conexión nueva
  // (ver iniciarConexionConMensaje()), nunca durante un simple reintento.
  bool enPartida_ = false;
  bool conectadoAlgunaVez_ = false;
  bool reconectando_ = false;
  bool esperandoConfirmacionTrasReconectar_ = false;  // ver connected(), no basta con el handshake TCP
  bool desconexionEsperada_ = false;  // LEAVE/SAVE_AND_EXIT: cierre a propósito, no una caída
  int segundosReconexionRestantes_ = 0;
  QElapsedTimer relojReconexion_;  // reloj de pared real, ver intentarReconexionAhora()
  QTimer timerReintento_;
  QTimer timerVigilancia_;             ///< Ver vigilarConexion().
  QElapsedTimer ultimaActividad_;      ///< Último mensaje recibido del servidor.
  QElapsedTimer ultimaVigilancia_;     ///< Última vez que corrió vigilarConexion() (detecta paradas del bucle de eventos).
  bool latidoVisto_ = false;           ///< Esta conexión ya recibió algún LATIDO.
  QByteArray buffer_;
  bool esperandoHeader_ = true;
  uint32_t longitudEsperada_ = 0;
  SocketRed socket_;

  int plazoVotoMs_ = 0;
  int manosDisputadasFinal_ = 0;
  QString mejorManoFinal_;
  QString mejorManoJugadorFinal_;
  QString eliminacionesFinalCsv_;
  QVariantMap estadisticasCuenta_;
  QVariantMap temporada_;     ///< Ver consultarTemporada().
  QVariantMap loadoutMarco_;  ///< Fase 5 del sistema de progresión -- ver consultarLoadout().
  QVariantMap perfilJugador_;  ///< Perfil de OTRA cuenta -- ver el comentario del Q_PROPERTY.
  /// Fotos de avatar cacheadas por accountId ({"base64":..., "hash":...}) --
  /// ver consultarFotoPerfil()/fotoBase64Cacheada(). No es una Q_PROPERTY:
  /// es un mapa por cuenta, no un dato propio único.
  QHash<int, QVariantMap> fotosCache_;
  int fotosCambios_ = 0;  ///< Ver la Q_PROPERTY fotosCambios.
  bool esEspectador_ = false;  ///< Ver la Q_PROPERTY esEspectador.
  bool escenaOcupada_ = false;
  QList<std::function<void()>> pendientes_;  ///< Respuestas a la espera -- ver entregar().
  QTimer timerPendientes_;                   ///< Las reparte, una por fotograma.
  QTimer topeEscena_;                        ///< Por si nadie avisa de que terminó.
  QHash<int, int> ultimaConsultaCuenta_;  ///< Por tipo de mensaje -- ver consultarCuenta().
  int ultimaBusqueda_ = 0;                ///< Ver buscarJugadores().
  QSet<int> fotosPendientes_;  ///< Cuentas con una petición de foto en vuelo.
  /// Caché de la foto de MESA por accountId, mismo formato que fotosCache_.
  QHash<int, QVariantMap> fotosMesaCache_;
  QSet<int> fotosMesaPendientes_;
  /// Miniaturas de cada preset de mesa, por miniaturaClave(). Mismo formato.
  QHash<QString, QVariantMap> miniaturasMesaCache_;
  QSet<QString> miniaturasMesaPendientes_;

  void marcarEspectador(bool valor) {
    if (esEspectador_ == valor) return;
    esEspectador_ = valor;
    emit esEspectadorCambio();
  }

  // ── Social: socket de presencia ──────────────────────────────────────
  // Conexión persistente SEPARADA de socket_ (la de sala/partida) -- ver conectarPresencia().
  // presenciaConectada_ cubre también "conectando ahora mismo"; presenciaLista_, que el
  // servidor ya la ha aceptado.
  SocketRed presenciaSocket_;
  bool presenciaConectada_ = false;
  bool presenciaLista_ = false;
  bool latidoContestado_ = false;  ///< Este servidor contesta a los latidos.
  int vueltasSinPresencia_ = 0;
  QString presenciaHost_;  ///< Vacío = no hay presencia que mantener.
  quint16 presenciaPuerto_ = 0;
  QString actividad_;
  int ordenPresencia_ = 0;  ///< Ordena los avisos de estado y las peticiones de lista.
  QHash<int, QPair<int, QString>> avisosPresencia_;  ///< Último aviso por cuenta.
  QTimer timerPresencia_;
  QTimer esperaLatido_;
  bool presenciaSenalesConectadas_ = false;  // connect() de presenciaSocket_ solo una vez
  QByteArray bufferPresencia_;  ///< Framer de MENSAJE_DIRECTO_ENTRANTE/INVITACION_SALA_ENTRANTE.
};
