// EsperaFotogramas.qml — arranca una animación cuando la pantalla ya está pintada.
// El primer fotograma de una página es el caro (texturas, letras, sombreadores): si la
// animación empieza a contar a la vez, en un móvil se come la mitad de su recorrido
// antes de que se vea nada, y parece que da un salto.
import QtQuick

Item {
    id: espera
    signal listo()
    function empezar() { reloj.reset(); reloj.restart(); }
    FrameAnimation {
        id: reloj
        // Dos fotogramas seguidos a ritmo normal; medio segundo como mucho, pero nunca justo
        // detrás de uno largo: si el primero ya se come el medio segundo, el siguiente
        // (subir texturas) también es caro y pillaba a la animación arrancando.
        property int buenos: 0
        onRunningChanged: buenos = 0
        onTriggered: {
            buenos = currentFrame > 0 && frameTime < 0.030 ? buenos + 1 : 0;
            if (buenos < 2 && (elapsedTime < 0.5 || currentFrame < 4) && elapsedTime < 1.2) return;
            stop();
            espera.listo();
        }
    }
}
