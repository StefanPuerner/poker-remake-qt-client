/**
 * HerramientasDev.hpp
 * --------------------
 * Opciones de línea de órdenes para desarrollar y revisar la interfaz sin servidor
 * ni manos: las comparten los dos clientes. No las usa quien juega.
 *
 *   --demo-local             partida sin conexión que se juega sola
 *   --demo-sin-voto          deja abiertas las decisiones de fin de mano
 *   --demo-manual            no juega por ti: se queda en tu turno
 *   --demo-bots N            rivales de la demo (3 por defecto)
 *   --llamar FN              llama a una función de Main.qml al arrancar
 *   --fijar NOMBRE=VALOR     propiedad inicial de Main.qml (repetible)
 *   --captura RUTA [--retraso-captura MS]   guarda un PNG de la ventana y sale
 *   --serie DIR --cada MS --n N   guarda N capturas (una cada MS) en DIR y sale
 *   --tam ANCHOxALTO         tamaño de la ventana
 *   --paso MS:ACCION:DATO    a los MS de arrancar (repetible):
 *                              toca:X,Y | arrastra:X1,Y1,X2,Y2 | pon:NOMBRE=VALOR |
 *                              llama:FN[=TEXTO] | tecla:TEXTO | foto:RUTA
 */
#pragma once

#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QImage>
#include <QKeyEvent>
#include <QKeySequence>
#include <QMouseEvent>
#include <QPointingDevice>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QTimer>
#include <QVariantMap>
#include <memory>

namespace dev {

/// "true"/"false", número o texto.
inline QVariant valorDe(const QString& t) {
  if (t == "true") return true;
  if (t == "false") return false;
  bool ok = false;
  const int entero = t.toInt(&ok);
  if (ok) return entero;
  const double real = t.toDouble(&ok);
  if (ok) return real;
  return t;
}

inline void enviarRaton(QQuickWindow* v, QEvent::Type tipo, QPointF p, bool abajo) {
  QMouseEvent e(tipo, p, v->mapToGlobal(p), tipo == QEvent::MouseMove ? Qt::NoButton : Qt::LeftButton,
                abajo ? Qt::LeftButton : Qt::NoButton, Qt::NoModifier, QPointingDevice::primaryPointingDevice());
  // Sin marca de tiempo, un Flickable no reconoce el arrastre.
  static QElapsedTimer reloj;
  if (!reloj.isValid()) reloj.start();
  e.setTimestamp(quint64(reloj.elapsed()) + 1);
  QCoreApplication::sendEvent(v, &e);
}

class HerramientasDev {
 public:
  explicit HerramientasDev(const QStringList& args) {
    for (int i = 1; i < args.size(); ++i) {
      const QString& a = args[i];
      const bool hay = i + 1 < args.size();
      if (a == "--demo-local") demoLocal_ = true;
      else if (a == "--demo-sin-voto") props_["demoNoVota"] = true;
      else if (a == "--demo-manual") props_["demoManual"] = true;
      else if (!hay) continue;
      else if (a == "--demo-bots") props_["demoBots"] = args[++i].toInt();
      else if (a == "--llamar") llamar_ = args[++i];
      else if (a == "--fijar") {
        const QString par = args[++i];
        props_[par.section('=', 0, 0)] = valorDe(par.section('=', 1));
      }
      else if (a == "--captura") captura_ = args[++i];
      else if (a == "--retraso-captura") retraso_ = args[++i].toInt();
      else if (a == "--serie") serie_ = args[++i];
      else if (a == "--cada") cada_ = args[++i].toInt();
      else if (a == "--n") n_ = args[++i].toInt();
      else if (a == "--paso") pasos_ << args[++i];
      else if (a == "--tam") {
        const QStringList wh = args[++i].split('x');
        if (wh.size() == 2 && wh[0].toInt() > 0 && wh[1].toInt() > 0) {
          props_["width"] = wh[0].toInt();
          props_["height"] = wh[1].toInt();
        }
      }
    }
    if (demoLocal_) props_["demoAuto"] = true;
  }

  /// Antes de cargar el QML.
  const QVariantMap& propiedadesIniciales() const { return props_; }

