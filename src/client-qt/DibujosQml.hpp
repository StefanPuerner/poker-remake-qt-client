/**
 * DibujosQml.hpp
 * --------------
 * Los dibujos pequeños de la interfaz (palos, ficha y trébol) servidos como imagen:
 *   image://dibujos/palo/S/161c18 | image://dibujos/ficha/d9a44c | image://dibujos/trebol/d9a44c
 *
 * Antes eran Canvas de QML, y un Canvas se pinta DESPUÉS del fotograma en el que
 * aparece: la carta salía sin su palo y la ficha en blanco durante un instante (en un
 * móvil se notaba como un parpadeo en cada reparto), y además se repintaba por CPU
 * cada vez que cambiaba de tamaño. Una Image con proveedor está lista en el mismo
 * fotograma y Qt comparte la textura entre todas las iguales.
 *
 * La forma sigue sin depender de ninguna fuente instalada (ver PaloIcono.qml).
 */
#pragma once

#include <QColor>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QStringList>
#include <algorithm>

class DibujosQml : public QQuickImageProvider {
 public:
  DibujosQml() : QQuickImageProvider(QQuickImageProvider::Image) {}

  static void registrar(QQmlEngine& motor) { motor.addImageProvider("dibujos", new DibujosQml); }

  QImage requestImage(const QString& id, QSize* tam, const QSize& pedido) override {
    const QStringList partes = id.split('/');
    const int lado = std::clamp(std::max(pedido.width(), pedido.height()), 1, 1024);
    if (tam) *tam = QSize(lado, lado);
    QImage img(lado, lado, QImage::Format_ARGB32_Premultiplied);
    img.fill(Qt::transparent);
    QPainter p(&img);
    p.setRenderHint(QPainter::Antialiasing);
    p.setPen(Qt::NoPen);
    p.setBrush(QColor("#" + partes.last()));
    p.scale(lado, lado);  // todo lo de abajo, en un cuadrado de 1x1
    if (partes.first() == "palo" && partes.size() == 3) p.drawPath(palo(partes[1]));
    else if (partes.first() == "trebol") p.drawPath(trebol());
    else if (partes.first() == "ficha") ficha(p);
    return img;
  }

 private:
  static void circulo(QPainterPath& c, double x, double y, double r) { c.addEllipse(QPointF(x, y), r, r); }

  static QPainterPath palo(const QString& letra) {
    QPainterPath c;
    c.setFillRule(Qt::WindingFill);
    if (letra == "D") {
      c.moveTo(0.5, 0);
      c.quadTo(0.62, 0.32, 0.86, 0.5);
      c.quadTo(0.62, 0.68, 0.5, 1);
      c.quadTo(0.38, 0.68, 0.14, 0.5);
      c.quadTo(0.38, 0.32, 0.5, 0);
    } else if (letra == "H") {
      c.moveTo(0.5, 1);
      c.cubicTo(0.15, 0.75, 0, 0.5, 0, 0.3);
      c.cubicTo(0, 0.05, 0.3, -0.05, 0.5, 0.2);
      c.cubicTo(0.7, -0.05, 1, 0.05, 1, 0.3);
      c.cubicTo(1, 0.5, 0.85, 0.75, 0.5, 1);
    } else if (letra == "S") {
      c.moveTo(0.5, 0);
      c.cubicTo(0.85, 0.35, 1, 0.5, 1, 0.68);
      c.cubicTo(1, 0.9, 0.75, 0.95, 0.58, 0.8);
      c.cubicTo(0.62, 0.92, 0.68, 1, 0.78, 1);
      c.lineTo(0.22, 1);
      c.cubicTo(0.32, 1, 0.38, 0.92, 0.42, 0.8);
      c.cubicTo(0.25, 0.95, 0, 0.9, 0, 0.68);
      c.cubicTo(0, 0.5, 0.15, 0.35, 0.5, 0);
    } else if (letra == "C") {
      circulo(c, 0.5, 0.28, 0.22);
      circulo(c, 0.26, 0.55, 0.22);
      circulo(c, 0.74, 0.55, 0.22);
      QPainterPath tallo;
      tallo.moveTo(0.58, 0.75);
      tallo.cubicTo(0.62, 0.88, 0.68, 0.97, 0.78, 1);
      tallo.lineTo(0.22, 1);
      tallo.cubicTo(0.32, 0.97, 0.38, 0.88, 0.42, 0.75);
      tallo.lineTo(0.5, 0.45);
      tallo.closeSubpath();
      return c.united(tallo);
    }
    // Otra letra: nada, en vez de un palo cualquiera que parecería un dato válido.
    return c;
  }

  /// La moneda de la tienda: tres hojas y un tallo corto.
  static QPainterPath trebol() {
    const double y = 0.44, r = 0.20, d = r * 0.85;
    QPainterPath hojas, tallo;
    hojas.setFillRule(Qt::WindingFill);
    circulo(hojas, 0.5, y - d, r);
    circulo(hojas, 0.5 - d * 0.87, y + d * 0.5, r);
    circulo(hojas, 0.5 + d * 0.87, y + d * 0.5, r);
    tallo.moveTo(0.42, y + r * 0.35);
    tallo.lineTo(0.58, y + r * 0.35);
    tallo.lineTo(0.55, 0.90);
    tallo.lineTo(0.45, 0.90);
    tallo.closeSubpath();
    return hojas.united(tallo);
  }

  /// Disco con el anillo y las ocho muescas del canto recortados: un solo color.
  static void ficha(QPainter& p) {
    p.drawEllipse(QPointF(0.5, 0.5), 0.5, 0.5);
    p.setCompositionMode(QPainter::CompositionMode_DestinationOut);
    p.setBrush(Qt::NoBrush);
    p.setPen(QPen(Qt::black, 0.07));
    p.drawEllipse(QPointF(0.5, 0.5), 0.35, 0.35);
    p.translate(0.5, 0.5);
    for (int i = 0; i < 8; ++i) {
      p.fillRect(QRectF(0.5 - 0.17 * 0.55, -0.08, 0.17, 0.16), Qt::black);
      p.rotate(45);
    }
  }
};
