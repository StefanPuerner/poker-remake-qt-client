// PantallaFin.qml — final de la partida: quién gana a la izquierda; a la derecha, en
// qué puesto quedó cada cual y la mejor mano.
pragma ComponentBehavior: Bound
import QtQuick
import PokerQuickMobile
import QtQuick.Controls

Item {
    id: fin
    property bool guardada: false
    property string notaGuardada: ""    ///< Por qué se guardó, si no fue el anfitrión.
    property string ganador: ""
    property var datosGanador: ({})     ///< cosméticos con los que jugaba
    property int fichas: 0
    property bool porLimite: false
    property int manos: 0
    property string mejorMano: ""
    property string mejorManoDe: ""
    property var eliminaciones: []      ///< [{nombre, mano}] con mano "X" = acabó sentado
    property string yo: ""
    signal volver()
    signal abrirAjustes()

    readonly property bool heGanado: ganador !== "" && ganador === yo
    /// Del primero al último: el ganador, los que acabaron sentados y los eliminados del último al primero.
    readonly property var puestos: {
        var filas = eliminaciones.slice();
        var peso = (f) => f.nombre === ganador ? 1e9 : f.mano === "X" ? 1e8 : parseInt(f.mano);
        filas.sort((a, b) => peso(b) - peso(a));
        return filas;
    }

    Superficie {
        id: panelGanador
        tipo: "panel"
        radio: 16 * Tema.escala
        fuerzaHilo: 0.7
        readonly property real margen: 14 * Tema.escala
        x: panelPuestos.visible ? margen : (fin.width - width) / 2
        y: margen
        width: panelPuestos.visible ? (fin.width - 3 * margen) * 0.46 : Math.min(520 * Tema.escala, fin.width - 2 * margen)
        height: fin.height - 2 * margen

        Column {
            anchors.centerIn: parent
            width: parent.width - 40 * Tema.escala
            spacing: 5 * Tema.escala
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Idioma.t(fin.guardada ? "titulo_partida_guardada" : fin.heGanado ? "fin_has_ganado" : "fin_gana")
                color: Tema.colorOroTexto
                font.pixelSize: (fin.heGanado || fin.guardada ? 27 : 20) * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Item {
                visible: !fin.guardada
                width: parent.width
                height: 138 * Tema.escala
                Avatar {
                    anchors.centerIn: parent
                    readonly property var puesto: fin.datosGanador || ({})
                    tamano: 86 * Tema.escala
                    letra: fin.ganador.charAt(0).toUpperCase()
                    accountId: puesto.accountId || 0
                    marco: puesto.marco || "oro"
                    textura: puesto.textura || ""
                    efecto: puesto.efecto || ""
                    decoracionLateral1: puesto.decoracionLateral1 || ""
                    decoracionLateral2: puesto.decoracionLateral2 || ""
                    decoracionSuperior: puesto.decoracionSuperior || ""
                    acabadoLateral1: puesto.acabadoLateral1 || ""
                    acabadoLateral2: puesto.acabadoLateral2 || ""
                    acabadoSuperior: puesto.acabadoSuperior || ""
                    NumberAnimation on scale { running: fin.visible; from: 0.7; to: 1; duration: 420; easing.type: Easing.OutBack }
                }
            }
            Text {
                visible: !fin.guardada
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: fin.ganador
                color: Tema.colorTexto
                font.pixelSize: 28 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Text {
                visible: !fin.guardada
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Idioma.tf("etiqueta_fichas", [Idioma.num(fin.fichas)])
                color: Tema.colorOroTexto
                font.pixelSize: 19 * Tema.escala
                font.bold: true
                font.family: Tema.fuenteElegante
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                bottomPadding: 10 * Tema.escala
                text: fin.guardada && fin.notaGuardada !== "" ? fin.notaGuardada : Idioma.t(fin.guardada ? "texto_host_puede_continuar" : fin.porLimite ? "texto_fin_por_limite" : "texto_fin_por_eliminacion")
                color: Tema.colorTextoTenue
                font.pixelSize: 15 * Tema.escala
                font.family: Tema.fuenteElegante
            }
            BotonRelleno {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, 260 * Tema.escala)
                implicitHeight: 52 * Tema.escala
                text: Idioma.t("boton_volver_portada")
                onClicked: fin.volver()
            }
        }
    }

    Superficie {
        id: panelPuestos
        visible: !fin.guardada && fin.puestos.length > 0
        tipo: "panel"
        radio: 16 * Tema.escala
        x: panelGanador.x + panelGanador.width + panelGanador.margen
        y: panelGanador.y
        width: fin.width - x - panelGanador.margen
        height: panelGanador.height
        BotonIcono {
            id: ajustesFin
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 9 * Tema.escala
            width: 42 * Tema.escala
            icono: "ajustes"
            descripcion: Idioma.t("ajustes_titulo")
            onClicked: fin.abrirAjustes()
        }
        Text {
            id: rotulo
            x: 18 * Tema.escala
            anchors.verticalCenter: ajustesFin.verticalCenter
            text: Idioma.tf("fin_manos", [Idioma.num(fin.manos)])
            color: Tema.colorTexto
            font.pixelSize: 21 * Tema.escala
            font.bold: true
            font.family: Tema.fuenteElegante
        }
        ListView {
            id: lista
            anchors.top: ajustesFin.bottom
            anchors.topMargin: 8 * Tema.escala
            anchors.bottom: mejor.visible ? mejor.top : parent.bottom
            anchors.bottomMargin: 8 * Tema.escala
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12 * Tema.escala
            anchors.rightMargin: 12 * Tema.escala
            clip: true
            spacing: 5 * Tema.escala
            model: fin.puestos
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: IndicadorFino {}
            delegate: MarcoHueco {
                id: puestoFila
                required property var modelData
                required property int index
                width: lista.width
                height: 40 * Tema.escala
                radius: 9 * Tema.escala
                activo: modelData.nombre === fin.yo
                Text {
                    x: 14 * Tema.escala
                    width: 26 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    text: puestoFila.index + 1
                    color: puestoFila.index === 0 ? Tema.colorOroTexto : Tema.colorTextoTenue
                    font.pixelSize: 18 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 44 * Tema.escala
                    anchors.right: cuando.left
                    anchors.rightMargin: 8 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: puestoFila.modelData.nombre + (puestoFila.modelData.nombre === fin.yo ? Idioma.t("sufijo_tu") : "")
                    color: puestoFila.index === 0 ? Tema.colorOroTexto : Tema.colorTexto
                    font.pixelSize: 17 * Tema.escala
                    font.bold: true
                    font.family: Tema.fuenteElegante
                }
                Text {
                    id: cuando
                    anchors.right: parent.right
                    anchors.rightMargin: 14 * Tema.escala
                    anchors.verticalCenter: parent.verticalCenter
                    text: puestoFila.modelData.mano === "X" ? Idioma.t("fin_hasta_el_final") : Idioma.tf("fin_fuera_en", [puestoFila.modelData.mano])
                    color: Tema.colorTextoTenue
                    font.pixelSize: 14.5 * Tema.escala
                    font.family: Tema.fuenteElegante
                }
            }
        }
        Text {
            id: mejor
            visible: fin.mejorMano !== ""
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 18 * Tema.escala
            anchors.bottomMargin: 14 * Tema.escala
            wrapMode: Text.WordWrap
            text: Idioma.tf("fin_mejor_mano", [fin.mejorMano, fin.mejorManoDe])
            color: Tema.colorOroTexto
            font.pixelSize: 16 * Tema.escala
            font.family: Tema.fuenteElegante
        }
    }
}
