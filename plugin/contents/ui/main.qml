import QtQuick
import QtQuick.Controls as Controls
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "Entries.js" as Hierarchy
import "CommandEntries.js" as Commands

WallpaperItem {
    id: root
    property bool interactive: false
    property int page: 0
    property var relatedEntry: null
    readonly property rect availableArea: {
        const area = root.parent && root.parent.availableScreenRect
        if (area) {
            // Plasma reports this rectangle relative to the desktop containment.
            const left = Math.max(0, area.x - root.x)
            const top = Math.max(0, area.y - root.y)
            const right = Math.min(root.width, area.x + area.width - root.x)
            const bottom = Math.min(root.height, area.y + area.height - root.y)
            if (right > left && bottom > top)
                return Qt.rect(left, top, right - left, bottom - top)
        }
        return Qt.rect(0, 0, root.width, root.height)
    }
    contextualActions: [toggleAction]

    function showPage(nextPage) {
        if (page === nextPage) return
        relatedEntry = imageCanvas.pinnedSelection()
        imageCanvas.resetHotspots()
        page = nextPage
        transitionTimer.restart()
    }

    PlasmaCore.Action {
        id: toggleAction
        text: root.interactive ? "Désactiver les infos Linux" : "Activer les infos Linux"
        icon.name: "help-about"
        onTriggered: root.interactive = !root.interactive
    }
    onInteractiveChanged: {
        if (!interactive) relatedEntry = null
    }
    Timer {
        id: transitionTimer
        interval: 300
    }
    Rectangle {
        anchors.fill: parent
        color: "#090653"

        Image {
            objectName: "desktopBackground"
            anchors.fill: parent
            // Pre-rendered from wallpaper_haenau.svgz to avoid its filter cost at startup.
            source: "../images/wallpaper_haenau.png"
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            clip: true
        }
    }
    SlideDeck {
        id: slides
        x: root.availableArea.x
        y: root.availableArea.y
        width: root.availableArea.width
        height: root.availableArea.height
        page: root.page
    }
    InteractiveToggle {
        objectName: "interactiveToggle"
        parent: root.parent
        z: 1001
        x: root.x + root.availableArea.x + 16
        y: root.y + root.availableArea.y + 16
        active: root.interactive
        onActivationRequested: enabled => root.interactive = enabled
    }
    Controls.Button {
        objectName: "pageButton"
        parent: root.parent
        z: 1001
        x: root.x + root.availableArea.x + root.availableArea.width - width - 16
        y: root.y + root.availableArea.y + 16
        text: root.page === 0 ? "Commandes →" : "← Hiérarchie"
        Accessible.name: text
        onClicked: root.showPage(root.page === 0 ? 1 : 0)
    }
    InteractiveCanvas {
        id: imageCanvas
        objectName: "imageCanvas"
        parent: root.parent
        z: 1000
        width: slides.paintedRect.width
        height: slides.paintedRect.height
        x: root.x + slides.x + slides.paintedRect.x
        y: root.y + slides.y + slides.paintedRect.y
        visible: root.interactive && !transitionTimer.running
        shortcutsEnabled: root.interactive
        entries: root.page === 0 ? Hierarchy.entries : Commands.entriesFor()
        referenceWidth: 1672
        referenceHeight: 941
        fixedPanel: true
        currentPage: root.page
        relatedEntry: root.relatedEntry
        onRelatedSelectionCleared: root.relatedEntry = null
        onPageRequested: requestedPage => root.showPage(requestedPage)
    }
}
