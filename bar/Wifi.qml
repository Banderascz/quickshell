import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: window

    // Vlastnosti předané z hlavního souboru
     property var theme: DefaultTheme {}
    // Výchozí stav: skryto
    visible: false

    // Umístění pod horní lištou vpravo
    anchors {
        top: true
        right: true
    }
    margins {
        top: 22   // 16px výška tvé lišty + 6px mezera
        right: 10
    }

    implicitWidth: 260
    implicitHeight: Math.min(contentCol.implicitHeight + 24, 360)
    color: "transparent"

    // Seznam načtených sítí
    property var networks: []
    property bool scanning: false

    // Veřejná funkce pro otevření/zavření z MouseArea
    function toggle(): void {
        window.visible = !window.visible;
        if (window.visible) {
            refreshNetworks();
        }
    }

    function refreshNetworks(): void {
        scanning = true;
        scanProc.running = true;
    }

    // Načtení sítí přes nmcli
    Process {
        id: scanProc
        // Výstup ve formátu: IN-USE:SSID:SIGNAL:SECURITY
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                window.scanning = false;
                const lines = text.trim().split("\n");
                const list = [];
                const seen = new Set();

                for (const line of lines) {
                    if (!line) continue;
                    // Rozdělení podle neescapované dvojtečky
                    const parts = line.split(":");
                    if (parts.length < 4) continue;

                    const active = parts[0] === "*";
                    const ssid = parts[1];
                    const signal = parseInt(parts[2]) || 0;
                    const security = parts[3];

                    // Přeskočit skryté sítě a duplicity (mesh/repeatery)
                    if (!ssid || seen.has(ssid)) continue;
                    seen.add(ssid);

                    list.push({
                        active: active,
                        ssid: ssid,
                        signal: signal,
                        secure: security !== "" && security !== "--"
                    });
                }

                // Seřadit: připojená síť první, pak podle síly signálu
                list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal));
                window.networks = list;
            }
        }
    }

    // Proces pro připojení k vybrané síti
    Process {
        id: connectProc
        running: false
        onExited: (code) => {
            if (code === 0) {
                window.refreshNetworks();
            }
        }
    }

    // Vizuální tělo widgetu
    Rectangle {
        anchors.fill: parent
        radius: 12
        color: window.theme.bgBase
        border.width: 1
        border.color: window.theme.bgSurface

        ColumnLayout {
            id: contentCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 12
            }
            spacing: 8

            // Hlavička widgetu
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "Wi-Fi sítě"
                    color: window.theme.textPrimary
                    font.family: window.font
                    font.pixelSize: 11
                    font.bold: true
                    Layout.fillWidth: true
                }

                // Tlačítko pro obnovení (Refresh)
                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    color: refreshMouse.containsMouse ? window.theme.bgSurface : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: window.scanning ? "󰔟" : "󰑐"
                        color: window.theme.accentPrimary
                        font.family: window.font
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.refreshNetworks()
                    }
                }
            }

            // Oddělovač
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: window.theme.bgSurface
            }

            // Seznam sítí
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 280)
                clip: true
                spacing: 4
                model: window.networks

                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 28
                    radius: 8
                    color: modelData.active
                           ? window.theme.bgSurface
                           : (itemMouse.containsMouse ? window.theme.bgSurface : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        // Ikona signálu
                        Text {
                            text: {
                                if (modelData.signal >= 80) return "󰤨";
                                if (modelData.signal >= 60) return "󰤥";
                                if (modelData.signal >= 40) return "󰤢";
                                if (modelData.signal >= 20) return "󰤟";
                                return "󰤯";
                            }
                            color: modelData.active ? window.theme.accentGreen : window.theme.textSecondary
                            font.family: window.font
                            font.pixelSize: 12
                        }

                        // Název sítě (SSID)
                        Text {
                            text: modelData.ssid
                            color: modelData.active ? window.theme.accentGreen : window.theme.textPrimary
                            font.family: window.font
                            font.pixelSize: 10
                            font.bold: modelData.active
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        // Ikona zámku pro zabezpečené sítě
                        Text {
                            visible: modelData.secure && !modelData.active
                            text: "󰌾"
                            color: window.theme.textMuted
                            font.family: window.font
                            font.pixelSize: 9
                        }

                        // Fajfka u připojené sítě
                        Text {
                            visible: modelData.active
                            text: "󰄬"
                            color: window.theme.accentGreen
                            font.family: window.font
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!modelData.active) {
                                connectProc.command = ["nmcli", "dev", "wifi", "connect", modelData.ssid];
                                connectProc.running = true;
                            }
                        }
                    }
                }
            }
        }
    }
}
