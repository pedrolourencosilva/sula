import QtQuick
import Quickshell
import qs.common

// The time on the desktop, in digits, with the date. No seconds.
Item {
    id: clock
    required property bool wide
    required property bool covered
    property date now: new Date()
    readonly property int digits: wide ? Theme.widgetExtraLargeDigits : Theme.widgetDigits

    // The long date as the language writes it, without the year at either end
    readonly property string longDate: Qt.locale().dateFormat(Locale.LongFormat)
        .replace(/^y+[^Md]*/, "").replace(/(\s|,|'[^']*')*y.*$/, "")

    // Covered, it stays as it was. A window dragged away gives no event: so it looks, once a minute.
    function tell() { if (covered) Dock.look(); else now = time.date; }
    SystemClock { id: time; precision: SystemClock.Minutes; onDateChanged: clock.tell() }
    onCoveredChanged: tell()

    Column {
        anchors { left: parent.left; right: parent.right; margins: Theme.widgetGap; verticalCenter: parent.verticalCenter }
        spacing: Theme.widgetGap / 2
        Label {
            width: parent.width
            height: 0.8 * clock.digits   // the digits, without the room above and below them
            text: Qt.formatTime(clock.now, ModuleOptions.twelveHour ? "h:mm AP" : "HH:mm").replace(/[^\d:].*$/, "")   // no room for AM and PM
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: clock.digits
            font.weight: Theme.strongWeight
            font.letterSpacing: -0.02 * clock.digits
            font.features: ({ "tnum": 0 })   // it changes once a minute: a narrow 1 leaves no hole
            fontSizeMode: Text.HorizontalFit   // another font may be wider
        }
        Label {
            readonly property var names: Qt.locale()
            width: parent.width
            text: clock.wide ? clock.now.toLocaleDateString(names, clock.longDate)
                : names.dayName(clock.now.getDay(), Locale.ShortFormat).slice(0, 3) + " " + clock.now.getDate() + " "
                    + names.monthName(clock.now.getMonth(), Locale.ShortFormat).slice(0, 3)
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: clock.wide ? Theme.largeFontSize : Theme.fontSize
            color: Theme.dimmed
            elide: Text.ElideRight
        }
    }
}
