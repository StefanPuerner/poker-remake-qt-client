#pragma once

// Transporte de red del cliente web (Qt for WebAssembly).
//
// Un navegador no puede abrir sockets TCP: QSslSocket no existe aquí. Este
// adaptador ofrece la misma interfaz que NetworkClient usa de QSslSocket
// (connectToHostEncrypted, write, readAll, readyRead, encrypted...) pero
// habla por un WebSocket seguro (wss://) con la pasarela
// scripts/pasarela_web.py, que reenvía los bytes tal cual al servidor TLS.
//
// Por eso NO cambia el enmarcado: cada write() sale como un mensaje binario
// y cada mensaje recibido se acumula en el buffer, y NetworkClient sigue
// leyendo su cabecera de 4 bytes + JSON exactamente igual que en escritorio.
//
// La URL sale de window.POKER_WS (la define la página, ver
// src/client-web/fragmento_cabecera.html).
// Si no está, se usa wss://<host>:PUERTO_PASARELA_WEB/ws.

#include <QAbstractSocket>
#include <QByteArray>
#include <QObject>
#include <QString>
#include <QUrl>
#include <QWebSocket>

#ifdef __EMSCRIPTEN__
#include <emscripten.h>
#endif

class TransporteWeb : public QObject {
  Q_OBJECT

 public:
  // Mismos valores que QSslSocket::PeerVerifyMode: NetworkClient los pasa
  // a setPeerVerifyMode() y aquí no hace nada, porque el navegador ya
  // verifica el certificado contra su CA antes de abrir el WebSocket.
  enum PeerVerifyMode { VerifyNone, QueryPeer, VerifyPeer, AutoVerifyPeer };

  static constexpr quint16 PUERTO_PASARELA_WEB = 8443;

  explicit TransporteWeb(QObject* padre = nullptr) : QObject(padre) {
    connect(&ws_, &QWebSocket::connected, this, &TransporteWeb::encrypted);
    connect(&ws_, &QWebSocket::disconnected, this, &TransporteWeb::disconnected);
    connect(&ws_, &QWebSocket::errorOccurred, this,
            [this](QAbstractSocket::SocketError) { emit errorOccurred(); });
    connect(&ws_, &QWebSocket::binaryMessageReceived, this,
            [this](const QByteArray& datos) {
              buffer_ += datos;
              emit readyRead();
            });
  }

  // host y puerto se ignoran a propósito: la pasarela vive en el mismo
  // origen que la página (o en la URL que la página declare).
  void connectToHostEncrypted(const QString& host, quint16 puerto) {
    ws_.open(QUrl(urlPasarela(host, puerto)));
  }

  void setPeerVerifyMode(PeerVerifyMode) {}
  void abort() { ws_.abort(); }
  void disconnectFromHost() { ws_.close(); }

  QAbstractSocket::SocketState state() const { return ws_.state(); }
  QString errorString() const { return ws_.errorString(); }

  qint64 write(const char* datos, qint64 tamano) {
    if (ws_.state() != QAbstractSocket::ConnectedState) return -1;
    ws_.sendBinaryMessage(QByteArray(datos, tamano));
    return tamano;
  }
  qint64 write(const QByteArray& datos) { return write(datos.constData(), datos.size()); }

  QByteArray readAll() {
    QByteArray todo = buffer_;
    buffer_.clear();
    return todo;
  }

 signals:
  void encrypted();
  void disconnected();
  void errorOccurred();
  void readyRead();

 private:
  static QString urlPasarela(const QString& host, quint16 puerto) {
#ifdef __EMSCRIPTEN__
    // Copia inmediata: emscripten_run_script_string devuelve un buffer que
    // se reutiliza en la siguiente llamada.
    char* valor = emscripten_run_script_string("window.POKER_WS || ''");
    QString url = QString::fromUtf8(valor ? valor : "");
    if (!url.isEmpty()) return url;
#endif
    Q_UNUSED(puerto);
    return QStringLiteral("wss://%1:%2/ws").arg(host).arg(PUERTO_PASARELA_WEB);
  }

  QWebSocket ws_;
  QByteArray buffer_;
};
