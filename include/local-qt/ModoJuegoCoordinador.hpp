/**
 * @file ModoJuegoCoordinador.hpp
 * @brief Reasigna "redcliente" entre NetworkClient y LocalGameClient, y mantiene la identidad cacheada.
 */
#pragma once

#include <QDateTime>
#include <QGuiApplication>
#include <QObject>
#include <QQmlContext>
#include <QSettings>

#include "../net-qt/NetworkClient.hpp"
#include "LocalGameClient.hpp"
#include "LocalGameObserver.hpp"

/**
 * @brief Une los dos clientes: el de red y el local. Dos responsabilidades,
 * las dos de "pegamento", ninguna de las cuales encaja dentro de ninguno de
 * los dos clientes (que no se conocen entre sí a propósito):
 *
 *  1. **Reasignar el context property "redcliente"** -- QML decide cuándo
 *     (p. ej. "Jugar" en Torneos > Solitario) llamando a
 *     activarModoLocal()/activarModoRed(). Confirmado en un proyecto Qt
 *     aislado (docs/plan-modo-offline.md sección 6) que reasignar un
 *     context property en caliente se propaga de inmediato a cualquier
 *     binding/Connections que lo use, incluso dentro del mismo bloque de JS
 *     que hizo la reasignación -- por eso "modoJuego.activarModoLocal();
 *     redcliente.iniciarPartidaLocal(...)" en dos líneas seguidas ya usa el
 *     objeto nuevo en la segunda línea.
 *
 *  2. **Cachear la identidad de la cuenta** en LocalGameClient cada vez que
 *     el servidor manda datos frescos. Se hace aquí, en C++, y no en QML, a
 *     propósito: así no hay ningún camino por el que un handler nuevo de
 *     Main.qml se olvide de cachear. LocalGameClient es quien persiste
 *     (QSettings) y quien expone los datos a QML -- ver sus Q_PROPERTY.
 */
class ModoJuegoCoordinador : public QObject {
  Q_OBJECT
  // Inicio necesita saber si hay cuenta cacheada ANTES de decidir nada, y
  // en ese momento "redcliente" todavía es el NetworkClient -- por eso se
  // consultan aquí (este objeto está siempre disponible como "modoJuego",
  // pase lo que pase con el swap) y no en LocalGameClient. Q_PROPERTY con
  // NOTIFY, no Q_INVOKABLE: un binding sobre una función suelta no se
  // refrescaría al iniciar/cerrar sesión.
  Q_PROPERTY(bool hayIdentidadCacheada READ hayIdentidadCacheada NOTIFY identidadCacheadaCambio)
  Q_PROPERTY(QString usernameCacheado READ usernameCacheado NOTIFY identidadCacheadaCambio)
  Q_PROPERTY(int accountIdCacheado READ accountIdCacheado NOTIFY identidadCacheadaCambio)
  // XP ganado sin conexión, pendiente de entregar. Se consulta aquí y no en
  // "redcliente" porque hay que leerlo justo cuando redcliente es el
  // NetworkClient (al iniciar sesión), mientras que el dato vive en el
  // cliente local. Ver LocalGameClient::xpOfflinePendiente().
  Q_PROPERTY(int xpOfflinePendiente READ xpOfflinePendiente NOTIFY xpOfflinePendienteCambio)
  // Victoria básica/logros/contador ganados sin conexión -- mismo motivo
  // que xpOfflinePendiente de arriba. Ver AccountManager::
  // sincronizarProgresoOffline().
  Q_PROPERTY(bool ganoPartidaPendienteOffline READ ganoPartidaPendienteOffline
                 NOTIFY ganoPartidaPendienteOfflineCambio)
  Q_PROPERTY(QStringList logrosPendientesOffline READ logrosPendientesOffline
                 NOTIFY logrosPendientesOfflineCambio)
  Q_PROPERTY(int boteSinShowdownPendienteOffline READ boteSinShowdownPendienteOffline
                 NOTIFY boteSinShowdownPendienteOfflineCambio)

