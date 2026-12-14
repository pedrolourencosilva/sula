#include "pointerfence.h"
#include "pointer-constraints.h"

#include <QGuiApplication>
#include <QPlatformSurfaceEvent>
#include <qpa/qplatformwindow_p.h>

PointerFence::PointerFence(QObject *parent)
    : QWaylandClientExtension(1, parent) {
    connect(this, &QWaylandClientExtension::activeChanged, this, [this] {
        if (isActive()) confine();
        else release();
    });
}

PointerFence::~PointerFence() {
    release();
    if (manager) zwp_pointer_constraints_v1_destroy(manager);
}

const wl_interface *PointerFence::extensionInterface() const {
    return &zwp_pointer_constraints_v1_interface;
}

void PointerFence::bind(wl_registry *registry, int id, int) {
    if (manager) zwp_pointer_constraints_v1_destroy(manager);
    manager = static_cast<zwp_pointer_constraints_v1 *>(
        wl_registry_bind(registry, id, extensionInterface(), 1));
}

void PointerFence::setWindow(QWindow *window) {
    if (target == window) return;
    release();
    if (target) target->removeEventFilter(this);
    target = window;
    if (target) target->installEventFilter(this);
    confine();
}

bool PointerFence::eventFilter(QObject *object, QEvent *event) {
    if (object == target && event->type() == QEvent::PlatformSurface) {
        const auto *surface = static_cast<QPlatformSurfaceEvent *>(event);
        if (surface->surfaceEventType() == QPlatformSurfaceEvent::SurfaceAboutToBeDestroyed)
            release();
        else
            confine();
    }
    return false;
}

void PointerFence::confine() {
    if (!isActive() || !target || constraint) return;
    if (qstrcmp(qVersion(), QT_VERSION_STR) != 0) return;
    auto *app = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
    auto *window = target->nativeInterface<QNativeInterface::Private::QWaylandWindow>();
    if (!app || !app->pointer() || !window || !window->surface()) return;

    // The full input region of this layer is the monitor. Hyprland confines
    // the pointer once the surface has focus, and releases it on destruction.
    constraint = zwp_pointer_constraints_v1_confine_pointer(
        manager, window->surface(), app->pointer(), nullptr,
        ZWP_POINTER_CONSTRAINTS_V1_LIFETIME_PERSISTENT);
    static const zwp_confined_pointer_v1_listener listener{
        [](void *, zwp_confined_pointer_v1 *) {},
        [](void *, zwp_confined_pointer_v1 *) {},
    };
    zwp_confined_pointer_v1_add_listener(constraint, &listener, nullptr);
}

void PointerFence::release() {
    if (!constraint) return;
    zwp_confined_pointer_v1_destroy(constraint);
    constraint = nullptr;
}
