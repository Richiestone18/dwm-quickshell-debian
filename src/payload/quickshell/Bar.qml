import QtQuick
import Quickshell
import Quickshell.Io

PanelWindow {
    id: root

    required property var modelData
    required property QtObject theme
    required property string configDir
    required property int currentTag
    property string clockText: ""
    property string metricsText: ""

    screen: modelData
    anchors { top: true; left: true; right: true }
    exclusionMode: ExclusionMode.Auto
    implicitHeight: theme.barHeight
    color: theme.background

    Row {
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Rectangle {
            width: 52
            height: 26
            radius: 5
            color: menuMouse.containsMouse ? root.theme.tagHover : root.theme.accent

            Text {
                anchors.centerIn: parent
                text: "MENU"
                color: root.theme.background
                font { pixelSize: 11; bold: true; family: root.theme.fontFamily }
            }
            Process {
                id: launcher
                command: ["rofi", "-show", "drun", "-config",
                          root.configDir + "/rofi/config.rasi"]
            }
            MouseArea {
                id: menuMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: launcher.running = true
            }
        }

        Repeater {
            model: root.width < 700 ? 5 : 9
            Rectangle {
                width: 26
                height: 24
                radius: 4
                color: root.currentTag === index + 1 ? root.theme.accent
                       : tagMouse.containsMouse ? root.theme.tagHover : root.theme.tagBackground

                Process {
                    id: tagProcess
                    command: ["xdotool", "key", "super+" + (index + 1)]
                }
                Text {
                    anchors.centerIn: parent
                    text: index + 1
                    color: root.currentTag === index + 1 ? root.theme.background : root.theme.foreground
                    font { pixelSize: root.theme.fontSize; family: root.theme.fontFamily }
                }
                MouseArea {
                    id: tagMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: tagProcess.running = true
                }
            }
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16

        Text {
            visible: root.width >= 900
            anchors.verticalCenter: parent.verticalCenter
            text: root.metricsText
            color: root.theme.muted
            font { pixelSize: root.theme.fontSize; family: root.theme.fontFamily }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.clockText
            color: root.theme.accent
            font { pixelSize: root.theme.fontSize; bold: true; family: root.theme.fontFamily }
        }
    }
}
