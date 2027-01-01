// PopupFuncionalidadesAdmin.qml — herramientas de administración/QA,
// reunidas en un único popup (pedido explícito 2026-09-16: antes vivían
// sueltas, en línea, dentro de Cuenta > Perfil): a la izquierda lo que se hace
// con UN jugador, a la derecha lo que es del servidor. Se abre con un botón
// "Funcionalidades Admin" -- SOLO visible para cuentas con es_admin=1
// (AccountManager::esAdmin(), se marca a mano en la base). Escritorio
// únicamente, como el resto de esta herramienta (ver CLAUDE.md: "decisión
// ya tomada de NO portarla a móvil").
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

PopupRoyal {
    id: popup
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min((pestana > 0 ? 900 : 820) * Tema.escala, (parent ? parent.width : 820) - 60 * Tema.escala)
    padding: 20 * Tema.escala

    property string servidorHost
    property int servidorPuerto
    property string tokenSesion

    property int pestana: 0             ///< 0 herramientas, 1 denuncias, 2 suspendidas, 3 servidor
    property var denuncias: []
    property var suspendidas: []
    property var contenidos: ({})       ///< lo denunciado, por id: ver BandejaDenuncias
    property string mensajeConvivencia: ""
    /// Para ir directo a ellas: redcliente.estadisticasCuenta.denuncias.
    property int pendientes: 0
    property string mensajeExportacion: ""
    property string mensajeConceder: ""
    property string codigoDado: ""
    property string codigoPara: ""
    property string mensajeCodigo: ""
    property string mensajeFabricar: ""
    property bool confirmandoBorrarPrueba: false
    property string mensajeBorrarPrueba: ""
    property bool confirmandoCerrar: false
    property string mensajeTemporada: ""
    property var temporada: ({})        ///< redcliente.temporada

    /// Limpia todo mensaje/confirmación pendiente de una apertura anterior
    /// antes de mostrarse -- mismo criterio de reset-al-reentrar que ya
    /// usaba Cuenta al volver a esta pestaña.
    function abrir() {
        mensajeExportacion = "";
        mensajeConceder = "";
        codigoDado = "";
        mensajeCodigo = "";
        mensajeFabricar = "";
        mensajeBorrarPrueba = "";
        confirmandoBorrarPrueba = false;
        confirmandoCerrar = false;
        mensajeTemporada = "";
        mensajeConvivencia = "";
        contenidos = ({});
        pestana = pendientes > 0 ? 1 : 0;
        redcliente.adminDenuncias(servidorHost, servidorPuerto, tokenSesion);
        popup.open();
    }

    Connections {
        target: redcliente
        function onAdminDenunciasActualizadas(denuncias, suspendidas) {
            popup.denuncias = denuncias;
            popup.suspendidas = suspendidas;
        }
        function onAdminServidorActualizado(estado) { bandejaServidor.recibir(estado); }
        function onAdminContenidoRecibido(id, foto, fotoMesa, lineas) {
            var todos = Object.assign({}, popup.contenidos);
            todos[id] = { fotos: [foto, fotoMesa].filter((f) => f !== ""), lineas: lineas };
            popup.contenidos = todos;
        }
        function onConvivenciaRespuesta(accion, ok, mensaje, accountId) {
            if (accion !== "admin") return;
            popup.mensajeConvivencia = ok ? "" : Idioma.t(mensaje);
            if (ok) bandejaSuspendidas.hecha();
            redcliente.adminDenuncias(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion);
            // El punto de aviso de Cuenta sale de aquí.
            redcliente.consultarEstadisticas(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion);
        }
        // Fase 1 del sistema de progresión -- herramienta de estadísticas
        // mínima.
        function onEstadisticasExportadas(archivo) {
            popup.mensajeExportacion = "Exportado a data/" + archivo + " en el servidor.";
        }
        function onEstadisticasExportadasError(mensaje) {
            popup.mensajeExportacion = mensaje;
        }
        function onAdminTemporadaRespuesta(ok, mensaje) {
            popup.mensajeTemporada = ok ? "admin_temporada_hecho" : mensaje;
            popup.confirmandoCerrar = false;
            redcliente.consultarTemporada(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion);
        }
        // Conceder marco/logro/objeto (ver AccountManager::adminConcederItem()).
        function onAdminConcederOk(mensaje) {
            popup.mensajeConceder = mensaje;
            // Mismo motivo que onObjetoEquipado() en Main.qml -- si te lo
            // has concedido a ti mismo, sin esto el resultado no se ve
            // hasta salir y volver a entrar en Cuenta. Barato/inofensivo
            // pedirlo también al conceder a OTRA cuenta.
            redcliente.consultarLoadout(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion);
            redcliente.consultarTienda(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion);
            redcliente.consultarEstadisticas(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion);
        }
        function onAdminConcederError(mensaje) {
            popup.mensajeConceder = mensaje;
        }
        function onAdminCodigoRespuesta(ok, username, resultado) {
            popup.codigoPara = username;
            popup.codigoDado = ok ? resultado : "";
            popup.mensajeCodigo = ok ? "" : resultado;
        }
        // Fabricar cuentas de prueba.
        function onAdminFabricarOk(mensaje) {
            popup.mensajeFabricar = mensaje;
        }
        function onAdminFabricarError(mensaje) {
            popup.mensajeFabricar = mensaje;
        }
        // Eliminar cuentas de prueba.
        function onAdminBorrarPruebaOk(mensaje) {
            popup.mensajeBorrarPrueba = mensaje;
            popup.confirmandoBorrarPrueba = false;
        }
        function onAdminBorrarPruebaError(mensaje) {
            popup.mensajeBorrarPrueba = mensaje;
            popup.confirmandoBorrarPrueba = false;
        }
    }

    component Seccion: Text {
        color: Tema.colorOroTexto
        font.family: Tema.fuenteElegante
        font.bold: true
        font.pixelSize: 17 * Tema.escala
    }

    contentItem: Column {
        spacing: 14 * Tema.escala
        width: popup.availableWidth
        CabeceraPopup {
            width: parent.width
            texto: Idioma.t("titulo_funcionalidades_admin")
            onCerrar: popup.close()
        }
        SelectorSegmentado {
            opciones: [Idioma.t("admin_herramientas"), Idioma.t("admin_denuncias") + (popup.denuncias.length > 0 ? " · " + popup.denuncias.length : ""),
                       Idioma.t("admin_suspendidas") + (popup.suspendidas.length > 0 ? " · " + popup.suspendidas.length : ""), Idioma.t("admin_servidor_pestana")]
            seleccionado: popup.pestana
            onElegido: (indice) => { popup.pestana = indice; popup.mensajeConvivencia = ""; if (indice === 2) bandejaSuspendidas.empezar(); }
        }
        BandejaDenuncias {
            visible: popup.pestana === 1
            width: parent.width
            denuncias: popup.denuncias
            contenidos: popup.contenidos
            onPedir: (id) => redcliente.adminContenidoDenuncia(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion, id)
            onResolver: (id, hacer, dias) => redcliente.adminResolverDenuncia(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion, id, hacer, dias)
        }
        Text {
            visible: popup.pestana === 1 && popup.mensajeConvivencia !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: popup.mensajeConvivencia
            color: Tema.colorPeligroTexto
            font.pixelSize: 15 * Tema.escala
            font.family: Tema.fuenteElegante
        }
        BandejaServidor {
            id: bandejaServidor
            visible: popup.pestana === 3
            width: parent.width
            activa: popup.opened && popup.pestana === 3
            onPedir: (minutos) => redcliente.adminServidor(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion, minutos)
        }
        BandejaSuspendidas {
            id: bandejaSuspendidas
            visible: popup.pestana === 2
            width: parent.width
            suspendidas: popup.suspendidas
            mensaje: popup.mensajeConvivencia
            onSuspender: (username, motivo, dias) => redcliente.adminSuspender(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion, username, motivo, dias)
        }
        Row {
            visible: popup.pestana === 0
            width: parent.width
            spacing: 28 * Tema.escala
            // ── Un jugador: el nombre vale para lo que venga debajo ──────────
            Column {
                width: (parent.width - parent.spacing) / 2
                spacing: 14 * Tema.escala
                Seccion { text: Idioma.t("admin_jugador") }
                CampoTexto {
                    id: campoAdminUsername
                    width: parent.width
                    font.pixelSize: 15 * Tema.escala
                    placeholderText: activeFocus || length > 0 ? "" : Idioma.t("placeholder_username_destino")
                    onTextEdited: { popup.codigoDado = ""; popup.mensajeCodigo = ""; }
                }
                // Para quien perdió la contraseña y no guardó su código (Recuperacion.cpp).
                Column {
                    width: parent.width
                    spacing: 8 * Tema.escala
                    BotonContorno {
                        width: parent.width
                        text: Idioma.t("admin_dar_codigo")
                        onClicked: {
                            if (campoAdminUsername.text === "") { popup.mensajeCodigo = "admin_falta_usuario"; return; }
                            popup.mensajeCodigo = "";
                            redcliente.adminCodigoRecuperacion(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion, campoAdminUsername.text);
                        }
                    }
                    CodigoRecuperacion {
                        visible: popup.codigoDado !== ""
                        width: parent.width
                        codigo: popup.codigoDado
                        usuario: popup.codigoPara
                        texto: Idioma.tf("admin_codigo_dado", [popup.codigoPara])
                    }
                    Text {
                        visible: popup.mensajeCodigo !== ""
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: Tema.colorPeligroTexto
                        font.pixelSize: 14 * Tema.escala
                        text: Idioma.t(popup.mensajeCodigo)
                    }
                }
                // ── Conceder marco/logro/objeto -- un único campo de código para
                // los tres (el servidor decide cuál de los tres es, ver el
                // comentario de adminConcederItem() en AccountManager.hpp).
                // Reemplaza al antiguo botón dedicado "Conceder marco Hierro"
                // (pedido explícito 2026-09-16: "mejor implementa codigos para
                // los marcos y se asignan igual que los logros/objetos") --
                // ahora Bronce/Plata/Oro/Platino también se pueden forzar, no
                // solo Hierro.
                Column {
                    width: parent.width
                    spacing: 6 * Tema.escala
                    Text {
                        text: Idioma.t("admin_titulo_conceder")
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        font.letterSpacing: 0.5
                    }
                    CampoTexto {
                        id: campoAdminCodigo
                        width: parent.width
                        font.pixelSize: 15 * Tema.escala
                        placeholderText: activeFocus || length > 0 ? "" : (activeFocus || text.length > 0) ? "" : Idioma.t("placeholder_codigo_logro_objeto")
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Idioma.t("ayuda_codigos_marco")
                        color: Tema.colorTextoMuyTenue
                        font.pixelSize: 10 * Tema.escala
                    }
                    BotonContorno {
                        width: parent.width
                        text: Idioma.t("boton_conceder")
                        onClicked: {
                            if (campoAdminUsername.text.length === 0 || campoAdminCodigo.text.length === 0) {
                                popup.mensajeConceder = "error_admin_rellena_campos";
                                return;
                            }
                            popup.mensajeConceder = "texto_concediendo";
                            redcliente.adminConcederItem(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion,
                                                          campoAdminUsername.text, campoAdminCodigo.text);
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        visible: popup.mensajeConceder !== ""
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        text: Idioma.t(popup.mensajeConceder)
                    }
                }
            }
            // ── El servidor ──────────────────────────────────────────────────
            Column {
                width: (parent.width - parent.spacing) / 2
                spacing: 14 * Tema.escala
                Seccion { text: Idioma.t("admin_servidor") }
                // ── Temporada: mover el final o cerrarla antes de tiempo ─────────
                Column {
                    visible: popup.temporada.tema !== undefined
                    width: parent.width
                    spacing: 6 * Tema.escala
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: popup.temporada.tema === undefined ? ""
                            : Idioma.tf("admin_temporada_actual", [Temporadas.nombre(popup.temporada.tema),
                                new Date(popup.temporada.termina * 1000).toLocaleString(Qt.locale(Idioma.actual), "d MMM yyyy, HH:mm")])
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                    }
                    Row {
                        width: parent.width
                        spacing: 8 * Tema.escala
                        CampoTexto {
                            id: campoDias
                            width: (parent.width - parent.spacing) / 2
                            font.pixelSize: 15 * Tema.escala
                            inputMethodHints: Qt.ImhDigitsOnly
                            placeholderText: activeFocus || length > 0 ? "" : Idioma.t("admin_temporada_dias")
                        }
                        BotonContorno {
                            width: (parent.width - parent.spacing) / 2
                            height: campoDias.height
                            enabled: parseFloat(campoDias.text) > 0
                            text: Idioma.t("admin_temporada_mover")
                            onClicked: redcliente.adminTemporada(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion,
                                                                 "fin", Math.floor(Date.now() / 1000 + parseFloat(campoDias.text) * 86400))
                        }
                    }
                    BotonContorno {
                        width: parent.width
                        colorBorde: Tema.colorPeligro
                        text: Idioma.t(popup.confirmandoCerrar ? "admin_temporada_confirmar" : "admin_temporada_cerrar")
                        onClicked: {
                            if (popup.confirmandoCerrar) redcliente.adminTemporada(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion, "cerrar", 0);
                            else popup.confirmandoCerrar = true;
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        visible: popup.mensajeTemporada !== ""
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        text: Idioma.t(popup.mensajeTemporada)
                    }
                }
                // ── Fase 1: herramienta de estadísticas mínima ──────────────────
                Column {
                    width: parent.width
                    spacing: 6 * Tema.escala
                    BotonContorno {
                        width: parent.width
                        text: Idioma.t("boton_exportar_estadisticas")
                        onClicked: {
                            popup.mensajeExportacion = "texto_exportando";
                            redcliente.exportarEstadisticas(popup.servidorHost, popup.servidorPuerto, popup.tokenSesion);
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        visible: popup.mensajeExportacion !== ""
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        text: Idioma.t(popup.mensajeExportacion)
                    }
                }
                // ── Fabricar cuentas de prueba -- MVP a propósito: un botón fijo
                // (15) en vez de un campo de cantidad más que rellenar.
                Column {
                    width: parent.width
                    spacing: 6 * Tema.escala
                    BotonContorno {
                        width: parent.width
                        text: Idioma.t("boton_fabricar_cuentas_prueba")
                        onClicked: {
                            popup.mensajeFabricar = "texto_fabricando";
                            redcliente.adminFabricarCuentasPrueba(popup.servidorHost, popup.servidorPuerto,
                                                                   popup.tokenSesion, 15);
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        visible: popup.mensajeFabricar !== ""
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        text: Idioma.t(popup.mensajeFabricar)
                    }
                }
                // ── Eliminar cuentas de prueba -- pedido explícito 2026-09-16.
                // Irreversible, así que exige DOS pulsaciones (mismo patrón ya
                // usado para borrar una partida guardada, ver "🗑"/
                // boton_confirmar_borrado en Main.qml) en vez de fiarse de un
                // solo clic.
                Column {
                    width: parent.width
                    spacing: 6 * Tema.escala
                    BotonContorno {
                        width: parent.width
                        colorBorde: Tema.colorPeligro
                        text: popup.confirmandoBorrarPrueba ? Idioma.t("boton_confirmar_borrado")
                                                             : Idioma.t("boton_eliminar_cuentas_prueba")
                        onClicked: {
                            if (popup.confirmandoBorrarPrueba) {
                                popup.mensajeBorrarPrueba = "texto_eliminando_cuentas_prueba";
                                redcliente.adminBorrarCuentasPrueba(popup.servidorHost, popup.servidorPuerto,
                                                                     popup.tokenSesion);
                            } else {
                                popup.confirmandoBorrarPrueba = true;
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        visible: popup.mensajeBorrarPrueba !== ""
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14 * Tema.escala
                        text: Idioma.t(popup.mensajeBorrarPrueba)
                    }
                }
            }
        }
    }
}
