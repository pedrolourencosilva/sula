import QtQuick
import qs.common
import qs.services

// The question of the installer, for who was not asked there. Asked once: closed, it is a no.
StandingCard {
    id: card
    icon: Icons.speed
    title: "Send usage statistics?"
    note: "Once a week: versions, distribution, graphics brand, laptop or not, number of screens and of crashes. No ID or IP address is stored."
    onClosed: Telemetry.set(false)

    Item { width: 1; height: 2 }
    NoticeActions {
        width: parent.width
        height: implicitHeight
        usable: card.shown
        actions: [{ text: "Don't send", send: false }, { text: "Send", send: true }]
        onChosen: action => Telemetry.set(action.send)
    }
}
