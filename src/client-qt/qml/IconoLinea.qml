// IconoLinea.qml — los iconos de la interfaz, dibujados en trazo redondo. Un solo
// fichero para todos: mismo grosor y mismo aire. Se dibujan (no son glifos) porque
// muchos símbolos no están en la fuente de Android y salían como cuadrados.
//
// nombre: atras | adelante | menu | ajustes | chat | cerrar | ojo | ojoTachado |
//         persona | ayuda | lupa | mas | panel | info | candado | lapiz | basura | refrescar |
//         opciones | bandera | prohibido | quitarPersona
pragma ComponentBehavior: Bound
import QtQuick

Canvas {
    id: icono
    property string nombre: "menu"
    property color color: "white"
    onNombreChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Component.onCompleted: requestPaint()

    onPaint: {
        var c = getContext("2d");
        c.reset();
        var s = Math.min(width, height);
        if (s <= 0) return;
        c.scale(s / 24, s / 24);
        c.strokeStyle = icono.color;
        c.fillStyle = icono.color;
        c.lineWidth = 2.1;
        c.lineCap = "round";
        c.lineJoin = "round";
        function linea(p) {
            c.beginPath();
            c.moveTo(p[0], p[1]);
            for (var i = 2; i < p.length; i += 2) c.lineTo(p[i], p[i + 1]);
            c.stroke();
        }
        function aro(x, y, r) { c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.stroke(); }
        function punto(x, y, r) { c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill(); }
        switch (icono.nombre) {
        case "atras": linea([14.5, 5, 7.5, 12, 14.5, 19]); break;
        case "adelante": linea([9.5, 5, 16.5, 12, 9.5, 19]); break;
        case "menu": linea([5, 7, 19, 7]); linea([5, 12, 19, 12]); linea([5, 17, 14, 17]); break;
        case "ajustes":
            linea([4, 8, 11, 8]); linea([17, 8, 20, 8]); aro(14, 8, 2.6);
            linea([4, 16, 7, 16]); linea([13, 16, 20, 16]); aro(10, 16, 2.6); break;
        case "chat":
            c.beginPath();
            c.moveTo(6, 5); c.lineTo(18, 5);
            c.quadraticCurveTo(20, 5, 20, 7); c.lineTo(20, 14);
            c.quadraticCurveTo(20, 16, 18, 16); c.lineTo(11, 16); c.lineTo(7, 19.6); c.lineTo(7, 16);
            c.lineTo(6, 16); c.quadraticCurveTo(4, 16, 4, 14); c.lineTo(4, 7); c.quadraticCurveTo(4, 5, 6, 5);
            c.closePath(); c.stroke(); break;
        case "completa":
            linea([4, 9, 4, 4, 9, 4]); linea([15, 4, 20, 4, 20, 9]);
            linea([20, 15, 20, 20, 15, 20]); linea([9, 20, 4, 20, 4, 15]); break;
        case "reducir":
            linea([4, 9, 9, 9, 9, 4]); linea([15, 4, 15, 9, 20, 9]);
            linea([20, 15, 15, 15, 15, 20]); linea([9, 20, 9, 15, 4, 15]); break;
        case "cerrar": linea([6, 6, 18, 18]); linea([18, 6, 6, 18]); break;
        case "ojo":
        case "ojoTachado":
            c.beginPath();
            c.moveTo(3, 12); c.quadraticCurveTo(12, 1.5, 21, 12); c.quadraticCurveTo(12, 22.5, 3, 12);
            c.stroke(); aro(12, 12, 2.7);
            if (icono.nombre === "ojoTachado") linea([5, 19.5, 19, 4.5]);
            break;
        case "ayuda":
            c.beginPath();
            c.arc(12, 8.6, 3.9, Math.PI * 1.05, Math.PI * 0.35, false);
            c.quadraticCurveTo(12, 13, 12, 14.6);
            c.stroke(); punto(12, 18.8, 1.45); break;
        case "info": punto(12, 6, 1.5); linea([12, 11, 12, 18.5]); break;
        case "lupa": aro(10.5, 10.5, 5.6); linea([15, 15, 20, 20]); break;
        case "opciones": punto(12, 5.4, 1.75); punto(12, 12, 1.75); punto(12, 18.6, 1.75); break;
        case "bandera":
            linea([6, 20.5, 6, 4]);
            c.beginPath(); c.moveTo(6, 4.8); c.quadraticCurveTo(9.5, 3, 12.5, 4.8); c.quadraticCurveTo(15.5, 6.6, 19, 4.8);
            c.lineTo(19, 13); c.quadraticCurveTo(15.5, 14.8, 12.5, 13); c.quadraticCurveTo(9.5, 11.2, 6, 13); c.stroke(); break;
        case "prohibido": aro(12, 12, 7.6); linea([6.7, 17.3, 17.3, 6.7]); break;
        case "quitarPersona":
            c.beginPath(); c.arc(9.5, 8.2, 3.7, 0, Math.PI * 2); c.stroke();
            c.beginPath(); c.arc(9.5, 20.4, 6.6, Math.PI, 0, false); c.stroke(); linea([15.6, 9.2, 21, 9.2]); break;
        case "hecho": linea([5, 12.8, 10, 17.8, 19, 7.2]); break;
        case "menos": linea([5, 12, 19, 12]); break;
        case "mas": linea([12, 5, 12, 19]); linea([5, 12, 19, 12]); break;
        case "panel":
            c.beginPath(); c.rect(4, 5, 16, 14); c.stroke(); linea([14, 5, 14, 19]); break;
        case "candado":
            c.beginPath(); c.rect(5.5, 11, 13, 9); c.stroke();
            c.beginPath(); c.moveTo(8, 11); c.lineTo(8, 8.5); c.arc(12, 8.5, 4, Math.PI, 0, false); c.lineTo(16, 11); c.stroke(); break;
        case "persona":
            c.beginPath(); c.arc(12, 8.2, 3.9, 0, Math.PI * 2); c.fill();
            c.beginPath(); c.arc(12, 20.6, 7.4, Math.PI, 0, false); c.closePath(); c.fill(); break;
        case "lapiz": linea([5, 19, 6, 15, 16, 5, 19, 8, 9, 18, 5, 19]); break;
        case "basura":
            linea([4.5, 7, 19.5, 7]); linea([9.5, 7, 9.5, 4.5, 14.5, 4.5, 14.5, 7]);
            linea([6.5, 7, 7.5, 20, 16.5, 20, 17.5, 7]); break;
        case "refrescar":
            c.beginPath(); c.arc(12, 12, 7, -0.5, Math.PI * 1.55, false); c.stroke();
            linea([19.5, 4.5, 18.4, 8.8, 14.2, 8]); break;
        }
    }
}
