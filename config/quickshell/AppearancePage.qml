import QtQuick

Column {
    id: page
    property bool fontOpen: false

    spacing: 20

    SettingsSection {
        title: "Text"

        SettingRow {
            label: "Font"
            description: "Used everywhere in the shell"

            MouseArea {
                id: fontBtn
                width: fontBtnRow.implicitWidth + 24
                height: 34
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: page.fontOpen = !page.fontOpen

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: fontBtn.containsMouse || page.fontOpen ? Theme.colors.surfaceContainer : "transparent"
                    border.width: 1
                    border.color: page.fontOpen ? Qt.alpha(Theme.colors.primary, 0.6) : Theme.colors.outlineVariant
                }
                Row {
                    id: fontBtnRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.appearance.font
                        color: Theme.colors.text
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.fontSize.body
                    }
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: page.fontOpen ? "expand_less" : "expand_more"
                        color: Theme.colors.subtext
                    }
                }
            }
        }

        // Font list, opened from the button above
        Item {
            id: picker
            visible: page.fontOpen
            width: parent.width
            height: visible ? 280 : 0

            readonly property var fonts: Qt.fontFamilies().filter(f => f.toLowerCase().includes(fontSearch.text.toLowerCase()))

            Rectangle {
                id: searchBox
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 10
                }
                height: 36
                radius: 10
                color: Theme.colors.surfaceContainerHigh

                Icon {
                    id: searchIcon
                    anchors {
                        left: parent.left
                        leftMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    name: "search"
                    color: Theme.colors.subtext
                }
                TextInput {
                    id: fontSearch
                    anchors {
                        left: searchIcon.right
                        leftMargin: 8
                        right: parent.right
                        rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    color: Theme.colors.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize.body
                    clip: true

                    Text {
                        visible: fontSearch.text === ""
                        text: "Search fonts…"
                        color: Theme.colors.subtext
                        font: fontSearch.font
                    }
                }
            }

            ListView {
                anchors {
                    left: parent.left
                    right: parent.right
                    top: searchBox.bottom
                    bottom: parent.bottom
                    margins: 10
                }
                clip: true
                model: picker.fonts
                boundsBehavior: Flickable.StopAtBounds

                delegate: MouseArea {
                    id: fontRow
                    required property string modelData
                    readonly property bool selected: modelData === Config.appearance.font
                    width: ListView.view.width
                    height: 34
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Config.appearance.font = modelData;
                        page.fontOpen = false;
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: fontRow.selected ? Theme.colors.primary : Theme.colors.surfaceContainerHigh
                        opacity: fontRow.selected || fontRow.containsMouse ? 1 : 0
                    }
                    Text {
                        anchors {
                            left: parent.left
                            leftMargin: 12
                            verticalCenter: parent.verticalCenter
                        }
                        text: fontRow.modelData
                        color: fontRow.selected ? Theme.colors.primaryText : Theme.colors.text
                        font.family: fontRow.modelData  // each font shown in itself
                        font.pixelSize: Theme.fontSize.body
                    }
                }
            }
        }

        SettingRow {
            label: "Mono font"
            description: "Bar labels, clock and numbers"

            SettingChoice {
                // Only the ones installed on this machine
                options: ["JetBrains Mono", "JetBrainsMono Nerd Font", "GeistMono Nerd Font", "DejaVu Sans Mono"].filter(f => Qt.fontFamilies().includes(f)).map(f => ({
                            value: f,
                            label: f.replace(" Nerd Font", " NF")
                        }))
                current: Config.appearance.monoFont
                onChosen: v => Config.appearance.monoFont = v
            }
        }

        SettingRow {
            label: "Clock font"
            description: "The big clock on the dashboard"

            SettingChoice {
                options: ["Noto Serif Display", "Noto Serif", "DejaVu Serif"].filter(f => Qt.fontFamilies().includes(f)).concat([Config.appearance.font]).map(f => ({
                            value: f,
                            label: f === Config.appearance.font ? "Same as text" : f
                        }))
                current: Config.appearance.serifFont
                onChosen: v => Config.appearance.serifFont = v
            }
        }

        SettingRow {
            label: "Text size"
            description: "Scales all text in the shell"

            SettingSlider {
                from: 0.8
                to: 1.6
                step: 0.05
                decimals: 2
                suffix: "×"
                value: Config.appearance.fontScale
                onEdited: v => Config.appearance.fontScale = v
            }
        }
    }

    SettingsSection {
        title: "Workspaces"

        SettingRow {
            label: "Style"
            description: "How the rail draws workspaces"

            Row {
                spacing: 8

                Repeater {
                    model: [
                        { value: "diamonds", label: "Diamonds" },
                        { value: "dots", label: "Dots" },
                        { value: "squares", label: "Squares" },
                        { value: "rings", label: "Rings" },
                        { value: "numbers", label: "Numbers", glyph: "4" },
                        { value: "kanji", label: "Kanji", glyph: "四" },
                    ]
                    delegate: MouseArea {
                        id: styleTile
                        required property var modelData
                        readonly property bool active: Config.bar.workspaceStyle === modelData.value
                        width: 68
                        height: 58
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.bar.workspaceStyle = modelData.value

                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: styleTile.active ? Theme.colors.surfaceContainer : styleTile.containsMouse ? Qt.alpha(Theme.colors.surfaceContainer, 0.5) : "transparent"
                            border.width: 1
                            border.color: styleTile.active ? Qt.alpha(Theme.colors.primary, 0.75) : styleTile.containsMouse ? Theme.colors.outline : Theme.colors.outlineVariant
                        }
                        Item {
                            anchors {
                                horizontalCenter: parent.horizontalCenter
                                top: parent.top
                                topMargin: 10
                            }
                            width: 20
                            height: 20

                            WorkspaceMark {
                                visible: !styleTile.modelData.glyph
                                anchors.centerIn: parent
                                kind: styleTile.modelData.value
                                size: 10
                                filled: true
                                active: styleTile.modelData.value !== "rings"
                                color: styleTile.active ? Theme.colors.primary : Theme.colors.text
                            }
                            Text {
                                visible: !!styleTile.modelData.glyph
                                anchors.centerIn: parent
                                text: styleTile.modelData.glyph ?? ""
                                color: styleTile.active ? Theme.colors.primary : Theme.colors.text
                                font.family: styleTile.modelData.value === "kanji" ? Theme.sealFont : Theme.monoFont
                                font.pixelSize: Theme.fontSize.medium
                            }
                        }
                        Text {
                            anchors {
                                horizontalCenter: parent.horizontalCenter
                                bottom: parent.bottom
                                bottomMargin: 9
                            }
                            text: styleTile.modelData.label.toUpperCase()
                            color: styleTile.active ? Theme.colors.text : Theme.colors.outline
                            font.family: Theme.monoFont
                            font.pixelSize: Math.round(9 * Theme.fontScale)
                            font.letterSpacing: 1.5
                        }
                    }
                }
            }
        }
    }

    SettingsSection {
        title: "Shape"

        SettingRow {
            label: "Corner radius"
            description: "Panels, cards, tiles and popups"

            SettingSlider {
                from: 0
                to: 24
                step: 1
                suffix: " px"
                value: Config.appearance.radius
                onEdited: v => Config.appearance.radius = v
            }
        }
    }

    SettingsSection {
        title: "Frame"

        SettingRow {
            label: "Top band"
            description: "Height of the bar"

            SettingSlider {
                from: 32
                to: 56
                step: 1
                suffix: " px"
                value: Config.appearance.frameTop
                onEdited: v => Config.appearance.frameTop = v
            }
        }
        SettingRow {
            label: "Left band"
            description: "Width of the rail with the workspaces"

            SettingSlider {
                from: 40
                to: 72
                step: 1
                suffix: " px"
                value: Config.appearance.frameLeft
                onEdited: v => Config.appearance.frameLeft = v
            }
        }
        SettingRow {
            label: "Side bands"
            description: "Right and bottom edges, and the gap after the rail"

            SettingSlider {
                from: 0
                to: 24
                step: 1
                suffix: " px"
                value: Config.appearance.frameSide
                onEdited: v => Config.appearance.frameSide = v
            }
        }
        SettingRow {
            label: "Corner marks"
            description: "Thin marks in the corners of the wallpaper"

            SettingSwitch {
                checked: Config.appearance.cornerMarks
                onToggled: v => Config.appearance.cornerMarks = v
            }
        }
        SettingRow {
            label: "Inner corners"
            description: "Rounding where windows meet the frame"

            SettingSlider {
                from: 0
                to: 40
                step: 1
                suffix: " px"
                value: Config.appearance.frameRadius
                onEdited: v => Config.appearance.frameRadius = v
            }
        }
    }

    SettingsSection {
        title: "Seal"

        SettingRow {
            label: "Show seal"
            description: "The stamp at the bottom of the rail; click it for the dashboard"

            SettingSwitch {
                checked: Config.appearance.showSeal
                onToggled: v => Config.appearance.showSeal = v
            }
        }
        SettingRow {
            visible: Config.appearance.showSeal
            label: "Seal text"
            description: "One to four characters"

            Rectangle {
                width: 120
                height: 34
                radius: 8
                color: Theme.colors.surfaceContainerHigh

                TextInput {
                    id: sealInput
                    anchors {
                        fill: parent
                        leftMargin: 10
                        rightMargin: 10
                    }
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    text: Config.appearance.sealText
                    maximumLength: 4
                    color: Theme.colors.text
                    font.family: Theme.sealFont
                    font.pixelSize: Theme.fontSize.body
                    clip: true
                    onEditingFinished: Config.appearance.sealText = text.trim()
                }
            }
        }
    }

    SettingsSection {
        title: "Decorations"

        SettingRow {
            label: "Window effect"
            description: "Glow lights up the focused window in your accent color"

            SettingChoice {
                options: [
                    {
                        value: "none",
                        label: "None"
                    },
                    {
                        value: "shadow",
                        label: "Shadow"
                    },
                    {
                        value: "glow",
                        label: "Glow"
                    },
                ]
                current: Config.hyprland.shadowStyle
                onChosen: v => Config.hyprland.shadowStyle = v
            }
        }

        SettingRow {
            visible: Config.hyprland.shadowStyle === "glow"
            label: "Glow strength"

            SettingSlider {
                from: 0.1
                to: 1
                step: 0.05
                decimals: 2
                value: Config.hyprland.glowStrength
                onEdited: v => Config.hyprland.glowStrength = v
            }
        }

        SettingRow {
            visible: Config.hyprland.shadowStyle !== "none"
            label: Config.hyprland.shadowStyle === "glow" ? "Glow size" : "Shadow size"

            SettingSlider {
                from: 2
                to: 50
                step: 1
                suffix: " px"
                value: Config.hyprland.shadowRange
                onEdited: v => Config.hyprland.shadowRange = v
            }
        }

        SettingRow {
            label: "Window blur"
            description: "Behind see-through windows; the most demanding effect"

            SettingSwitch {
                checked: Config.hyprland.blur
                onToggled: v => Config.hyprland.blur = v
            }
        }

        SettingRow {
            visible: Config.hyprland.blur
            label: "Blur size"

            SettingSlider {
                from: 1
                to: 15
                step: 1
                value: Config.hyprland.blurSize
                onEdited: v => Config.hyprland.blurSize = v
            }
        }

        SettingRow {
            visible: Config.hyprland.blur
            label: "Blur passes"
            description: "More passes look smoother but cost more"

            SettingSlider {
                from: 1
                to: 5
                step: 1
                value: Config.hyprland.blurPasses
                onEdited: v => Config.hyprland.blurPasses = v
            }
        }

        SettingRow {
            label: "Panel transparency"
            description: "The frame, bar popups, dashboard, dock, notifications and OSD"

            SettingSlider {
                from: 0.5
                to: 1
                step: 0.05
                decimals: 2
                value: Config.appearance.panelOpacity
                onEdited: v => Config.appearance.panelOpacity = v
            }
        }

        SettingRow {
            visible: Config.appearance.panelOpacity < 1
            label: "Panel blur"
            description: "Frosted glass behind see-through panels"

            SettingSwitch {
                checked: Config.appearance.panelBlur
                onToggled: v => Config.appearance.panelBlur = v
            }
        }
    }

    SettingsSection {
        title: "Performance"

        SettingRow {
            label: "Live window previews"
            description: "Previews of an app's windows when hovering it in the dock"

            SettingSwitch {
                checked: Config.performance.windowPreviews
                onToggled: v => Config.performance.windowPreviews = v
            }
        }

        SettingRow {
            label: "Blurred album art"
            description: "Background of the Media tab"

            SettingSwitch {
                checked: Config.performance.mediaBlur
                onToggled: v => Config.performance.mediaBlur = v
            }
        }

        SettingRow {
            label: "Audio waveform"
            description: "Runs cava while the Media tab is open"

            SettingSwitch {
                checked: Config.performance.visualizer
                onToggled: v => Config.performance.visualizer = v
            }
        }

        SettingRow {
            label: "System stats refresh"
            description: "How often CPU, memory and network are read"

            SettingChoice {
                options: [
                    {
                        value: 1000,
                        label: "1 s"
                    },
                    {
                        value: 2000,
                        label: "2 s"
                    },
                    {
                        value: 5000,
                        label: "5 s"
                    },
                ]
                current: Config.performance.statsInterval
                onChosen: v => Config.performance.statsInterval = v
            }
        }
    }
}
