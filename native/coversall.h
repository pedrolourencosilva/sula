#pragma once

#include <QPointer>
#include <QWindow>
#include <QtQml/qqmlregistration.h>

// Tells the compositor that a window with a transparent format hides all that is under it, while it does:
// it then leaves out the windows below, and their blur.
class CoversAll : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QWindow *window READ window WRITE setWindow)
    Q_PROPERTY(bool active READ active WRITE setActive)

public:
    using QObject::QObject;

    QWindow *window() const { return target; }
    void setWindow(QWindow *window);
    bool active() const { return on; }
    void setActive(bool active);

private:
    void apply();

    QPointer<QWindow> target;
    bool on = false;
};
