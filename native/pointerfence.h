#pragma once

#include <QPointer>
#include <QWindow>
#include <QtQml/qqmlregistration.h>
#include <QtWaylandClient/QWaylandClientExtension>

struct zwp_pointer_constraints_v1;
struct zwp_confined_pointer_v1;

class PointerFence : public QWaylandClientExtension {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QWindow *window READ window WRITE setWindow)

public:
    explicit PointerFence(QObject *parent = nullptr);
    ~PointerFence() override;

    QWindow *window() const { return target; }
    void setWindow(QWindow *window);
    const wl_interface *extensionInterface() const override;
    void bind(wl_registry *registry, int id, int version) override;

protected:
    bool eventFilter(QObject *object, QEvent *event) override;

private:
    void confine();
    void release();

    QPointer<QWindow> target;
    zwp_pointer_constraints_v1 *manager = nullptr;
    zwp_confined_pointer_v1 *constraint = nullptr;
};
