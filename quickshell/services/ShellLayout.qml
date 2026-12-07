pragma Singleton

import Quickshell
import QtQuick
import qs.config

Singleton {
    id: root

    signal pageRequested(string pageId, var targetScreen, bool toggle)
    signal closeRequested()

    function requestPage(pageId, targetScreen = ShellActions.focusedScreen()) {
        pageRequested(pageId, targetScreen, false);
    }

    function togglePage(pageId, targetScreen = ShellActions.focusedScreen()) {
        pageRequested(pageId, targetScreen, true);
    }
}
