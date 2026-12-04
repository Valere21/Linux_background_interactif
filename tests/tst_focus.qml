import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import QtTest

TestCase {
    id: testCase
    name: "WallpaperFocus"
    width: 1200
    height: 700
    visible: true
    when: windowShown

    Component {
        id: fixtureComponent
        Item {
            width: testCase.width
            height: testCase.height
            property alias wallpaper: loader.item
            property alias loader: loader
            property alias focusOwner: focusOwner
            Loader {
                id: loader
                anchors.fill: parent
                property rect availableScreenRect
                source: "../plugin/contents/ui/main.qml"
            }
            Controls.Button {
                id: focusOwner
                z: 2000
                x: 500; y: 10
                text: "Desktop control"
            }
        }
    }
    property var fixture
    property var wallpaper
    property var canvas
    Component {
        id: otherWindowComponent
        Window {
            id: otherWindow
            width: 200
            height: 100
            transientParent: null
            property int presses: 0
            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    ++otherWindow.presses
                    event.accepted = true
                }
            }
        }
    }
    function init() {
        fixture = createTemporaryObject(fixtureComponent, testCase)
        verify(fixture !== null)
        tryCompare(fixture.loader, "status", Loader.Ready)
        wallpaper = fixture.wallpaper
        canvas = findChild(wallpaper, "imageCanvas")
        verify(canvas !== null)
        wallpaper.interactive = true
        fixture.focusOwner.forceActiveFocus()
    }
    function firstHotspot() {
        for (const child of canvas.children) {
            if (child.entry && child.close) return child
        }
        fail("No hotspot found")
    }
    function test_wallpaper_layout_data() {
        return [
            { tag: "bottom panel", width: 1920, height: 1080, area: Qt.rect(0, 0, 1920, 1034) },
            { tag: "left panel", width: 1280, height: 1024, area: Qt.rect(48, 0, 1232, 1024) },
            { tag: "ultrawide", width: 3440, height: 1440, area: Qt.rect(0, 0, 3440, 1440) },
            { tag: "portrait with top and right panels", width: 1080, height: 1920, area: Qt.rect(0, 90, 1000, 1830) }
        ]
    }
    function verifyLayout(item, area) {
        const layer = findChild(item, "imageCanvas")
        const scale = Math.min(area.width / 1672, area.height / 941)
        fuzzyCompare(layer.width, 1672 * scale, 0.01)
        fuzzyCompare(layer.height, 941 * scale, 0.01)
        fuzzyCompare(layer.x, item.x + area.x + (area.width - layer.width) / 2, 0.01)
        fuzzyCompare(layer.y, item.y + area.y + (area.height - layer.height) / 2, 0.01)

        const toggle = findChild(item, "interactiveToggle")
        const button = findChild(item, "pageButton")
        compare(toggle.x, item.x + area.x + 16)
        compare(toggle.y, item.y + area.y + 16)
        compare(button.x + button.width, item.x + area.x + area.width - 16)
        compare(button.y, toggle.y)

        const background = findChild(item, "desktopBackground")
        verify(background !== null)
        tryCompare(background, "status", Image.Ready)
        compare(background.x, 0)
        compare(background.y, 0)
        compare(background.width, item.width)
        compare(background.height, item.height)
        verify(background.paintedWidth >= item.width - 0.01)
        verify(background.paintedHeight >= item.height - 0.01)
    }
    function test_wallpaper_layout(data) {
        fixture.width = data.width
        fixture.height = data.height
        fixture.loader.availableScreenRect = data.area

        for (const page of [0, 1]) {
            wallpaper.showPage(page)
            tryCompare(canvas, "visible", true)
            verifyLayout(wallpaper, data.area)
        }
    }
    function test_screen_geometries_update_independently() {
        const second = createTemporaryObject(fixtureComponent, testCase, { x: -1130, y: 300, width: 900, height: 1600 })
        verify(second !== null)
        tryCompare(second.loader, "status", Loader.Ready)
        verifyLayout(second.wallpaper, Qt.rect(0, 0, 900, 1600))

        const firstArea = Qt.rect(0, 0, 1200, 650)
        fixture.loader.availableScreenRect = firstArea
        verifyLayout(wallpaper, firstArea)

        // The work area and the wallpaper can resize in separate updates.
        fixture.width = 700
        fixture.height = 1200
        verifyLayout(wallpaper, Qt.rect(0, 0, 700, 650))
        const rotatedArea = Qt.rect(0, 50, 700, 1150)
        fixture.loader.availableScreenRect = rotatedArea
        verifyLayout(wallpaper, rotatedArea)
        verifyLayout(second.wallpaper, Qt.rect(0, 0, 900, 1600))
    }
    function test_hover_and_pin_preserve_focus() {
        const hotspot = firstHotspot()
        mouseMove(hotspot, 5, 5)
        verify(hotspot.shown)
        verify(fixture.focusOwner.activeFocus)
        mouseClick(hotspot, 5, 5)
        verify(hotspot.pinned)
        verify(fixture.focusOwner.activeFocus)
        keyClick(Qt.Key_Escape)
        verify(!hotspot.shown)
    }
    function test_toggle_keeps_keyboard_focus() {
        const toggle = findChild(wallpaper, "interactiveToggle")
        toggle.forceActiveFocus()
        keyClick(Qt.Key_Space)
        compare(wallpaper.interactive, false)
        keyClick(Qt.Key_Space)
        compare(wallpaper.interactive, true)
        wait(0) // Flush the deferred focus changes used by the old implementation.
        verify(toggle.activeFocus)
        keyClick(Qt.Key_Right)
        compare(wallpaper.page, 1)
    }
    function test_page_button_keeps_focus_after_transition() {
        const button = findChild(wallpaper, "pageButton")
        button.forceActiveFocus()
        keyClick(Qt.Key_Space)
        compare(wallpaper.page, 1)
        tryCompare(canvas, "visible", true)
        verify(button.activeFocus)
        keyClick(Qt.Key_Left)
        compare(wallpaper.page, 0)
    }
    function test_escape_and_navigation_during_transition() {
        const hotspot = firstHotspot()
        canvas.toggleHotspot(hotspot)
        wallpaper.showPage(1)
        verify(!canvas.visible)
        verify(wallpaper.relatedEntry !== null)
        keyClick(Qt.Key_Escape)
        compare(wallpaper.relatedEntry, null)
        keyClick(Qt.Key_Left)
        compare(wallpaper.page, 0)
        keyClick(Qt.Key_Right)
        compare(wallpaper.page, 1)
        tryCompare(canvas, "visible", true)
        verify(fixture.focusOwner.activeFocus)
    }
    function test_scroll_view_focus_keeps_shortcuts() {
        const hotspot = firstHotspot()
        canvas.toggleHotspot(hotspot)
        const panel = findChild(canvas, "fixedInfoPanel")
        const scroll = findChild(panel, "infoScroll")
        scroll.forceActiveFocus()
        verify(scroll.activeFocus)
        tryVerify(() => scroll.contentItem.contentHeight > scroll.contentItem.height)
        mouseWheel(scroll, scroll.width / 2, scroll.height / 2, 0, -120)
        tryVerify(() => scroll.contentItem.contentY > 0)
        keyClick(Qt.Key_Right)
        compare(wallpaper.page, 1)
        keyClick(Qt.Key_Escape)
        compare(wallpaper.relatedEntry, null)
        tryCompare(canvas, "visible", true)
        verify(!panel.visible)
        keyClick(Qt.Key_Left)
        compare(wallpaper.page, 0)
    }
    function test_shortcuts_stay_in_the_desktop_window() {
        const hotspot = firstHotspot()
        canvas.toggleHotspot(hotspot)
        const desktopWindow = fixture.Window.window
        const otherWindow = createTemporaryObject(otherWindowComponent, null)
        verify(otherWindow !== null)
        try {
            otherWindow.show()
            otherWindow.requestActivate()
            tryCompare(otherWindow, "active", true)
            keyClick(Qt.Key_Escape)
            keyClick(Qt.Key_Right)
            keyClick(Qt.Key_Left)
            compare(otherWindow.presses, 3)
            compare(wallpaper.page, 0)
            verify(hotspot.pinned && hotspot.shown)
        } finally {
            otherWindow.close()
            desktopWindow.requestActivate()
        }
        tryCompare(desktopWindow, "active", true)
        keyClick(Qt.Key_Escape)
        verify(!hotspot.shown)
        keyClick(Qt.Key_Right)
        compare(wallpaper.page, 1)
    }
}
