// PantallaAcceso.qml — entrar con tu cuenta, crearla o recuperarla: la misma tarjeta con las
// casillas de cada caso. Tras crearla o recuperarla enseña el código de recuperación. Se
// comprueba aquí lo que se puede comprobar sin preguntar al servidor.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile

Item {
    id: acceso
    /// "entrar", "crear", "recuperar" o "codigo".
    property string modo: "entrar"
    readonly property bool entrando: modo === "entrar"
    readonly property bool recuperando: modo === "recuperar"
    property bool enviando: false
    property string mensajeError: ""
    property alias usuario: campoUsuario.valor
    /// Para el modo "codigo": el recién dado, de quién es y cómo se guarda su imagen.
    property string codigoNuevo: ""
    property string nombre: ""
    property var guardarImagen: null
    signal iniciarSesion(string usuario, string clave)
    signal crearCuenta(string usuario, string clave)
    signal recuperar(string usuario, string codigo, string clave)
    signal irAModo(string modo)
    signal codigoVisto()
    /// Clave de Idioma del fallo encontrado aquí, "" para borrarlo.
    signal fallo(string clave)
    signal atras()
    signal abrirAjustes()

    function vaciar() { clave.valor = ""; clave2.valor = ""; codigo.valor = ""; }
    onVisibleChanged: {
        if (!visible) vaciar();
        else if (Tema.conRaton && modo !== "codigo") (campoUsuario.valor === "" ? campoUsuario : recuperando ? codigo : clave).enfocar();
    }
    onModoChanged: vaciar()
    function enviar() {
        if (enviando) return;
        const error = campoUsuario.valor === "" ? "error_falta_usuario"
            : modo === "crear" && campoUsuario.valor.length < 3 ? "error_usuario_corto"
            : recuperando && codigo.valor === "" ? "error_falta_codigo"
            : clave.valor === "" ? (recuperando ? "error_falta_password_nueva" : "error_falta_password")
            : entrando ? ""
            : clave.valor.length < 8 ? "error_password_corta"
            : clave.valor !== clave2.valor ? "error_passwords_no_coinciden" : "";
        fallo(error);
        if (error !== "") return;
        if (entrando) iniciarSesion(campoUsuario.valor, clave.valor);
        else if (recuperando) recuperar(campoUsuario.valor, codigo.valor, clave.valor);
        else crearCuenta(campoUsuario.valor, clave.valor);
    }

    BarraSuperior {
        id: barra
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12 * Tema.escala
        mostrarAtras: acceso.modo !== "codigo"
        textoCentro: Idioma.t({ entrar: "boton_iniciar_sesion", crear: "boton_crear_cuenta", recuperar: "titulo_recuperar", codigo: "titulo_codigo" }[acceso.modo])
        onAtras: acceso.atras()
        onAbrirAjustes: acceso.abrirAjustes()
    }
    component Tarjeta: Superficie {
        tipo: "panel"
        radio: 15 * Tema.escala
        anchors.horizontalCenter: parent.horizontalCenter
        readonly property real techo: barra.y + barra.height
        y: techo + Math.max(8 * Tema.escala, (acceso.height - techo - height) / 2)
        Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
    component BotonAccion: BotonRelleno {
        width: parent.width
        implicitHeight: Math.max(Tema.tamanoMinTactil, 50 * Tema.escala)
        tamanoTexto: 19 * Tema.escala
        radioBorde: 11 * Tema.escala
    }
    component BotonOtro: BotonContorno {
        implicitHeight: Math.max(Tema.tamanoMinTactil * 0.9, 44 * Tema.escala)
        radioBorde: 11 * Tema.escala
        leftPadding: 8 * Tema.escala
        rightPadding: 8 * Tema.escala
    }

    Tarjeta {
        visible: acceso.modo !== "codigo"
        width: Math.min((acceso.entrando ? 420 : 580) * Tema.escala, acceso.width - 28 * Tema.escala)
        height: campos.height + 40 * Tema.escala
        Column {
            id: campos
            anchors.centerIn: parent
            width: parent.width - 44 * Tema.escala
            spacing: 13 * Tema.escala
            readonly property real mitad: (width - spacing) / 2
            Row {
                width: parent.width
                spacing: parent.spacing
                CampoDatos {
                    id: campoUsuario
                    width: acceso.recuperando ? campos.mitad : parent.width
                    etiqueta: Idioma.t("placeholder_usuario")
                    pista: acceso.modo === "crear" ? Idioma.t("placeholder_usuario_min3") : etiqueta
                    onAceptado: acceso.recuperando ? codigo.enfocar() : clave.enfocar()
                }
                CampoDatos {
                    id: codigo
                    visible: acceso.recuperando
                    width: campos.mitad
                    maxLongitud: 20
                    etiqueta: Idioma.t("codigo_recuperacion")
                    onAceptado: clave.enfocar()
                }
            }
            Row {
                width: parent.width
                spacing: parent.spacing
                CampoDatos {
                    id: clave
                    width: acceso.entrando ? parent.width : campos.mitad
                    esPassword: true
                    maxLongitud: 64
                    etiqueta: Idioma.t(acceso.recuperando ? "etiqueta_password_nueva_movil" : "placeholder_password")
                    pista: Idioma.t(acceso.recuperando ? "placeholder_password_nueva" : acceso.entrando ? "placeholder_password" : "placeholder_password_min8")
                    onAceptado: acceso.entrando ? acceso.enviar() : clave2.enfocar()
                }
                CampoDatos {
                    id: clave2
                    visible: !acceso.entrando
                    width: campos.mitad
                    esPassword: true
                    maxLongitud: 64
                    etiqueta: Idioma.t("placeholder_password_repetir")
                    onAceptado: acceso.enviar()
                }
            }
            // El error va aquí dentro: fuera, en un móvil empujaba la tarjeta y cortaba el
            // último botón.
            Text {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                text: acceso.mensajeError !== "" ? acceso.mensajeError : acceso.recuperando ? Idioma.t("recuperar_ayuda") : ""
                color: acceso.mensajeError !== "" ? Tema.colorPeligroTexto : Tema.colorTextoTenue
                Accessible.role: Accessible.AlertMessage
                Accessible.name: text
                font.pixelSize: 14.5 * Tema.escala
                font.family: Tema.fuenteElegante
            }
            BotonAccion {
                enabled: !acceso.enviando
                text: Idioma.t(acceso.enviando ? "boton_entrando"
                    : { entrar: "boton_entrar", crear: "boton_crear_cuenta", recuperar: "boton_recuperar" }[acceso.modo] || "boton_entrar")
                onClicked: acceso.enviar()
            }
            Row {
                visible: acceso.entrando
                width: parent.width
                spacing: parent.spacing
                BotonOtro { width: campos.mitad; text: Idioma.t("enlace_olvide_clave"); onClicked: { acceso.fallo(""); acceso.irAModo("recuperar"); } }
                BotonOtro { width: campos.mitad; text: Idioma.t("boton_crear_cuenta"); onClicked: { acceso.fallo(""); acceso.irAModo("crear"); } }
            }
            BotonOtro {
                visible: !acceso.entrando
                width: parent.width
                text: Idioma.t(acceso.recuperando ? "enlace_volver_a_entrar" : "enlace_iniciar_sesion")
                onClicked: { acceso.fallo(""); acceso.irAModo("entrar"); }
            }
        }
    }
    Tarjeta {
        visible: acceso.modo === "codigo"
        width: Math.min(640 * Tema.escala, acceso.width - 28 * Tema.escala)
        height: hoja.height + 40 * Tema.escala
        Column {
            id: hoja
            anchors.centerIn: parent
            width: parent.width - 44 * Tema.escala
            spacing: 16 * Tema.escala
            CodigoRecuperacion {
                width: parent.width
                codigo: acceso.codigoNuevo
                usuario: acceso.nombre
                texto: Idioma.t("codigo_explicacion")
                guardarImagen: acceso.guardarImagen
            }
            BotonAccion {
                text: Idioma.t("boton_codigo_guardado")
                onClicked: acceso.codigoVisto()
            }
        }
    }
}
