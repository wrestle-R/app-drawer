pragma ComponentBehavior: Bound

import Qt.labs.synchronizer
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Wrapper
    id: root

    readonly property string xdgConfigHome: Directories.config
    readonly property int typingDebounceInterval: 100
    readonly property int typingResultLimit: 15 // Should be enough to cover the whole view

    property string searchingText: LauncherSearch.query
    readonly property string cleanedQuery: {
        const p = Config.options.search.prefix;
        return StringUtils.cleanOnePrefix(searchingText, [p.action, p.app, p.clipboard, p.emojis, p.math, p.shellCommand, p.webSearch]);
    }
    property bool showResults: searchingText != ""
    readonly property bool clipboardMode: searchingText.startsWith(Config.options.search.prefix.clipboard)
    readonly property bool indexedResults: clipboardMode ||
        searchingText.startsWith(Config.options.search.prefix.emojis)
    property bool clipboardEnterArmed: false
    readonly property bool browsingApps: apps.item?.expanded ?? false

    function activateCurrentResult() {
        if (clearConfirmation.visible) return;
        const item = appResults.itemAtIndex(appResults.currentIndex);
        if (item) item.clicked();
    }

    function handleClipboardKeyPress(event) {
        if (!root.showResults && event.key === Qt.Key_Down && apps.item) {
            apps.item.focusGrid();
            event.accepted = true;
            return true;
        }
        if (!root.clipboardMode) return false;
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            if (appResults.count > 0) {
                const step = event.key === Qt.Key_Down ? 1 : -1;
                appResults.currentIndex = Math.max(0, Math.min(appResults.count - 1, appResults.currentIndex + step));
                appResults.positionViewAtIndex(appResults.currentIndex, ListView.Contain);
            }
            event.accepted = true;
            return true;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!event.isAutoRepeat) root.clipboardEnterArmed = true;
            event.accepted = true;
            return true;
        }
        return false;
    }

    function handleClipboardKeyRelease(event) {
        if (!root.clipboardMode || (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)) return;
        event.accepted = true;
        if (event.isAutoRepeat || !root.clipboardEnterArmed) return;
        root.clipboardEnterArmed = false;
        root.activateCurrentResult();
    }

    Connections {
        target: GlobalStates
        function onOverviewOpenChanged() {
            if (!GlobalStates.overviewOpen) {
                root.clipboardEnterArmed = false;
                clearConfirmation.close();
            }
        }
    }
    implicitWidth: searchWidgetContent.implicitWidth + Appearance.sizes.elevationMargin * 2
    implicitHeight: Math.max(clearConfirmation.visible ? 260 : 0, searchWidgetContent.implicitHeight + searchBar.verticalPadding * 2 + Appearance.sizes.elevationMargin * 2)

    function focusFirstItem() {
        appResults.currentIndex = 0;
    }

    function focusSearchInput() {
        searchBar.forceFocus();
    }

    function disableExpandAnimation() {
        searchBar.animateWidth = false;
    }

    function cancelSearch() {
        searchBar.searchInput.selectAll();
        LauncherSearch.query = "";
        searchBar.animateWidth = true;
    }

    function setSearchingText(text) {
        searchBar.searchInput.text = text;
        LauncherSearch.query = text;
    }

    Keys.onReleased: event => root.handleClipboardKeyRelease(event)

    Keys.onPressed: event => {
        if (root.handleClipboardKeyPress(event)) return;
        // Prevent Esc and Backspace from registering
        if (event.key === Qt.Key_Escape)
            return;

        // Handle Backspace: focus and delete character if not focused
        if (event.key === Qt.Key_Backspace) {
            if (!searchBar.searchInput.activeFocus) {
                root.focusSearchInput();
                if (event.modifiers & Qt.ControlModifier) {
                    // Delete word before cursor
                    let text = searchBar.searchInput.text;
                    let pos = searchBar.searchInput.cursorPosition;
                    if (pos > 0) {
                        // Find the start of the previous word
                        let left = text.slice(0, pos);
                        let match = left.match(/(\s*\S+)\s*$/);
                        let deleteLen = match ? match[0].length : 1;
                        searchBar.searchInput.text = text.slice(0, pos - deleteLen) + text.slice(pos);
                        searchBar.searchInput.cursorPosition = pos - deleteLen;
                    }
                } else {
                    // Delete character before cursor if any
                    if (searchBar.searchInput.cursorPosition > 0) {
                        searchBar.searchInput.text = searchBar.searchInput.text.slice(0, searchBar.searchInput.cursorPosition - 1) + searchBar.searchInput.text.slice(searchBar.searchInput.cursorPosition);
                        searchBar.searchInput.cursorPosition -= 1;
                    }
                }
                // Always move cursor to end after programmatic edit
                searchBar.searchInput.cursorPosition = searchBar.searchInput.text.length;
                event.accepted = true;
            }
            // If already focused, let TextField handle it
            return;
        }

        // Only handle visible printable characters (ignore control chars, arrows, etc.)
        if (event.text && event.text.length === 1 && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Return && event.key !== Qt.Key_Delete && event.text.charCodeAt(0) >= 0x20) // ignore control chars like Backspace, Tab, etc.
        {
            if (!searchBar.searchInput.activeFocus) {
                root.focusSearchInput();
                // Insert the character at the cursor position
                searchBar.searchInput.text = searchBar.searchInput.text.slice(0, searchBar.searchInput.cursorPosition) + event.text + searchBar.searchInput.text.slice(searchBar.searchInput.cursorPosition);
                searchBar.searchInput.cursorPosition += 1;
                event.accepted = true;
                root.focusFirstItem();
            }
        }
    }

    Dialog {
        id: clearConfirmation
        objectName: "clearClipboardConfirmation"
        parent: root
        anchors.centerIn: parent
        width: Math.min(root.width - 32, 410)
        modal: true
        focus: true
        z: 1000
        padding: 20
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        header: null
        footer: null

        background: Rectangle {
            color: Appearance.colors.colLayer2Base
            radius: Appearance.rounding.normal
            border.width: 1
            border.color: Appearance.colors.colOutlineVariant
        }

        Overlay.modal: Rectangle {
            color: Appearance.colors.colScrim
        }

        contentItem: ColumnLayout {
            spacing: 16
            StyledText {
                Layout.fillWidth: true
                text: Translation.tr("Clear clipboard history?")
                font.pixelSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colOnLayer2
                wrapMode: Text.Wrap
            }
            StyledText {
                Layout.fillWidth: true
                text: Cliphist.entries.length === 1
                    ? Translation.tr("Delete this history item? Pinned items will be kept.")
                    : Translation.tr("Delete all %1 history items? Pinned items will be kept.").arg(Cliphist.entries.length)
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnLayer2
                wrapMode: Text.Wrap
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                DialogButton {
                    id: cancelClear
                    objectName: "cancelClipboardClear"
                    buttonText: Translation.tr("Cancel")
                    onClicked: clearConfirmation.reject()
                    Keys.onReturnPressed: clearConfirmation.reject()
                    Keys.onEnterPressed: clearConfirmation.reject()
                }
                DialogButton {
                    objectName: "confirmClipboardClear"
                    buttonText: Translation.tr("Clear history")
                    colEnabled: Appearance.m3colors.m3error
                    colText: Appearance.m3colors.m3error
                    enabled: !Cliphist.clearingHistory
                    onClicked: clearConfirmation.accept()
                    Keys.onReturnPressed: clearConfirmation.accept()
                    Keys.onEnterPressed: clearConfirmation.accept()
                }
            }
        }

        onOpened: {
            root.clipboardEnterArmed = false;
            cancelClear.forceActiveFocus();
        }
        onAccepted: Cliphist.wipe()
        onClosed: {
            root.clipboardEnterArmed = false;
            if (GlobalStates.overviewOpen) root.focusSearchInput();
        }
    }

    StyledRectangularShadow {
        target: searchWidgetContent
    }
    Rectangle { // Background
        id: searchWidgetContent
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: Appearance.sizes.elevationMargin
        }
        clip: true
        implicitWidth: Math.min(720, Screen.width - 48)
        implicitHeight: columnLayout.implicitHeight
        radius: 26
        border.width: 1
        border.color: Appearance.colors.colLayer2
        color: Appearance.colors.colBackgroundSurfaceContainer

        Behavior on implicitHeight {
            id: searchHeightBehavior
            enabled: GlobalStates.overviewOpen && root.showResults
            NumberAnimation { duration: 135; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            id: columnLayout
            width: searchWidgetContent.width - 16
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
            }
            spacing: 0

            // clip: true
            layer.enabled: root.showResults
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: searchWidgetContent.width
                    height: searchWidgetContent.height
                    radius: searchWidgetContent.radius
                }
            }

            SearchBar {
                id: searchBar
                transform: Scale {
                    origin.x: searchBar.width / 2
                    xScale: root.clipboardMode && GlobalStates.overviewOpen ? 1 : 0.98
                    Behavior on xScale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
                onActivateSelection: root.activateCurrentResult()
                onClearHistoryRequested: {
                    if (!Cliphist.clearingHistory && Cliphist.entries.length > 0)
                        clearConfirmation.open();
                }
                onSearchKeyPressed: event => root.handleClipboardKeyPress(event)
                onSearchKeyReleased: event => root.handleClipboardKeyRelease(event)
                property real verticalPadding: 4
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 4
                Layout.topMargin: verticalPadding
                Layout.bottomMargin: verticalPadding
                Synchronizer on searchingText {
                    property alias source: root.searchingText
                }
            }

            Loader {
                id: apps
                Layout.fillWidth: true
                Layout.margins: 8
                // Keep frequent visits fast, release the delegates on a long break.
                active: true
                asynchronous: !visible
                onVisibleChanged: {
                    if (visible) {
                        expireDrawer.stop();
                        active = true;
                    } else expireDrawer.restart();
                }
                Timer {
                    id: expireDrawer
                    interval: 60000
                    running: !apps.visible
                    onTriggered: if (!apps.visible) apps.active = false
                }
                visible: GlobalStates.overviewOpen && !root.showResults
                sourceComponent: AppDrawer { onReturnToSearch: root.focusSearchInput() }
            }

            StyledText {
                visible: root.clipboardMode && LauncherSearch.results.length === 0
                Layout.fillWidth: true
                Layout.leftMargin: 18
                Layout.rightMargin: 18
                Layout.topMargin: 14
                Layout.bottomMargin: 18
                text: Translation.tr("No clipboard items found.")
                wrapMode: Text.Wrap
                color: Appearance.colors.colSubtext
                font.pixelSize: Appearance.font.pixelSize.small
            }

            Rectangle {
                // Separator
                visible: root.showResults
                Layout.fillWidth: true
                height: 1
                color: Appearance.colors.colOutlineVariant
            }

            ListView { // App results
                id: appResults
                opacity: root.clipboardMode && !GlobalStates.overviewOpen ? 0 : 1
                onVisibleChanged: if (visible && root.clipboardMode) reveal.restart()
                NumberAnimation { id: reveal; target: appResults; property: "opacity"; from: 0.5; to: 1; duration: 120 }
                visible: root.showResults
                Layout.fillWidth: true
                implicitHeight: Math.min(600, Screen.height - 190, appResults.contentHeight + topMargin + bottomMargin)
                clip: true
                topMargin: 10
                bottomMargin: 10
                spacing: 2
                KeyNavigation.up: searchBar
                highlightMoveDuration: 100

                onFocusChanged: {
                    if (focus && !root.clipboardMode)
                        appResults.currentIndex = 1;
                }

                Connections {
                    target: root
                    function onSearchingTextChanged() {
                        if (appResults.count > 0)
                            appResults.currentIndex = 0;
                    }
                }

                Timer {
                    id: debounceTimer
                    interval: root.typingDebounceInterval
                    onTriggered: {
                        resultModel.values = LauncherSearch.results ?? [];
                    }
                }

                Connections {
                    target: LauncherSearch
                    function onResultsChanged() {
                        debounceTimer.stop();
                        const prefix = Config.options.search.prefix;
                        if (LauncherSearch.query.startsWith(prefix.clipboard) || LauncherSearch.query.startsWith(prefix.emojis)) {
                            resultModel.values = [];
                            root.focusFirstItem();
                            return;
                        }
                        resultModel.values = LauncherSearch.results.slice(0, root.typingResultLimit);
                        root.focusFirstItem();
                        if (LauncherSearch.results.length > root.typingResultLimit) debounceTimer.restart();
                    }
                }

                // Keep JS callbacks intact and let ListView instantiate only visible rows.
                model: root.indexedResults ? LauncherSearch.results.length : resultModel
                ScriptModel {
                    id: resultModel
                    objectProp: "key"
                }

                delegate: SearchItem {
                    id: searchItem
                    // The selectable item for each search result
                    required property int index
                    required property var modelData
                    anchors.left: parent?.left
                    anchors.right: parent?.right
                    entry: root.indexedResults ? LauncherSearch.resultAt(LauncherSearch.results, index)
                        : modelData instanceof DesktopEntry ? LauncherSearch.resultForApp(modelData) : modelData
                    query: root.cleanedQuery

                    Keys.onReleased: event => root.handleClipboardKeyRelease(event)

                    Keys.onPressed: event => {
                        if (root.handleClipboardKeyPress(event)) return;
                        if (event.key === Qt.Key_Tab) {
                            if (LauncherSearch.results.length === 0)
                                return;
                            const tabbedText = searchItem.entry.name;
                            LauncherSearch.query = tabbedText;
                            searchBar.searchInput.text = tabbedText;
                            event.accepted = true;
                            root.focusSearchInput();
                        }
                    }
                }
            }
        }
    }
}
