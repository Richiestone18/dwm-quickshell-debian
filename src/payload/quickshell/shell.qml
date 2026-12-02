import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    property string metricsText: "CPU --   RAM --   VOL N/A   RED N/A"
    property int currentTag: 0
    readonly property string configDir: {
        let sd = String(Quickshell.shellDir ?? "")
        if (sd.startsWith("file://")) sd = sd.slice(7)
        return sd.substring(0, sd.lastIndexOf("/"))
    }
    property string metricsScript: configDir + "/scripts/metricas.sh"

    Theme { id: theme }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Variants {
        model: Quickshell.screens
        Bar {
            theme: theme
            configDir: root.configDir
            currentTag: root.currentTag
            clockText: Qt.formatDateTime(clock.date, "dd/MM/yyyy hh:mm")
            metricsText: root.metricsText
        }
    }

    Process {
        id: metricsProcess
        command: ["sh", root.metricsScript]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n").filter(line => line !== "")
                if (lines.length === 4)
                    root.metricsText = lines.join("   ")
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!metricsProcess.running) metricsProcess.running = true
    }

    Process {
        id: desktopProcess
        command: ["xprop", "-root", "_NET_CURRENT_DESKTOP"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/=\s*(\d+)/)
                if (match) root.currentTag = Number(match[1]) + 1
            }
        }
    }
    Timer {
        interval: 500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!desktopProcess.running) desktopProcess.running = true
    }
}
