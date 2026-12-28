import QtQuick
import QtQuick.Shapes
import qs.common
import qs.common.options
import qs.services

// The time on the desktop: "digital", with the date, "stacked" or "hands". No seconds.
Item {
    id: clock
    required property string version
    required property bool wide
    required property date now
    // No room for AM and PM
    readonly property string time: Qt.formatTime(now, ModuleOptions.twelveHour ? "h:mm AP" : "HH:mm").replace(/[^\d:].*$/, "")

    Loader {
        anchors { fill: parent; margins: Theme.widgetGap }
        sourceComponent: clock.version === "hands" ? hands : clock.version === "stacked" ? stacked : digital
    }

    component Digits: Label {
        required property int size
        width: parent.width
        height: 0.8 * size   // the digits, without the room above and below them
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: size
        font.weight: Theme.strongWeight
        font.letterSpacing: -0.02 * size
        fontSizeMode: Text.HorizontalFit   // another font may be wider
    }

    Component {
        id: digital
        Item {
            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.widgetGap / 2
                Digits {
                    size: clock.wide ? Theme.widgetExtraLargeDigits : Theme.widgetDigits
                    text: clock.time
                    font.features: ({ "tnum": 0 })   // it changes once a minute: a narrow 1 leaves no hole
                }
                Label {
                    readonly property var names: Days.names
                    // The long date as the language writes it, without the year at either end
                    readonly property string longDate: names.dateFormat(Locale.LongFormat)
                        .replace(/^y+[^Md]*/, "").replace(/(\s|,|'[^']*')*y.*$/, "")
                    width: parent.width
                    text: clock.wide ? clock.now.toLocaleDateString(names, longDate)
                        : Days.short(clock.now.getDay()) + " " + clock.now.getDate() + " "
                            + names.monthName(clock.now.getMonth(), Locale.ShortFormat).slice(0, 3)
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: clock.wide ? Theme.largeFontSize : Theme.fontSize
                    font.variableAxes: TextLine.cut(clock.wide ? Theme.largeFontSize : Theme.fontSize)
                    color: Theme.dimmed
                    elide: Text.ElideRight
                }
            }
        }
    }

    Component {
        id: stacked
        Item {
            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.widgetGap / 2
                Digits { size: Theme.widgetLargeDigits; text: clock.time.split(":")[0] }
                Digits { size: Theme.widgetLargeDigits; text: clock.time.split(":")[1] ?? ""; color: Theme.dimmed }
            }
        }
    }

    Component {
        id: hands
        Item {
            id: dial
            readonly property real half: Math.min(width, height) / 2
            readonly property real minutes: clock.now.getMinutes()

            function marks(wanted) {   // one path for all of the hours, and one for the other minutes
                let path = "";
                for (let i = 0; i < 60; i++) {
                    if ((i % 5 === 0) !== wanted) continue;
                    const angle = i * Math.PI / 30, inner = half * (wanted ? 0.87 : 0.94);
                    path += `M${half + (half - 1) * Math.sin(angle)} ${half - (half - 1) * Math.cos(angle)}`
                          + `L${half + inner * Math.sin(angle)} ${half - inner * Math.cos(angle)}`;
                }
                return path;
            }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: Theme.disabled; strokeWidth: 1; fillColor: "transparent"; PathSvg { path: dial.marks(false) } }
                ShapePath { strokeColor: Theme.text; strokeWidth: 2; fillColor: "transparent"; PathSvg { path: dial.marks(true) } }
            }
            component Hand: Rectangle {
                required property real reach   // of the half of the dial
                x: dial.half - width / 2
                y: dial.half - height
                height: dial.half * reach
                radius: width / 2
                color: Theme.text
                antialiasing: true
                transformOrigin: Item.Bottom
            }
            Hand { width: 5; reach: 0.5; rotation: (clock.now.getHours() % 12) * 30 + dial.minutes / 2 }
            Hand { width: 3.5; reach: 0.78; rotation: dial.minutes * 6 }
            Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 4.5; color: Theme.text }
        }
    }
}
