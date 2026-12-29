// main.cpp (TemporadasTest) — banco de exposición de las temporadas: lote del
// podio, objetos temporales, aura de ganador y mesa, por tema. Sin red ni
// servidor, igual que AvatarTest: no entra en el juego.
//
// Órdenes (todas opcionales):
//   --tema N        pestaña inicial (0 = Temporada 0, 1 = Fuego, 2 = Hielo,
//                   3 = Rayo, 4 = cuarto tema)
//   --captura RUTA  guarda un PNG de la ventana y sale
//   --medir         imprime los fps de cada segundo por la salida de error
//   --mesa-real     empieza con la mesa a tamaño real
//   --desplazar N   baja N px el contenido (para capturar secciones de abajo)
//   --allin N       dispara el all-in desde el asiento N (0..7) al arrancar
//   --puesto N      puesto que se enseña en marco y mesa (0 = ninguno, 1..3)
//   --hornear DIR   escribe en DIR las imágenes que usan los clientes (ver Hornear.qml)
//   --retraso MS    espera MS milisegundos antes de --captura (por defecto 1500)
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QTimer>

#include <iostream>

#include "../DibujosQml.hpp"

int main(int argc, char* argv[]) {
  QGuiApplication app(argc, argv);

  int tema = 0;
  bool medir = false;
  bool mesaReal = false;
  bool alternar = false;
  int allinAsiento = -1;
  int desplazar = 0;
  int puesto = 1;
  QString horno;
  int retrasoCaptura = 1500;
  QString rutaCaptura;
  const QStringList args = QCoreApplication::arguments();
  for (int i = 1; i < args.size(); ++i) {
    if (args[i] == "--tema" && i + 1 < args.size()) {
      tema = args[++i].toInt();
    } else if (args[i] == "--captura" && i + 1 < args.size()) {
      rutaCaptura = args[++i];
    } else if (args[i] == "--medir") {
      medir = true;
    } else if (args[i] == "--mesa-real") {
      mesaReal = true;
    } else if (args[i] == "--allin" && i + 1 < args.size()) {
      allinAsiento = args[++i].toInt();
    } else if (args[i] == "--hornear" && i + 1 < args.size()) {
      horno = args[++i];
    } else if (args[i] == "--puesto" && i + 1 < args.size()) {
      puesto = args[++i].toInt();
    } else if (args[i] == "--alternar") {
      alternar = true;
    } else if (args[i] == "--retraso" && i + 1 < args.size()) {
      retrasoCaptura = args[++i].toInt();
    } else if (args[i] == "--desplazar" && i + 1 < args.size()) {
      desplazar = args[++i].toInt();
    }
  }

  if (!horno.isEmpty()) QQuickWindow::setDefaultAlphaBuffer(true);
  QQmlApplicationEngine motor;
  DibujosQml::registrar(motor);
  motor.rootContext()->setContextProperty("temaInicial", tema);
  motor.rootContext()->setContextProperty("puestoInicial", puesto);
  motor.rootContext()->setContextProperty("medir", medir);
  motor.rootContext()->setContextProperty("mesaRealInicial", mesaReal);
  motor.rootContext()->setContextProperty("desplazamientoInicial", desplazar);
  motor.rootContext()->setContextProperty("destinoHorno", horno);
  motor.loadFromModule("PokerTemporadasTest", horno.isEmpty() ? "Main" : "Hornear");
  if (motor.rootObjects().isEmpty()) {
    std::cerr << "TemporadasTest: no se pudo cargar la ventana\n";
    return 1;
  }

  // --alternar: cambia la mesa a tamaño real a mitad de camino, como el botón,
  // para comprobar que el cambio llega a pintarse.
  if (alternar) {
    QObject* raiz = motor.rootObjects().first();
    QTimer::singleShot(1200, [raiz]() { raiz->setProperty("mesaReal", !raiz->property("mesaReal").toBool()); });
  }

  // --allin N: dispara el efecto all-in desde el asiento N al arrancar (para capturas).
  if (allinAsiento >= 0) {
    QObject* raiz = motor.rootObjects().first();
    QTimer::singleShot(300, [raiz, allinAsiento]() {
      if (QObject* efecto = raiz->findChild<QObject*>("efectoAllIn"))
        QMetaObject::invokeMethod(efecto, "disparar", Q_ARG(QVariant, allinAsiento), Q_ARG(QVariant, QString("allin")));
    });
  }

  if (!rutaCaptura.isEmpty()) {
    auto* ventana = qobject_cast<QQuickWindow*>(motor.rootObjects().first());
    QTimer::singleShot(retrasoCaptura, [ventana, rutaCaptura]() {
      if (ventana) ventana->grabWindow().save(rutaCaptura);
      QCoreApplication::quit();
    });
  }
  return app.exec();
}
