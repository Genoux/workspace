//@ pragma UseQApplication

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.capture
import qs.components
// Loaded only when requested through the component-gallery IPC target.
import qs.debug
import qs.island
import qs.launcher
import qs.lock
import qs.notifications
import qs.osd
import qs.overview
import qs.rail
import qs.services as Services
import qs.wallpaper

ShellRoot {
    Services.FirstUpdateCheck {
        online: Services.Network.isOnline
    }

    Services.IconThemeRestart {
        locked: SessionLock.sessionLocked
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            Services.ShellLayout.togglePage("clipboard")
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            Services.Launcher.toggle()
        }
    }

    IpcHandler {
        target: "overview"

        function toggle(): void {
            Services.Overview.toggle()
        }

        function open(): void {
            Services.Overview.open()
        }

        function close(): void {
            Services.Overview.close()
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            Services.ShellLayout.togglePage("notifications")
        }

        function toggleDoNotDisturb(): void {
            Services.NotificationCenter.setDoNotDisturb(!Services.NotificationCenter.doNotDisturb)
        }

        function clearSystemUpdate(): void {
            Services.NotificationCenter.clearSystemUpdate()
        }
    }

    IpcHandler {
        target: "updates"

        function toggle(): void {
            Services.ShellLayout.togglePage("updates")
        }

        function updateAvailable(): bool {
            return Services.Updates.updateAvailable
        }
    }

    IpcHandler {
        target: "powermenu"

        function toggle(): void {
            Services.ShellLayout.togglePage("power")
        }
    }

    // The capture scripts own grim, slurp, and the recorder; they report back
    // here. Best-effort by design: a dead shell must not fail a capture.
    IpcHandler {
        target: "capture"

        function saved(path: string): void {
            Services.CaptureState.present(path)
        }

        function countdown(seconds: int): void {
            Services.CaptureState.showCountdown(seconds)
        }

        function delay(): int {
            return Services.CaptureState.delaySeconds
        }
    }

    // The media keys resolve their target here rather than through
    // `playerctl --player=playerctld`, so a key press always acts on the
    // player the bar is showing.
    IpcHandler {
        target: "media"

        function playPause(): void {
            Services.MediaPlayers.togglePlayback()
        }

        function next(): void {
            Services.MediaPlayers.next()
        }

        function previous(): void {
            Services.MediaPlayers.previous()
        }
    }

    IpcHandler {
        target: "shell"

        function openIsland(pageId: string): void {
            Services.ShellLayout.requestPage(pageId)
        }

        function toggleIsland(pageId: string): void {
            Services.ShellLayout.togglePage(pageId)
        }

        function closeIsland(): void {
            Services.ShellLayout.closeRequested()
        }
    }

    // system-lock's first choice; it falls back to the standalone lock.qml
    // when the bar does not answer.
    IpcHandler {
        target: "lock"

        function lock(): void {
            SessionLock.lock()
        }
    }

    WlSessionLock {
        locked: SessionLock.sessionLocked

        WlSessionLockSurface {
            id: lockSurface

            // Transparent beneath LockSurface: with session_lock_xray the
            // island shows through where the backdrop leaves it uncovered.
            color: "transparent"

            LockSurface {
                anchors.fill: parent
                context: SessionLock.context
                shown: SessionLock.active
                islandShape: SessionLock.islandShapes[lockSurface.screen ? lockSurface.screen.name : ""] ?? null
            }
        }
    }

    IpcHandler {
        target: "components"

        function toggle(): void {
            Services.ComponentGallery.toggle()
        }
    }

    IpcHandler {
        target: "rail"

        function toggle(): void {
            Services.SideRail.toggle()
        }

        function open(pageId: string): void {
            Services.SideRail.requestPage(pageId)
        }
    }

    // Built only while the rail is on, so the island mode pays nothing for it.
    LazyLoader {
        active: Services.SideRail.railMounted

        Variants {
            model: Quickshell.screens

            SideRailWindow {
                required property var modelData
                screen: modelData
            }
        }
    }

    Variants {
        model: Quickshell.screens

        WallpaperWindow {
            required property var modelData
            screen: modelData
        }
    }

    // Rail mode swaps the island out entirely, reserved space and all.
    Variants {
        model: Services.SideRail.islandMounted ? Quickshell.screens : []

        Island {
            required property var modelData
            screen: modelData
        }
    }

    // Everything but the island is built in the background after the first
    // frame: building it up front held the island back by ~230 ms per login
    // (measured on the laptop), and loading it async keeps the first open instant.
    LazyLoader {
        loading: true

        Scope {
            Variants {
                model: Quickshell.screens

                ComponentGalleryWindow {
                    required property var modelData
                    screen: modelData
                    active: Services.ComponentGallery.visible
                        && Services.ComponentGallery.screen === modelData
                }
            }

            Variants {
                model: Quickshell.screens

                Backdrop {
                    required property var modelData

                    screen: modelData
                    active: Services.Launcher.visible && Services.Launcher.screen === modelData
                    layerNamespace: "launcher-backdrop"
                    onDismissed: Services.Launcher.close()
                }
            }

            Variants {
                model: Quickshell.screens

                LauncherWindow {
                    required property var modelData
                    screen: modelData
                    active: Services.Launcher.visible && Services.Launcher.screen === modelData
                }
            }

            Variants {
                model: Quickshell.screens

                OverviewWindow {
                    required property var modelData
                    screen: modelData
                }
            }

            Variants {
                model: Quickshell.screens

                VolumeOsdWindow {
                    required property var modelData
                    screen: modelData
                }
            }

            Variants {
                model: Quickshell.screens

                CaptureCountdownWindow {
                    required property var modelData
                    screen: modelData
                    active: Services.CaptureState.countdownVisible
                        && Services.CaptureState.countdownScreen === modelData
                }
            }

            Variants {
                model: Quickshell.screens

                CapturePreviewWindow {
                    required property var modelData
                    screen: modelData
                    active: Services.CaptureState.previewVisible
                        && Services.CaptureState.screen === modelData
                        && Services.CaptureState.captures.length > 0
                }
            }
        }
    }
}