 public:
  ModoJuegoCoordinador(QQmlContext* contexto, NetworkClient* clienteRed,
                       LocalGameClient* clienteLocal, QObject* parent = nullptr)
      : QObject(parent), contexto_(contexto), clienteRed_(clienteRed), clienteLocal_(clienteLocal) {
    if (qGuiApp) {
      connect(qGuiApp, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState estado) {
        if (estado == Qt::ApplicationActive) clienteRed_->vigilarPresencia();
      });
    }
    // Estadísticas/loadout: se cachean en cuanto el servidor los manda.
    connect(clienteRed_, &NetworkClient::estadisticasCuentaCambiaron, this, [this]() {
      clienteLocal_->cachearIdentidad(usernameSesion_, clienteRed_->estadisticasCuenta(), {});
    });
    connect(clienteRed_, &NetworkClient::loadoutMarcoCambiaron, this, [this]() {
      clienteLocal_->cachearIdentidad(usernameSesion_, {}, clienteRed_->loadoutMarco());
    });
    // Logros y catálogo de tienda viajan como ARGUMENTO de su señal, no
    // como Q_PROPERTY -- se cachean tal cual llegan. La pestaña Logros es
    // accesible sin conexión, y el catálogo hace falta para resolver el
    // nombre/rareza de un título.
    connect(clienteRed_, &NetworkClient::logrosActualizados, this,
            [this](QVariantList logros) { clienteLocal_->cachearLogros(logros); });
    connect(clienteRed_, &NetworkClient::tiendaActualizada, this,
            [this](QVariantList tienda) { clienteLocal_->cachearTienda(tienda); });
    connect(clienteRed_, &NetworkClient::temporadaCambio, this,
            [this]() { clienteLocal_->cachearTemporada(clienteRed_->temporada()); });
    // El username no tiene getter en NetworkClient -- llega por estas dos
    // señales al autenticarse (y por nombreAsignado si el servidor lo
    // sanea). Se recuerda aquí para acompañar a los dos mapas de arriba.
    connect(clienteRed_, &NetworkClient::loginOk, this,
            [this](int id, QString username, QString) { recordarCuenta(id, username); });
    connect(clienteRed_, &NetworkClient::registroOk, this,
            [this](int id, QString username, QString) { recordarCuenta(id, username); });
    // Las fotos propias, para las partidas locales. La de cada tipo llega por su cuenta: la que
    // todavía no haya contestado el servidor se deja como estaba.
    connect(clienteRed_, &NetworkClient::fotoPerfilActualizada, this, [this](int id) {
      if (id != accountIdSesion_ || id <= 0) return;
      clienteLocal_->cachearFotos(
          id, clienteRed_->tieneFotoPedida(id, false) ? clienteRed_->fotoBase64Cacheada(id) : clienteLocal_->fotoBase64Cacheada(id),
          clienteRed_->tieneFotoPedida(id, true) ? clienteRed_->fotoMesaBase64Cacheada(id) : clienteLocal_->fotoMesaBase64Cacheada(id));
    });
    connect(clienteRed_, &NetworkClient::nombreAsignado, this,
            [this](QString nombre) { recordarUsername(nombre); });
    // Cerrar sesión borra la identidad cacheada: sin esto se podría seguir
    // jugando sin conexión como una cuenta de la que ya te saliste a
    // propósito (y viéndole las estadísticas), en un equipo compartido.
    connect(clienteRed_, &NetworkClient::logoutOk, this, [this]() { olvidarIdentidad(); });
    // Reemitir hacia QML: el dato vive en el cliente local pero se consulta
    // a través de este objeto (ver la Q_PROPERTY de arriba).
    connect(clienteLocal_, &LocalGameClient::xpOfflinePendienteCambio, this,
            &ModoJuegoCoordinador::xpOfflinePendienteCambio);
    connect(clienteLocal_, &LocalGameClient::ganoPartidaPendienteOfflineCambio, this,
            &ModoJuegoCoordinador::ganoPartidaPendienteOfflineCambio);
    connect(clienteLocal_, &LocalGameClient::logrosPendientesOfflineCambio, this,
            &ModoJuegoCoordinador::logrosPendientesOfflineCambio);
    connect(clienteLocal_, &LocalGameClient::boteSinShowdownPendienteOfflineCambio, this,
            &ModoJuegoCoordinador::boteSinShowdownPendienteOfflineCambio);
  }

  /// Pausas del motor LOCAL para las animaciones de la mesa (Ajustes > Animaciones). Global: vale
  /// para la partida local que arranque a continuación, antes de que `redcliente` sea el cliente local.
  Q_INVOKABLE void setPausasAnimacion(bool activas) { LocalGameObserver::setPausasActivas(activas); }

  /// Qué están viendo los amigos que haces. Aquí y no en "redcliente": durante un reto ese es el
  /// cliente local, y la presencia la sigue llevando el de red.
  Q_INVOKABLE void setActividad(const QString& actividad) { clienteRed_->setActividadPresencia(actividad); }

  /// Ver NetworkClient::setEscenaOcupada().
  Q_INVOKABLE void setEscenaOcupada(bool ocupada) { clienteRed_->setEscenaOcupada(ocupada); }

  Q_INVOKABLE void activarModoLocal() {
    contexto_->setContextProperty("redcliente", clienteLocal_);
    // Reanunciar la identidad cacheada DESPUÉS del swap: los
    // Connections de QML tienen que estar ya reapuntados a clienteLocal_
    // para oír estas señales. En cola (no directo) a propósito, para no
    // depender de que la re-vinculación de los Connections termine dentro
    // de la propia llamada a setContextProperty(). Ver
    // LocalGameClient::reemitirIdentidad() para qué arregla esto.
    QMetaObject::invokeMethod(
        clienteLocal_, [this] { clienteLocal_->reemitirIdentidad(); }, Qt::QueuedConnection);
  }

  Q_INVOKABLE void activarModoRed() {
    contexto_->setContextProperty("redcliente", clienteRed_);
  }

  bool hayIdentidadCacheada() const { return clienteLocal_->hayIdentidadCacheada(); }
  QString usernameCacheado() const { return clienteLocal_->usernameCacheado(); }
  int accountIdCacheado() const { return clienteLocal_->accountIdCacheado(); }
  int xpOfflinePendiente() const { return clienteLocal_->xpOfflinePendiente(); }
  bool ganoPartidaPendienteOffline() const { return clienteLocal_->ganoPartidaPendienteOffline(); }
  QStringList logrosPendientesOffline() const { return clienteLocal_->logrosPendientesOffline(); }
  int boteSinShowdownPendienteOffline() const {
    return clienteLocal_->boteSinShowdownPendienteOffline();
  }

  /// ¿Hay una partida guardada de este reto? Se consulta aquí (no en
  /// "redcliente") porque hace falta ANTES de decidir a qué cliente pasar.
  Q_INVOKABLE bool hayRetoGuardado(const QString& codigo) const {
    return clienteLocal_->hayRetoGuardado(codigo);
  }

  /// Manos mostradas pendientes ("Pareja:3,Full House:1") y su confirmación.
  Q_INVOKABLE QString manosMostradasPendientesOffline() const {
    return clienteLocal_->manosMostradasPendientesOffline();
  }
  Q_INVOKABLE void confirmarManosMostradasSincronizadas(const QString& enviado) {
    clienteLocal_->confirmarManosMostradasSincronizadas(enviado);
  }

  /// Lo llama QML cuando el servidor confirma cuánto XP offline acreditó.
  Q_INVOKABLE void confirmarXpOfflineSincronizado(int acreditado) {
    clienteLocal_->confirmarXpOfflineSincronizado(acreditado);
  }

  /// Lo llama QML cuando el servidor confirma qué progreso offline acreditó.
  Q_INVOKABLE void confirmarProgresoOfflineSincronizado(const QStringList& logrosDesbloqueados,
                                                        int boteSinShowdownAcreditado) {
    clienteLocal_->confirmarProgresoOfflineSincronizado(logrosDesbloqueados, boteSinShowdownAcreditado);
  }

 signals:
  void identidadCacheadaCambio();
  void xpOfflinePendienteCambio();
  void ganoPartidaPendienteOfflineCambio();
  void logrosPendientesOfflineCambio();
  void boteSinShowdownPendienteOfflineCambio();

 private:
  void recordarCuenta(int accountId, const QString& username) {
    accountIdSesion_ = accountId;
    // Otra cuenta: sus fotos llegan enseguida; mientras, que no salgan las de la anterior.
    const bool conocida = accountId == clienteLocal_->accountIdCacheado();
    if (!conocida) clienteLocal_->cachearFotos(accountId, QString(), QString());
    recordarUsername(username);
    if (conocida) sembrar(accountId);
  }

  /// Entra con lo último que se vio en este dispositivo; el servidor lo pone al día enseguida.
  void sembrar(int accountId) {
    QVariantMap temporada = clienteLocal_->temporadaCacheada();
    if (temporada.value("termina").toDouble() < QDateTime::currentSecsSinceEpoch()) temporada.clear();
    if (!temporada.isEmpty()) temporada["sin_ver"] = 0;  // el final se abre solo con el dato fresco
    clienteRed_->sembrarFoto(accountId, false, clienteLocal_->fotoBase64Cacheada(accountId));
    clienteRed_->sembrarFoto(accountId, true, clienteLocal_->fotoMesaBase64Cacheada(accountId));
    clienteRed_->sembrarCuenta(clienteLocal_->estadisticasCuenta(), clienteLocal_->loadoutMarco(), temporada,
                               clienteLocal_->logrosCacheados(), clienteLocal_->tiendaCacheada());
  }

  void recordarUsername(const QString& username) {
    if (username.isEmpty() || username == usernameSesion_) return;
    usernameSesion_ = username;
    clienteLocal_->cachearIdentidad(usernameSesion_, {}, {});
    emit identidadCacheadaCambio();
  }

  void olvidarIdentidad() {
    usernameSesion_.clear();
    accountIdSesion_ = 0;
    QSettings ajustes;
    ajustes.remove("offline/username");
    ajustes.remove("offline/accountId");
    ajustes.remove("offline/estadisticasCuenta");
    ajustes.remove("offline/loadoutMarco");
    ajustes.remove("offline/temporada");
    ajustes.remove("offline/tienda");
    ajustes.remove("offline/logros");
    clienteLocal_->olvidarIdentidadCacheada();
    emit identidadCacheadaCambio();
  }

  QQmlContext* contexto_;         ///< No poseído.
  NetworkClient* clienteRed_;     ///< No poseído -- el de main.cpp.
  LocalGameClient* clienteLocal_; ///< No poseído -- el de main.cpp.
  int accountIdSesion_ = 0;
  QString usernameSesion_;        ///< Última identidad autenticada de ESTA ejecución.
};