  /// Después de cargar el QML.
  void aplicar(QQmlApplicationEngine& engine) const {
    if (engine.rootObjects().isEmpty()) return;
    QObject* raiz = engine.rootObjects().first();
    if (demoLocal_) llamarA(raiz, 300, "iniciarDemoLocal");
    if (!llamar_.isEmpty()) llamarA(raiz, 300, llamar_);
    auto* v = qobject_cast<QQuickWindow*>(raiz);
    if (!v) return;
    for (const QString& paso : pasos_)
      QTimer::singleShot(paso.section(':', 0, 0).toInt(), v,
                         [v, accion = paso.section(':', 1, 1), dato = paso.section(':', 2)]() { hacer(v, accion, dato); });
    if (!captura_.isEmpty())
      // exit() y no quit(): en el móvil quit() pasa por onClosing, que no deja cerrar.
      QTimer::singleShot(retraso_, v, [v, ruta = captura_]() { QCoreApplication::exit(foto(v, ruta) ? 0 : 1); });
    if (!serie_.isEmpty()) {
      QDir().mkpath(serie_);
      auto* reloj = new QTimer(v);
      auto contador = std::make_shared<int>(0);
      QObject::connect(reloj, &QTimer::timeout, v, [v, contador, dir = serie_, n = n_]() {
        foto(v, QString("%1/f_%2.png").arg(dir).arg(*contador, 3, 10, QChar('0')));
        if (++(*contador) >= n) QCoreApplication::exit(0);
      });
      reloj->start(cada_);
    }
  }

 private:
  static bool foto(QQuickWindow* v, const QString& ruta) {
    const QImage img = v->grabWindow();
    return !img.isNull() && img.save(ruta);
  }
  static void llamarA(QObject* raiz, int ms, const QString& fn) {
    QTimer::singleShot(ms, raiz, [raiz, fn]() { QMetaObject::invokeMethod(raiz, fn.toUtf8().constData()); });
  }
  static void hacer(QQuickWindow* v, const QString& accion, const QString& dato) {
    const QStringList c = dato.split(',');
    if (accion == "toca" && c.size() >= 2) {
      const QPointF p(c[0].toDouble(), c[1].toDouble());
      enviarRaton(v, QEvent::MouseButtonPress, p, true);
      // Tercer dato: cuánto se mantiene apretado (para ver el estado hundido).
      QTimer::singleShot(c.size() > 2 ? c[2].toInt() : 60, v, [v, p]() { enviarRaton(v, QEvent::MouseButtonRelease, p, false); });
    } else if (accion == "arrastra" && c.size() >= 4) {
      const QPointF a(c[0].toDouble(), c[1].toDouble()), b(c[2].toDouble(), c[3].toDouble());
      enviarRaton(v, QEvent::MouseButtonPress, a, true);
      for (int k = 1; k <= 10; ++k)
        QTimer::singleShot(k * 16, v, [v, a, b, k]() { enviarRaton(v, QEvent::MouseMove, a + (b - a) * k / 10.0, true); });
      QTimer::singleShot(200, v, [v, b]() { enviarRaton(v, QEvent::MouseButtonRelease, b, false); });
    } else if (accion == "pon") {
      v->setProperty(dato.section('=', 0, 0).toUtf8().constData(), valorDe(dato.section('=', 1)));
    } else if (accion == "llama") {
      // llama:FN o llama:FN=TEXTO (un argumento).
      const QByteArray fn = dato.section('=', 0, 0).toUtf8();
      if (dato.contains('=')) QMetaObject::invokeMethod(v, fn.constData(), Q_ARG(QVariant, dato.section('=', 1)));
      else QMetaObject::invokeMethod(v, fn.constData());
    } else if (accion == "tecla") {
      const QKeySequence s(dato);
      if (s.isEmpty()) return;
      const QString texto = dato.size() == 1 ? dato.toLower() : QString();
      QKeyEvent abajo(QEvent::KeyPress, s[0].key(), s[0].keyboardModifiers(), texto);
      QCoreApplication::sendEvent(v, &abajo);
      QKeyEvent arriba(QEvent::KeyRelease, s[0].key(), s[0].keyboardModifiers(), texto);
      QCoreApplication::sendEvent(v, &arriba);
    } else if (accion == "foto") {
      foto(v, dato);
    }
  }

  bool demoLocal_ = false;
  QVariantMap props_;
  QString llamar_, captura_, serie_;
  QStringList pasos_;
  int retraso_ = 5000, cada_ = 1000, n_ = 10;
};

}  // namespace dev
