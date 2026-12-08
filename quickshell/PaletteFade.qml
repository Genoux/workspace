import QtQuick

// Off until the palette has first loaded: before that, a change is the
// fallback giving way to the real palette, and fading it showed teal on every
// start and reload.
Behavior {
    enabled: Colors.paletteLoaded

    ColorAnimation {
        duration: Colors.paletteFadeDuration
        easing.type: Easing.InOutQuad
    }
}
