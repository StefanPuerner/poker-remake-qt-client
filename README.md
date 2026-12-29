# PokerRemake

<p align="center">
  <img src="assets/screenshots/inicio.jpg" width="820" alt="Inicio de PokerRemake: cuatro cartas para elegir modo, racha diaria, reto del día y amigos en línea">
</p>

Texas Hold'em para jugar con amigos contra un servidor propio o, sin conexión,
contra bots. Clientes para Windows, Linux y Android, hechos con Qt Quick.

Este repo trae **los dos clientes**, escritorio y móvil, y todo lo necesario para
compilarlos, incluido el motor de juego. **No incluye el servidor**, que es privado.

> El código de este repo va por delante de la última versión publicada: las capturas y
> parte de lo que se cuenta aquí (el diseño nuevo, las temporadas, recuperar la
> contraseña) llegarán con la próxima. Lo que trae cada una está en su
> [Release](https://github.com/StefanPuerner/poker-remake-qt-client/releases).

## Capturas

<table>
<tr>
<td width="50%"><img src="assets/screenshots/mesa_escritorio.jpg" alt="Mesa en escritorio, en tu turno"><br><sub>Escritorio: tu turno, con el panel de jugada y atajos de teclado</sub></td>
<td width="50%"><img src="assets/screenshots/mesa_movil.jpg" alt="Final de una mano en el móvil"><br><sub>Móvil: final de una mano, con la jugada ganadora iluminada</sub></td>
</tr>
<tr>
<td width="50%"><img src="assets/screenshots/temporada.jpg" alt="Vitrina de la Temporada del Hielo"><br><sub>Vitrina de temporada: todos los premios y cómo se ganan</sub></td>
<td width="50%"><img src="assets/screenshots/tienda.jpg" alt="Tienda de cosméticos"><br><sub>Tienda: cada pieza, probada en tu propio marco</sub></td>
</tr>
<tr>
<td width="50%"><img src="assets/screenshots/ranking.jpg" alt="Ranking con podio"><br><sub>Ranking de la temporada, con podio</sub></td>
<td width="50%"><img src="assets/screenshots/retos.jpg" alt="Retos en solitario"><br><sub>Retos: escalera, reto del día y racha</sub></td>
</tr>
</table>

## Qué incluye

- **Mesas** de hasta 9, públicas o privadas con código, con bots en los asientos
  libres si quieres. Eliges ciegas, saldo, tipo de límite, recompra y duración; puedes
  entrar con la partida empezada, observar sin sentarte, y guardar y continuar otro día.
- **Sin conexión**: partidas contra bots y retos aunque no haya servidor, con tu cuenta
  o como invitado. La experiencia ganada se suma al volver a conectar.
- **Retos**: una escalera de cinco desafíos contra bots, un reto distinto cada día y una
  racha diaria con recompensa.
- **Temporadas**: clasificación propia, escalera propia y premios que no se repiten,
  todos a la vista en una vitrina que explica cómo se gana cada uno.
- **Progresión y cosméticos**: nivel, Tréboles (la moneda del juego, que no se
  compra con dinero), logros con títulos, y una tienda de marcos, efectos, tapetes y reversos.
  También puedes usar tu propia foto de perfil y de tapete.
- **Social**: amigos, chat directo, invitaciones, perfil público y qué está haciendo
  cada uno en ese momento.
- **Cuenta** recuperable con un código, sin dar un correo.
- **Bots con tres dificultades** y carácter propio. Hay además un interruptor
  experimental, «Bots con IA», que solo tiene efecto si el servidor lo tiene configurado.
- Seis temas visuales y tres idiomas: español, inglés y alemán.

Los dos clientes hacen lo mismo:

- **`PokerClientQt`**: escritorio, con ratón y teclado.
- **`PokerClientMobile`**: táctil y en horizontal, para Android. En Linux y Windows se
  abre en una ventana normal, útil para probarlo sin un móvil a mano.

## Descargas

Cada [Release](https://github.com/StefanPuerner/poker-remake-qt-client/releases)
trae, listos para usar (sin compilar nada):

| Plataforma | Archivo |
|---|---|
| Windows | `PokerRemake-Windows-x86_64.zip` — descomprimir y ejecutar `PokerClientQt.exe` |
| Linux | `PokerRemake-x86_64.AppImage` — dar permiso de ejecución y lanzar |
| Android | `PokerRemake.apk` — instalar directamente, sin descomprimir nada (móviles arm64; hay que permitir orígenes desconocidos). Hasta la v0.7.1 venía dentro de `PokerRemake-Android-arm64.zip`. |

También se puede llegar a la última versión desde la propia app:
**Ajustes → VERSIÓN**. En escritorio descarga el fichero directamente; en el
móvil abre la página del Release, porque en algunos navegadores de Android
(Brave, por ejemplo) la descarga directa del APK se queda al 100% sin
terminar. Si te pasa, descárgalo desde esa página o con otro navegador.

El APK sale firmado con un keystore de release de verdad — Android seguirá
avisando de "aplicación de un desarrollador desconocido" al instalarlo
(normal para cualquier APK repartido fuera de Play Store), pero ya deja
instalar una versión nueva encima de la anterior sin desinstalar primero.

## Requisitos (para compilar desde el código)

- CMake ≥ 3.16
- Compilador C++17
- Qt 6.7 o posterior (`Quick`, `QuickControls2`, `Network`,
  `ShaderTools` y `Multimedia`) — para `PokerClientMobile` en
  Android hace falta además el SDK/NDK de Android y un Qt cross-compilado
  para Android; la forma más simple de conseguir un APK es lanzar el
  workflow `Build Android` desde la pestaña Actions de GitHub (o esperar
  al siguiente Release) en vez de montar ese entorno en local.
- Nada de OpenSSL que instalar a mano: en escritorio, `QSslSocket` usa el
  backend TLS que ya trae Qt; en Android, el build descarga solo
  (vía `FetchContent`, necesita internet la primera vez) las `.so` de
  OpenSSL prebuilt que hacen falta empaquetar dentro del APK.

## Conectar a un servidor

La conexión va cifrada (TLS 1.2+) con el certificado del servidor
*pinneado* del lado del cliente — no vale con apuntar a cualquier
servidor, hace falta que su certificado coincida con el *pin* compilado
en el binario. Todo eso está en un único sitio,
[`include/net/ServerConfig.hpp`](include/net/ServerConfig.hpp):

```cpp
constexpr uint16_t    SERVER_PORT = 7777;
constexpr const char* SERVER_HOST = "poker.localbit.dev";
constexpr const char* SERVER_CERT_PIN_SHA256 = "...";  // huella del certificado del servidor
```

Antes de compilar: edita `SERVER_HOST` con la dirección del servidor (IP,
[Tailscale](https://tailscale.com/), o un dominio como el de arriba — ya
no hace falta estar en la misma red que el servidor, solo que el puerto
esté alcanzable) y `SERVER_CERT_PIN_SHA256` con el *pin* de SU
certificado, que te lo da quien lleva el servidor. Si ese certificado
cambia, hay que repetir esto y recompilar — el cliente rechaza a propósito cualquier certificado
que no coincida exactamente (ver el comentario de `sslErrors()` en
`NetworkClient.hpp`), así que un *pin* desactualizado no "casi funciona":
simplemente no conecta.

## Compilar

```bash
cmake -B build
cmake --build build -j$(nproc)
```

Genera `PokerClientQt` y `PokerClientMobile` en `build/` (los dos como
binarios de escritorio normales — cross-compilar `PokerClientMobile` a
Android es aparte, ver "Descargas" arriba). También salen varios
bancos de prueba del desarrollo (`AvatarTest`, `AnimTest`, `TemporadasTest` y
`LocalOfflineSmokeTest`); para compilar solo un cliente: `cmake --build build --target PokerClientQt`.

## Ejecutar

```bash
./build/PokerClientQt       # escritorio
./build/PokerClientMobile   # interfaz táctil, en una ventana de escritorio
```

En "Inicio", entra con tu cuenta, crea una o juega como invitado. Con
servidor, "Salas" enseña las públicas, deja crear una nueva o unirse a una
privada por código. Si no hay conexión con el servidor, Inicio ofrece jugar
sin conexión contra bots.

## Estructura

```
src/client-qt/qml/               — cliente de escritorio: una pantalla o componente por fichero;
                                    Main.qml guarda el estado y los une
src/client-qt/qml-mobile/        — cliente móvil: casi los mismos componentes, con su propio
                                    Main.qml y tamaños táctiles
src/client-qt/main.cpp, main-mobile.cpp
                                  — arranque de cada cliente: QGuiApplication + motor QML
src/client-qt/android/           — manifest de referencia + iconos adaptativos (Android)
include/net-qt/NetworkClient.hpp
                                  — puente C++/Qt hacia el protocolo de red (QSslSocket,
                                    con pinning de certificado), compartido por los dos clientes
include/net/Protocol.hpp, src/net/Protocol.cpp
                                  — protocolo TCP/JSON compartido con el servidor
include/net/ServerConfig.hpp     — host/puerto/pin del certificado TLS por defecto (ver arriba)
include/net-qt/VersionChecker.hpp
                                  — aviso de versión nueva y enlace a la última versión (Ajustes)
include/local-qt/                — modo sin conexión: el motor en su propio hilo, hablando
                                    con el QML igual que lo haría el servidor
include/*.hpp, src/*.cpp         — motor de juego (reglas, bote, bots, evaluación de manos)
cmake/                           — reglas de compilación de los clientes (ver abajo)
assets/iconos/, assets/tapetes/, assets/temporadas/, assets/shaders/
                                  — cosméticos, arte de temporadas y dithering de degradados
assets/sonidos/                  — efectos de la mesa
assets/screenshots/              — capturas usadas en este README
assets/fonts/                    — EB Garamond (SIL Open Font License)
docs/guia/                       — guía de Qt Quick/QML usada para construir este cliente
NOVEDADES.md                     — descripción del Release (la usan los workflows)
```

### De dónde sale el código

Este repo es una foto de los clientes del proyecto completo, sincronizada
desde allí con un script. El código y `cmake/` se editan allí, no aquí: la
siguiente sincronización pisaría cualquier cambio hecho en este repo.
`.sincronizado-desde-privado` lista los ficheros sueltos que trae el
script. Lo propio de este repo es el README, `NOVEDADES.md`, la licencia,
los workflows de release y el `CMakeLists.txt`, que se limita a incluir
`cmake/`.

## Documentación

`docs/guia/` tiene una introducción a Qt Quick/QML desde cero
(`06-qt-fundamentos.md` a `09-qt-recursos-aprendizaje.md`) y el plan de
migración de este cliente (`10-migracion-qt.md`), por si quieres entender o
modificar el código.

## Créditos

- Iconos de [game-icons.net](https://game-icons.net), de Lorc, Delapouite, Skoll,
  Carl Olsen, Aussiesim y el conjunto Badges, bajo
  [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/): recoloreados, con
  contorno y degradado.
- Sonidos y partículas de [Kenney](https://kenney.nl) y texturas de
  [ambientCG](https://ambientcg.com), de dominio público (CC0).
- Fuente [EB Garamond](assets/fonts/OFL.txt) (SIL OFL 1.1) y emojis de
  [Twemoji](assets/fonts/TWEMOJI-LICENSE.md) (CC BY 4.0).

## Licencia

El código, MIT: ver [`LICENSE`](LICENSE). El arte de terceros conserva la suya.
