import QtQuick
import QtQuick.Shapes

// kyma's login screen: the same look as its lock screen (lock/hyprlock.conf), so logging in and
// unlocking feel like one thing. A greeter cannot import Quickshell, so the values of
// common/Theme.qml and the spring of common/Spring.qml are copied here. Sizes are in physical
// pixels, as in hyprlock.
Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#0c1012"   // under the wallpaper, and in its place when there is none

    readonly property color text: Qt.rgba(1, 1, 1, 0.92)
    readonly property color dimmed: Qt.rgba(1, 1, 1, 0.60)
    readonly property color disabled: Qt.rgba(1, 1, 1, 0.35)
    readonly property color alert: "#ff6961"
    readonly property string font: "SF Pro Text"

    // Who logs in: the last one, and the others in turn when the name is clicked
    property int user: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    readonly property var person: people.count ? people.itemAt(user) : null
    Repeater {
        id: people
        model: userModel
        Item { readonly property string login: model.name; readonly property string shown: model.realName || model.name }
    }

    // Moves `value` towards `target` like a spring (common/Spring.qml): 0.4 s, almost no bounce.
    // Runs only while moving.
    component Spring: FrameAnimation {
        id: spring
        property real target: 0
        property real value: 0
        property real velocity: 0
        onTargetChanged: start()
        onTriggered: {
            const dt = Math.min(frameTime, 0.032) / 4;
            for (let i = 0; i < 4; i++) {
                velocity += (247 * (target - value) - 28 * velocity) * dt;
                value += velocity * dt;
            }
            const tiny = 0.002 * Math.max(1, Math.abs(target));
            if (Math.abs(target - value) < tiny && Math.abs(velocity) < tiny * 10) {
                stop(); velocity = 0; value = target;
            }
        }
    }
    Spring { id: shown; target: 1 }   // everything comes in together, and goes out on success
    Spring { id: shake }              // the field, after a wrong password: a push the spring brings back
    Spring { id: bump }               // the name, when it changes to another person

    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true   // the image is small and already blurred: scaling it up blurs it more, for free
        opacity: status === Image.Ready ? 1 : 0
    }

    Item {
        anchors.fill: parent
        opacity: shown.value
        scale: 0.96 + 0.04 * shown.value

        Text {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -120
            color: root.text
            font { family: "SF Pro Display"; weight: Font.Medium; pixelSize: 112 }
            renderType: Text.CurveRendering
        }
        Text {
            id: date
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -30
            color: root.dimmed
            font { family: root.font; weight: Font.Medium; pixelSize: 17 }
            renderType: Text.CurveRendering
        }
        // Once a minute, on the minute
        Timer {
            running: true
            triggeredOnStart: true
            onTriggered: {
                const now = new Date();
                clock.text = now.toLocaleTimeString(Qt.locale("C"), "HH:mm");
                date.text = now.toLocaleDateString(Qt.locale("C"), "dddd, d MMMM");
                interval = 60000 - now.getSeconds() * 1000 - now.getMilliseconds() + 50;
                restart();
            }
        }

        // The person, dimmed. With more than one it changes to the next on a click.
        Text {
            id: name
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 40 - 6 * bump.value
            opacity: 1 - 0.6 * bump.value
            text: root.person ? root.person.shown : ""
            color: pick.containsMouse ? root.text : root.dimmed
            font { family: root.font; weight: Font.DemiBold; pixelSize: 17 }
            renderType: Text.CurveRendering
            MouseArea {
                id: pick
                anchors.fill: parent
                anchors.margins: -8
                enabled: people.count > 1
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.next(1)
            }
        }

        // Only an outline, as wide as the time, with the corners of kyma's tiles
        Rectangle {
            id: field
            width: 416
            height: 64
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: shake.value
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 100
            radius: 10
            color: "transparent"
            border { width: 1; color: password.failed ? Qt.rgba(1, 0.41, 0.38, 0.9) : root.disabled }

            TextInput {
                id: password
                property bool failed: false
                anchors.fill: parent
                anchors.margins: 16
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                passwordCharacter: "●"
                color: root.text
                font { family: root.font; weight: Font.Medium; pixelSize: 17; letterSpacing: 4 }
                cursorVisible: false
                cursorDelegate: Item {}
                focus: true
                clip: true
                onTextEdited: failed = false
                onAccepted: if (text !== "" && root.person) sddm.login(root.person.login, text, sessionModel.lastIndex)
                Keys.onUpPressed: root.next(-1)
                Keys.onDownPressed: root.next(1)
            }
            Text {
                anchors.centerIn: parent
                visible: password.text === ""
                text: password.failed ? "Wrong password" : "Password"
                color: password.failed ? root.alert : root.dimmed
                font { family: root.font; weight: Font.Medium; pixelSize: 17 }
                renderType: Text.CurveRendering
            }
        }

        // Turning the computer off or restarting it, dimmed until the pointer is over them
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 64
            spacing: 32
            Repeater {
                model: [
                    { can: sddm.canPowerOff, run: () => sddm.powerOff(), path: "M12 22q-2.075 0-3.9-.788t-3.175-2.137T2.788 15.9T2 12q0-1.825.613-3.463T4.3 5.6q.275-.35.663-.325t.662.275t.363.65t-.263.825q-.8 1.025-1.263 2.288T4 12q0 3.35 2.325 5.675T12 20t5.675-2.325T20 12q0-1.425-.462-2.687t-1.263-2.288q-.35-.425-.262-.825t.362-.65t.663-.275t.662.325q1.075 1.3 1.688 2.938T22 12q0 2.075-.788 3.9t-2.137 3.175t-3.175 2.138T12 22m-.712-9.287Q11 12.425 11 12V3q0-.425.288-.712T12 2t.713.288T13 3v9q0 .425-.288.713T12 13t-.712-.288" },
                    { can: sddm.canReboot, run: () => sddm.reboot(), path: "M12 5V2L8 6l4 4V7c3.31 0 6 2.69 6 6 0 2.97-2.17 5.43-5 5.91v2.02c3.95-.49 7-3.85 7-7.93 0-4.42-3.58-8-8-8m-6 8c0-1.65.67-3.15 1.76-4.24L6.34 7.34C4.9 8.79 4 10.79 4 13c0 4.08 3.05 7.44 7 7.93v-2.02c-2.83-.48-5-2.94-5-5.91" }
                ]
                Shape {
                    required property var modelData
                    visible: modelData.can
                    width: 28
                    height: 28
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: press.containsMouse ? root.text : root.disabled
                        strokeWidth: -1
                        scale: Qt.size(28 / 24, 28 / 24)
                        PathSvg { path: modelData.path }
                    }
                    MouseArea {
                        id: press
                        anchors.fill: parent
                        anchors.margins: -10
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.run()
                    }
                }
            }
        }
    }

    function next(step) {
        if (people.count < 2) return;
        user = (user + step + people.count) % people.count;
        bump.value = 1;   // the new name rises into place
        bump.start();
        password.forceActiveFocus();
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            password.text = "";
            password.failed = true;
            shake.velocity = 900;   // a push sideways; the spring brings it back with a little sway
            shake.start();
        }
        function onLoginSucceeded() { shown.target = 0; }
    }

    Component.onCompleted: { shown.value = 0; shown.start(); password.forceActiveFocus(); }
}
