// PanelAjustes.qml — ajustes del cliente: panel que entra por la derecha sobre
// cualquier página. No guarda nada: refleja y avisa.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: ajustes
    property bool abierto: false
    /// Reglas de la mesa en la que estás: [{etiqueta, valor}]. Vacío fuera de una partida.
    property var mesa: []
    property bool sonido: false
    property int animaciones: 2         ///< 0 ninguna, 1 reducidas, 2 completas
    property bool confirmarAllIn: true
    property bool tengoTapete: false
    property bool verMiTapete: false
    property string version: ""
    property string versionNueva: ""    ///< "" = estás al día
    /// PC: tamaño de la interfaz, pantalla completa y teclas de la mesa.
    property bool conVentana: false
    property bool conPantallaCompleta: conVentana
    property int tamano: 100
    property bool pantallaCompleta: false
    property string teclaPantallaCompleta: ""
    signal cambiarTamano(int paso)
    signal alternarPantallaCompleta()
    signal cerrar()
    signal alternarSonido()
    signal abrirSonidos()
    signal elegirAnimaciones(int nivel)
    signal alternarConfirmar()
    signal alternarTapete()
    signal descargar()

    readonly property var nombresTema: ["tema_verde_clasico", "tema_azul_medianoche", "tema_burdeos", "tema_grafito", "tema_porcelana_dorada", "tema_taberna_real"]
    onAbiertoChanged: if (abierto) lista.contentY = 0
    visible: abierto || panel.x < width

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: ajustes.abierto ? 0.5 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: ajustes.cerrar(); onWheel: (rueda) => rueda.accepted = true }
    }

    component Seccion: Column {
        id: seccion
        property string titulo: ""
        width: parent ? parent.width : 0
        spacing: 7 * Tema.escala
        Text {
            text: seccion.titulo
            color: Tema.colorOroTexto
            font.pixelSize: 16 * Tema.escala
            font.bold: true
            font.family: Tema.fuenteElegante
        }
    }

    Superficie {
        id: panel
        tipo: "panel"
        radio: 16 * Tema.escala
        y: 8 * Tema.escala
        height: parent.height - 16 * Tema.escala
        width: Math.min(410 * Tema.escala, ajustes.width - 40 * Tema.escala)
        x: ajustes.abierto ? ajustes.width - width - 8 * Tema.escala : ajustes.width + 10 * Tema.escala
        Behavior on x { NumberAnimation { duration: ajustes.abierto ? 260 : 170; easing.type: ajustes.abierto ? Easing.OutCubic : Easing.InCubic } }
        MouseArea { anchors.fill: parent; hoverEnabled: true }

        CabeceraPopup {
            id: cabecera
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 14 * Tema.escala
            anchors.leftMargin: 20 * Tema.escala
            texto: Idioma.t("ajustes_titulo")
            onCerrar: ajustes.cerrar()
        }
        Flickable {
            id: lista
            anchors.top: cabecera.bottom
            anchors.topMargin: 10 * Tema.escala
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6 * Tema.escala
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 20 * Tema.escala
            anchors.rightMargin: 10 * Tema.escala
            contentHeight: secciones.height + 14 * Tema.escala
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: IndicadorFino {}
            Column {
                id: secciones
                width: lista.width - 10 * Tema.escala
                spacing: 18 * Tema.escala

                Seccion {
                    visible: ajustes.mesa.length > 0
                    titulo: Idioma.t("ajustes_esta_mesa")
                    Grid {
                        id: datosMesa
                        width: parent.width
                        columns: 2
                        columnSpacing: 18 * Tema.escala
                        rowSpacing: 4 * Tema.escala
                        Repeater {
                            model: ajustes.mesa
                            delegate: Item {
                                id: dato
                                required property var modelData
                                width: (datosMesa.width - datosMesa.columnSpacing) / 2
                                height: 22 * Tema.escala
                                Text {
                                    anchors.left: parent.left
                                    anchors.right: valorDato.left
                                    anchors.rightMargin: 6 * Tema.escala
                                    elide: Text.ElideRight
                                    text: dato.modelData.etiqueta
                                    color: Tema.colorTextoTenue
                                    font.pixelSize: 14.5 * Tema.escala
                                    font.family: Tema.fuenteElegante
                                }
                                Text {
                                    id: valorDato
                                    anchors.right: parent.right
                                    text: dato.modelData.valor
                                    color: Tema.colorTexto
                                    font.pixelSize: 14.5 * Tema.escala
                                    font.bold: true
                                    font.family: Tema.fuenteElegante
                                }
                            }
                        }
                    }
                }

                Seccion {
                    titulo: Idioma.t("ajustes_tema") + ": " + Idioma.t(ajustes.nombresTema[Tema.temaActual] || ajustes.nombresTema[0])
                    Row {
                        id: filaTemas
                        width: parent.width
                        spacing: 8 * Tema.escala
                        Repeater {
                            model: Tema.temas
                            delegate: Item {
                                id: muestra
                                required property var modelData
                                required property int index
                                width: (filaTemas.width - 5 * filaTemas.spacing) / 6
                                height: 48 * Tema.escala
                                scale: areaTema.pressed ? 0.93 : 1
                                Behavior on scale { NumberAnimation { duration: 110 } }
                                Accessible.role: Accessible.RadioButton
                                Accessible.name: Idioma.t(ajustes.nombresTema[index])
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 9 * Tema.escala
                                    color: muestra.modelData.fondo
                                    border.width: Tema.temaActual === muestra.index ? 2.5 * Tema.escala : 1
                                    border.color: Tema.temaActual === muestra.index ? Tema.colorAccent : Tema.colorBorde
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: parent.width - 14 * Tema.escala
                                        height: 26 * Tema.escala
                                        radius: height / 2
                                        color: muestra.modelData.tapete
                                        border.width: 1.5 * Tema.escala
                                        border.color: muestra.modelData.accent
                                    }
                                }
                                MouseArea {
                                    id: areaTema
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Tema.temaActual = muestra.index
                                }
                            }
                        }
                    }
                }

                Seccion {
                    titulo: Idioma.t("ajustes_mesa")
                    Text {
                        text: Idioma.t("ajustes_animaciones")
                        color: Tema.colorTexto
                        font.pixelSize: 16 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                    SelectorSegmentado {
                        opciones: [Idioma.t("animaciones_ninguna"), Idioma.t("animaciones_reducidas"), Idioma.t("animaciones_completas")]
                        seleccionado: ajustes.animaciones
                        onElegido: (indice) => ajustes.elegirAnimaciones(indice)
                    }
                    FilaAjuste {
                        texto: Idioma.t("ajustes_sonidos_activar")
                        activo: ajustes.sonido
                        onAlternado: ajustes.alternarSonido()
                    }
                    BotonContorno {
                        visible: ajustes.sonido
                        width: parent.width
                        text: Idioma.t("boton_ajustes_sonido")
                        onClicked: ajustes.abrirSonidos()
                    }
                    FilaAjuste {
                        texto: Idioma.t("texto_confirmar_allin")
                        activo: ajustes.confirmarAllIn
                        onAlternado: ajustes.alternarConfirmar()
                    }
                    FilaAjuste {
                        enabled: ajustes.tengoTapete
                        texto: Idioma.t(ajustes.tengoTapete ? "texto_ver_mi_tapete" : "texto_tapete_sin_equipado")
                        activo: ajustes.tengoTapete && ajustes.verMiTapete
                        onAlternado: ajustes.alternarTapete()
                    }
                }

                Seccion {
                    visible: ajustes.conVentana || ajustes.conPantallaCompleta
                    titulo: Idioma.t("ajustes_ventana")
                    Item {
                        visible: ajustes.conVentana
                        width: parent.width
                        height: 44 * Tema.escala
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Idioma.t("texto_tamano_interfaz")
                            color: Tema.colorTexto
                            font.pixelSize: 16 * Tema.escala
                            font.family: Tema.fuenteElegante
                        }
                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6 * Tema.escala
                            BotonIcono { width: 38 * Tema.escala; icono: "menos"; descripcion: "Ctrl -"; onClicked: ajustes.cambiarTamano(-1) }
                            Text {
                                width: 54 * Tema.escala
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: ajustes.tamano + " %"
                                color: Tema.colorOroTexto
                                font.pixelSize: 17 * Tema.escala
                                font.bold: true
                                font.family: Tema.fuenteElegante
                            }
                            BotonIcono { width: 38 * Tema.escala; icono: "mas"; descripcion: "Ctrl +"; onClicked: ajustes.cambiarTamano(1) }
                        }
                    }
                    FilaAjuste {
                        visible: ajustes.conPantallaCompleta
                        texto: ajustes.teclaPantallaCompleta === "" ? Idioma.t("boton_pantalla_completa")
                                                                    : Idioma.tf("texto_pantalla_completa", [ajustes.teclaPantallaCompleta])
                        activo: ajustes.pantallaCompleta
                        onAlternado: ajustes.alternarPantallaCompleta()
                    }
                    Text {
                        visible: ajustes.conVentana
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Idioma.t("atajos_mesa")
                        color: Tema.colorTextoTenue
                        font.pixelSize: 14.5 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                }

                Seccion {
                    titulo: Idioma.t("titulo_idioma")
                    SelectorSegmentado {
                        opciones: [Idioma.nombreIdioma.es, Idioma.nombreIdioma.en, Idioma.nombreIdioma.de]
                        seleccionado: Idioma.idiomasDisponibles.indexOf(Idioma.actual)
                        onElegido: (indice) => Idioma.actual = Idioma.idiomasDisponibles[indice]
                    }
                }

                Seccion {
                    titulo: Idioma.t("ajustes_version")
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Idioma.tf("etiqueta_version_instalada", [ajustes.version])
                              + (ajustes.versionNueva !== "" ? Idioma.tf("etiqueta_version_nueva_disponible", [ajustes.versionNueva]) : "")
                        color: ajustes.versionNueva !== "" ? Tema.colorOroTexto : Tema.colorTexto
                        font.pixelSize: 16 * Tema.escala
                        font.family: Tema.fuenteElegante
                    }
                    BotonContorno {
                        width: parent.width
                        text: Idioma.t("boton_ver_version_github")
                        onClicked: ajustes.descargar()
                    }
                }
            }
        }
    }
}
