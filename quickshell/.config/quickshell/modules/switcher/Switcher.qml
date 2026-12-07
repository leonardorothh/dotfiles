import QtQuick
import qs.components
import qs.config
import qs.services

// Theme and wallpaper switcher, shown by the island in its "switcher" mode.
// Browsing changes nothing on the desktop. Keys:
//   Left / Right  move            Up / Down  theme variant
//   Tab           switch tab      Enter      apply and close
//   Esc           close
FocusScope {
    id: root

    readonly property var tabs: [I18n.tr("Wallpaper"), I18n.tr("Theme")]
    property int current: 0
    readonly property Item page: current === 1 ? themes : wallpapers
    property bool _opening: false

    signal closeRequested

    // Called by the island every time the switcher opens.
    function open(tab) {
        _opening = true;
        current = tab ?? 0;
        Wallpaper.makeThumbnails();
        Wallpaper.refreshCurrent();
        Theme.rescan();
        wallpapers.reset();
        themes.reset();
        keys.forceActiveFocus();
        Qt.callLater(() => root._opening = false);
    }

    implicitWidth: Appearance.switcher.width
    implicitHeight: Appearance.spacing.md * 2 + Appearance.switcher.tabsHeight + Appearance.switcher.itemHeight + Appearance.switcher.captionHeight + Appearance.switcher.chipHeight + Appearance.switcher.hintHeight + Appearance.spacing.sm * 3 + Appearance.spacing.xs

    Item {
        id: keys
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Left:
                root.page.move(-1);
                break;
            case Qt.Key_Right:
                root.page.move(1);
                break;
            case Qt.Key_Up:
                root.page.moveVariant(-1);
                break;
            case Qt.Key_Down:
                root.page.moveVariant(1);
                break;
            case Qt.Key_Tab:
            case Qt.Key_Backtab:
                root.current = 1 - root.current;
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (!event.isAutoRepeat)
                    root.page.activate();
                break;
            case Qt.Key_Escape:
                root.closeRequested();
                break;
            default:
                return;
            }
            event.accepted = true;
        }
    }

    Row {
        id: tabRow
        anchors.top: parent.top
        anchors.topMargin: Appearance.spacing.md
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Appearance.spacing.sm

        Repeater {
            model: root.tabs

            Rectangle {
                required property string modelData
                required property int index
                readonly property bool isSel: index === root.current
                width: tabText.implicitWidth + Appearance.spacing.xl * 2
                height: Appearance.switcher.tabsHeight
                radius: height / 2
                color: isSel ? Colors.primary : Colors.alpha(Colors.foreground, tabArea.containsMouse ? 0.12 : 0.06)

                StyledText {
                    id: tabText
                    anchors.centerIn: parent
                    text: parent.modelData
                    color: parent.isSel ? Colors.onAccent : Colors.foreground
                }
                MouseArea {
                    id: tabArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.current = parent.index
                }
            }
        }
    }

    WallpaperCarousel {
        id: wallpapers
        anchors.top: tabRow.bottom
        anchors.topMargin: Appearance.spacing.sm
        anchors.bottom: hint.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Appearance.spacing.md
        anchors.rightMargin: Appearance.spacing.md
        visible: root.current === 0
        instant: root._opening
        onDone: root.closeRequested()
    }
    ThemeCarousel {
        id: themes
        anchors.fill: wallpapers
        visible: root.current === 1
        instant: root._opening
        onDone: root.closeRequested()
    }

    StyledText {
        id: hint
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Appearance.spacing.md
        width: parent.width
        height: Appearance.switcher.hintHeight
        horizontalAlignment: Text.AlignHCenter
        text: root.current === 1 ? I18n.tr("← → theme  ·  ↑ ↓ variant  ·  Tab switch  ·  Enter apply  ·  Esc close") : I18n.tr("← → wallpaper  ·  Tab switch  ·  Enter apply  ·  Esc close")
        color: Colors.foregroundMuted
        font.pixelSize: Appearance.font.size.small
    }
}
