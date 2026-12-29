// GaleriaAndroid.hpp -- deja una imagen en la galería del móvil. No vale con escribir en
// QStandardPaths::PicturesLocation: desde Android 11 Qt devuelve ahí la carpeta privada de la
// app (Android/data/...), que no enseñan ni la galería ni el gestor de archivos. La imagen se
// entrega a MediaStore, que desde Android 10 no pide ningún permiso.
#pragma once

#include <QtGlobal>

#ifdef Q_OS_ANDROID

#include <QFile>
#include <QImage>
#include <QJniObject>
#include <QString>
#include <QtCore/qnativeinterface.h>

namespace GaleriaAndroid {

/// Guarda @p imagen como PNG en Imágenes/PokerRemake.
/// @return true solo si está entera y a la vista; false también en Android 9, que pediría permiso.
inline bool guardar(const QImage& imagen, const QString& nombre) {
  if (imagen.isNull() || QNativeInterface::QAndroidApplication::sdkVersion() < 29) return false;
  const QJniObject contexto = QNativeInterface::QAndroidApplication::context();
  const QJniObject galeria =
      contexto.callObjectMethod("getContentResolver", "()Landroid/content/ContentResolver;");
  const QJniObject coleccion = QJniObject::callStaticObjectMethod(
      "android/provider/MediaStore$Images$Media", "getContentUri",
      "(Ljava/lang/String;)Landroid/net/Uri;",
      QJniObject::fromString(QStringLiteral("external_primary")).object<jstring>());
  if (!galeria.isValid() || !coleccion.isValid()) return false;

  const auto poner = [](const QJniObject& ficha, const char* campo, const QString& valor) {
    ficha.callMethod<void>("put", "(Ljava/lang/String;Ljava/lang/String;)V",
                           QJniObject::fromString(QLatin1String(campo)).object<jstring>(),
                           QJniObject::fromString(valor).object<jstring>());
  };
  const auto ponerPendiente = [](const QJniObject& ficha, jint pendiente) {
    const QJniObject valor = QJniObject::callStaticObjectMethod(
        "java/lang/Integer", "valueOf", "(I)Ljava/lang/Integer;", pendiente);
    ficha.callMethod<void>("put", "(Ljava/lang/String;Ljava/lang/Integer;)V",
                           QJniObject::fromString(QStringLiteral("is_pending")).object<jstring>(),
                           valor.object());
  };
  // Mientras está pendiente no la ve nadie más: así no aparece a medio escribir.
  const QJniObject ficha("android/content/ContentValues");
  poner(ficha, "_display_name", nombre + QStringLiteral(".png"));
  poner(ficha, "mime_type", QStringLiteral("image/png"));
  poner(ficha, "relative_path", QStringLiteral("Pictures/PokerRemake"));
  ponerPendiente(ficha, 1);
  const QJniObject destino = galeria.callObjectMethod(
      "insert", "(Landroid/net/Uri;Landroid/content/ContentValues;)Landroid/net/Uri;",
      coleccion.object(), ficha.object());
  if (!destino.isValid()) return false;

  bool escrita = false;
  const QJniObject descriptor = galeria.callObjectMethod(
      "openFileDescriptor",
      "(Landroid/net/Uri;Ljava/lang/String;)Landroid/os/ParcelFileDescriptor;",
      destino.object(), QJniObject::fromString(QStringLiteral("w")).object<jstring>());
  if (descriptor.isValid()) {
    QFile fichero;
    if (fichero.open(descriptor.callMethod<jint>("detachFd"), QIODevice::WriteOnly,
                     QFileDevice::AutoCloseHandle)) {
      escrita = imagen.save(&fichero, "PNG") && fichero.flush();
      fichero.close();
    }
  }
  if (escrita) {
    const QJniObject lista("android/content/ContentValues");
    ponerPendiente(lista, 0);
    escrita = galeria.callMethod<jint>("update",
                                       "(Landroid/net/Uri;Landroid/content/ContentValues;"
                                       "Ljava/lang/String;[Ljava/lang/String;)I",
                                       destino.object(), lista.object(), jstring(nullptr),
                                       jobjectArray(nullptr)) == 1;
  }
  if (!escrita)
    galeria.callMethod<jint>("delete",
                             "(Landroid/net/Uri;Ljava/lang/String;[Ljava/lang/String;)I",
                             destino.object(), jstring(nullptr), jobjectArray(nullptr));
  return escrita;
}

}  // namespace GaleriaAndroid

#endif  // Q_OS_ANDROID
