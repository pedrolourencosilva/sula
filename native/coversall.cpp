#include "coversall.h"

#include <QGuiApplication>
#include <qpa/qplatformwindow_p.h>
#include <wayland-client.h>

void CoversAll::setWindow(QWindow *window) {
    if (target == window) return;
    target = window;
    if (on) apply();
}

void CoversAll::setActive(bool active) {
    if (on == active) return;
    on = active;
    apply();
}

// It counts from the next frame of the window.
void CoversAll::apply() {
    if (!target || qstrcmp(qVersion(), QT_VERSION_STR) != 0) return;
    auto *app = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
    auto *window = target->nativeInterface<QNativeInterface::Private::QWaylandWindow>();
    if (!app || !app->compositor() || !window || !window->surface()) return;

    wl_region *region = nullptr;
    if (on) {
        region = wl_compositor_create_region(app->compositor());
        wl_region_add(region, 0, 0, target->width(), target->height());
    }
    wl_surface_set_opaque_region(window->surface(), region);
    if (region) wl_region_destroy(region);
}
