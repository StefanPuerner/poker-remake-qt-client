// PopupDatosCuenta.qml — con qué entras en tu cuenta: el nombre, la contraseña y el código
// para recuperarla. Main.qml contesta con hecho() o codigoCreado() cuando el servidor confirma.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

PopupRoyal {
    id: popup
    property string usuario: ""
    /// Cuándo se creó el código (Unix); 0 = no tiene, -1 = este servidor no los da.
    property real codigoDesde: -1
    property var guardarImagen: null
    property string mensajeError: ""
    signal cambiarNombre(string nombre)
    signal cambiarClave(string actual, string nueva)
    signal crearCodigo(string clave)
    signal fallo(string clave)

    property int pestana: 0
    property string _hecho: ""      ///< clave de Idioma de lo último confirmado
    property string _codigo: ""     ///< recién creado: solo se enseña ahora
    function hecho(clave) { vaciar(); _hecho = clave; }
    function codigoCreado(codigo) { vaciar(); _codigo = codigo; }
    function vaciar() { nombre.valor = ""; actual.valor = ""; nueva.valor = ""; clave.valor = ""; _hecho = ""; }
    function _ir(indice) { fallo(""); vaciar(); _codigo = ""; pestana = indice; }
    function _enviar() {
        _hecho = "";
        if (pestana === 0) {
            fallo(nombre.valor.length < 3 ? "error_usuario_corto" : "");
            if (nombre.valor.length >= 3) cambiarNombre(nombre.valor);
        } else if (pestana === 1) {
            const error = actual.valor === "" ? "error_falta_password_actual" : nueva.valor.length < 8 ? "error_password_nueva_corta" : "";
            fallo(error);
            if (error === "") cambiarClave(actual.valor, nueva.valor);
        } else {
            fallo(clave.valor === "" ? "error_falta_password_actual" : "");
            if (clave.valor !== "") crearCodigo(clave.valor);
        }
    }
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(620 * Tema.escala, (parent ? parent.width : 620) - 32 * Tema.escala)
    padding: 20 * Tema.escala
    onAboutToShow: _ir(0)
    onClosed: _ir(0)
    contentItem: Column {
        width: popup.availableWidth
        spacing: 14 * Tema.escala
        CabeceraPopup {
            width: parent.width
            texto: Idioma.t("cuenta_datos")
            onCerrar: popup.close()
        }
        SelectorSegmentado {
            opciones: [Idioma.t("acceso_nombre"), Idioma.t("placeholder_password")].concat(popup.codigoDesde >= 0 ? [Idioma.t("acceso_codigo")] : [])
            avisos: [false, false, popup.codigoDesde === 0]
            seleccionado: popup.pestana
            onElegido: (indice) => popup._ir(indice)
        }
        // El mismo hueco en las tres pestañas; solo crece para enseñar el código.
        Item {
            width: parent.width
            height: popup._codigo !== "" ? carta.implicitHeight : formulario.height
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            CodigoRecuperacion {
                id: carta
                visible: popup._codigo !== ""
                width: parent.width
                codigo: popup._codigo
                usuario: popup.usuario
                texto: Idioma.t("codigo_explicacion")
                guardarImagen: popup.guardarImagen
            }
            Column {
                id: formulario
                visible: popup._codigo === ""
                width: parent.width
                spacing: 12 * Tema.escala
                CampoDatos {
                    id: nombre
                    visible: popup.pestana === 0
                    width: parent.width
                    etiqueta: Idioma.t("placeholder_nuevo_username")
                    onAceptado: popup._enviar()
                }
                Row {
                    visible: popup.pestana === 1
                    width: parent.width
                    spacing: 12 * Tema.escala
                    CampoDatos {
                        id: actual
                        width: (parent.width - parent.spacing) / 2
                        esPassword: true
                        maxLongitud: 64
                        etiqueta: Idioma.t("placeholder_password_actual")
                        onAceptado: nueva.enfocar()
                    }
                    CampoDatos {
                        id: nueva
                        width: actual.width
                        esPassword: true
                        maxLongitud: 64
                        etiqueta: Idioma.t("placeholder_password_nueva")
                        onAceptado: popup._enviar()
                    }
                }
                CampoDatos {
                    id: clave
                    visible: popup.pestana === 2
                    width: parent.width
                    esPassword: true
                    maxLongitud: 64
                    etiqueta: Idioma.t("placeholder_password_actual")
                    onAceptado: popup._enviar()
                }
                Text {
                    width: parent.width
                    height: 40 * Tema.escala
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.WordWrap
                    text: popup.mensajeError !== "" ? popup.mensajeError
                        : popup._hecho !== "" ? Idioma.t(popup._hecho)
                        : popup.pestana === 0 ? Idioma.t("acceso_nota_nombre")
                        : popup.pestana === 1 ? Idioma.t("acceso_nota_clave")
                        : popup.codigoDesde > 0 ? Idioma.tf("acceso_nota_codigo", [new Date(popup.codigoDesde * 1000).toLocaleDateString(Qt.locale(Idioma.actual), "d MMM yyyy")])
                        : Idioma.t("acceso_nota_sin_codigo")
                    color: popup.mensajeError !== "" ? Tema.colorPeligroTexto : popup._hecho !== "" ? Tema.colorOroTexto : Tema.colorTextoTenue
                    font.pixelSize: 15 * Tema.escala
                    font.family: Tema.fuenteElegante
                    fontSizeMode: Text.VerticalFit
                    minimumPixelSize: 11 * Tema.escala
                }
                BotonRelleno {
                    width: parent.width
                    implicitHeight: Math.max(Tema.tamanoMinTactil, 48 * Tema.escala)
                    text: Idioma.t(["boton_cambiar_username", "boton_cambiar_password", popup.codigoDesde > 0 ? "boton_crear_otro_codigo" : "boton_crear_codigo"][popup.pestana])
                    onClicked: popup._enviar()
                }
            }
        }
    }
}
