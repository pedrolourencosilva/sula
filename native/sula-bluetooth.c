// sula's Bluetooth pairing agent: what BlueZ asks while a device pairs (org.bluez.Agent1).
//
// A process of its own, started by the user unit sula-bluetooth, so that a crash of sula leaves the
// pairing of devices that need no code (headphones, mice) working. It decides nothing: each question goes
// to sula through a socket, opened for that question only, and without sula or without an answer it is refused.
// Asleep until BlueZ calls.
//
// The conversation, one line each way:
//   to sula    confirm <device> <code>          the same code shows on the other device?
//              authorize <device>               pair, with no code to compare?
//              pin <device>, passkey <device>   what to type here (text, or up to 6 digits)
//              show <device> <code> <entered>   the code to type on the device, and how many keys it had; -1: it does not tell
//   from sula  yes, no, text <what was typed>
// The end of the connection is the end of the question, from either side.
#include <ctype.h>
#include <errno.h>
#include <poll.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>
#include <systemd/sd-bus.h>

#define AGENT "/org/sula/bluetooth"
#define REJECTED "org.bluez.Error.Rejected"

static sd_bus *bus;
static int ui = -1;              // the connection to sula, while there is a question
static sd_bus_message *asked;    // the call waiting for its answer; none for `show`, which BlueZ does not wait on
static char kind[16], shown[256];
static char typed[64];           // what came from sula, up to a whole line
static size_t length;

static void hang_up(void) {
    if (ui >= 0) close(ui);
    ui = -1;
    length = 0;
    shown[0] = 0;
}

static void drop(void) {   // BlueZ no longer waits for the answer
    asked = sd_bus_message_unref(asked);
    hang_up();
}

static void refuse(void) {
    if (asked) sd_bus_reply_method_errorf(asked, REJECTED, "Not accepted");
    drop();
}

static bool call_sula(void) {
    struct sockaddr_un at = { .sun_family = AF_UNIX };
    const char *path = getenv("SULA_BLUETOOTH_SOCKET"), *run = getenv("XDG_RUNTIME_DIR");
    int n = path ? snprintf(at.sun_path, sizeof at.sun_path, "%s", path)
        : run ? snprintf(at.sun_path, sizeof at.sun_path, "%s/sula-bluetooth.sock", run) : -1;
    if (n < 0 || (size_t)n >= sizeof at.sun_path) return false;
    ui = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (ui >= 0 && connect(ui, (struct sockaddr *)&at, sizeof at) == 0) return true;
    hang_up();
    return false;
}

static bool tell(const char *line) {
    return ui >= 0 && send(ui, line, strlen(line), MSG_NOSIGNAL) == (ssize_t)strlen(line);
}

// Asks sula, and leaves the call open until it answers.
static int ask(sd_bus_message *m, const char *what, const char *device, const char *code) {
    if (asked) return sd_bus_reply_method_errorf(m, REJECTED, "Another device is pairing");
    hang_up();
    char line[256];
    int n = snprintf(line, sizeof line, "%s %s%s%s\n", what, device, *code ? " " : "", code);
    if (n < 0 || (size_t)n >= sizeof line || !call_sula() || !tell(line)) {
        hang_up();
        return sd_bus_reply_method_errorf(m, REJECTED, "sula is not running");
    }
    snprintf(kind, sizeof kind, "%s", what);
    asked = sd_bus_message_ref(m);
    return 1;
}

// `entered` grows with each key: the same code stays in the same conversation. Given up in sula, the
// keys that still come do not bring it back.
static int show(sd_bus_message *m, const char *device, const char *code, int entered) {
    char what[200], line[256];
    snprintf(what, sizeof what, "show %s %s", device, code);
    if (ui < 0 || strcmp(what, shown)) {
        if (entered > 0) return sd_bus_reply_method_return(m, "");
        if (asked) return sd_bus_reply_method_errorf(m, REJECTED, "Another device is pairing");
        hang_up();
        if (!call_sula()) return sd_bus_reply_method_errorf(m, REJECTED, "sula is not running");
        snprintf(shown, sizeof shown, "%s", what);
    }
    snprintf(line, sizeof line, "%s %d\n", what, entered);
    if (!tell(line)) hang_up();
    return sd_bus_reply_method_return(m, "");
}

static int on_confirm(sd_bus_message *m, void *data, sd_bus_error *error) {
    const char *device;
    uint32_t passkey;
    char code[16];
    int r = sd_bus_message_read(m, "ou", &device, &passkey);
    if (r < 0) return r;
    snprintf(code, sizeof code, "%06u", passkey);
    return ask(m, "confirm", device, code);
}

static int on_question(sd_bus_message *m, void *data, sd_bus_error *error) {   // the ones with only the device
    const char *device, *member = sd_bus_message_get_member(m);
    int r = sd_bus_message_read(m, "o", &device);
    if (r < 0) return r;
    return ask(m, !strcmp(member, "RequestPinCode") ? "pin" : !strcmp(member, "RequestPasskey") ? "passkey" : "authorize", device, "");
}

static int on_show_passkey(sd_bus_message *m, void *data, sd_bus_error *error) {
    const char *device;
    uint32_t passkey;
    uint16_t entered;
    char code[16];
    int r = sd_bus_message_read(m, "ouq", &device, &passkey, &entered);
    if (r < 0) return r;
    snprintf(code, sizeof code, "%06u", passkey);
    return show(m, device, code, entered);
}

static int on_show_pin(sd_bus_message *m, void *data, sd_bus_error *error) {
    const char *device, *pin;
    int r = sd_bus_message_read(m, "os", &device, &pin);
    if (r < 0) return r;
    for (const char *c = pin; *c; c++) if (!isalnum((unsigned char)*c)) return sd_bus_reply_method_errorf(m, REJECTED, "Not a code");
    if (!*pin || strlen(pin) > 16) return sd_bus_reply_method_errorf(m, REJECTED, "Not a code");
    return show(m, device, pin, -1);
}

// A device already paired uses its services, as with bt-agent; any other is refused.
static int on_paired(sd_bus_message *answer, void *data, sd_bus_error *error) {
    sd_bus_message *m = data;
    int paired = 0;
    if (!sd_bus_message_is_method_error(answer, NULL)) sd_bus_message_read(answer, "v", "b", &paired);
    if (paired) sd_bus_reply_method_return(m, "");
    else sd_bus_reply_method_errorf(m, REJECTED, "Not paired");
    sd_bus_message_unref(m);
    return 0;
}

static int on_service(sd_bus_message *m, void *data, sd_bus_error *error) {
    const char *device, *uuid;
    int r = sd_bus_message_read(m, "os", &device, &uuid);
    if (r < 0) return r;
    r = sd_bus_call_method_async(bus, NULL, "org.bluez", device, "org.freedesktop.DBus.Properties", "Get",
        on_paired, m, "ss", "org.bluez.Device1", "Paired");
    if (r < 0) return r;
    sd_bus_message_ref(m);
    return 1;
}

static int on_cancel(sd_bus_message *m, void *data, sd_bus_error *error) {   // Cancel, and Release
    drop();
    return sd_bus_reply_method_return(m, "");
}

// Only bluetoothd reaches these: the system bus refuses calls between other programs.
static const sd_bus_vtable methods[] = {
    SD_BUS_VTABLE_START(0),
    SD_BUS_METHOD("RequestConfirmation", "ou", "", on_confirm, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("RequestAuthorization", "o", "", on_question, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("RequestPinCode", "o", "s", on_question, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("RequestPasskey", "o", "u", on_question, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("DisplayPasskey", "ouq", "", on_show_passkey, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("DisplayPinCode", "os", "", on_show_pin, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("AuthorizeService", "os", "", on_service, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("Cancel", "", "", on_cancel, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("Release", "", "", on_cancel, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_VTABLE_END
};

static void answered(const char *line) {
    if (!asked) return;
    uint32_t passkey;
    char *end;
    const char *text = !strncmp(line, "text ", 5) ? line + 5 : NULL;
    if (!strcmp(line, "yes") && (!strcmp(kind, "confirm") || !strcmp(kind, "authorize"))) {
        sd_bus_reply_method_return(asked, "");
    } else if (text && !strcmp(kind, "pin") && *text && strlen(text) <= 16) {
        sd_bus_reply_method_return(asked, "s", text);
    } else if (text && !strcmp(kind, "passkey") && isdigit((unsigned char)*text) && strlen(text) <= 6
            && (passkey = strtoul(text, &end, 10), !*end)) {
        sd_bus_reply_method_return(asked, "u", passkey);
    } else {
        refuse();
        return;
    }
    drop();
}

static void hear(void) {
    ssize_t n = recv(ui, typed + length, sizeof typed - 1 - length, 0);
    if (n < 0 && (errno == EAGAIN || errno == EINTR)) return;
    if (n <= 0) { refuse(); return; }
    length += n;
    typed[length] = 0;
    char *end = strchr(typed, '\n');
    if (end) { *end = 0; answered(typed); }
    else if (length >= sizeof typed - 1) refuse();
}

static int on_default(sd_bus_message *m, void *data, sd_bus_error *error) {
    const sd_bus_error *failed = sd_bus_message_get_error(m);
    if (failed) fprintf(stderr, "not the default agent: %s\n", failed->message);
    else fprintf(stderr, "ready\n");
    return 0;
}

static int on_registered(sd_bus_message *m, void *data, sd_bus_error *error) {
    const sd_bus_error *failed = sd_bus_message_get_error(m);
    if (failed) {   // BlueZ is not running yet: on_owner registers when it comes
        fprintf(stderr, "not registered: %s\n", failed->message);
        return 0;
    }
    return sd_bus_call_method_async(bus, NULL, "org.bluez", "/org/bluez", "org.bluez.AgentManager1", "RequestDefaultAgent",
        on_default, NULL, "o", AGENT);
}

static int enlist(void) {
    sd_bus_message *m = NULL;
    int r = sd_bus_message_new_method_call(bus, &m, "org.bluez", "/org/bluez", "org.bluez.AgentManager1", "RegisterAgent");
    if (r >= 0) r = sd_bus_message_set_auto_start(m, false);
    if (r >= 0) r = sd_bus_message_append(m, "os", AGENT, "KeyboardDisplay");
    if (r >= 0) r = sd_bus_call_async(bus, NULL, m, on_registered, NULL, 0);
    sd_bus_message_unref(m);
    return r;
}

static int on_owner(sd_bus_message *m, void *data, sd_bus_error *error) {   // bluetoothd came or went
    const char *name, *before, *now;
    if (sd_bus_message_read(m, "sss", &name, &before, &now) < 0) return 0;
    if (*before) drop();
    if (*now) enlist();
    return 0;
}

int main(void) {
    int r = sd_bus_open_system(&bus);
    if (r >= 0) r = sd_bus_add_object_vtable(bus, NULL, AGENT, "org.bluez.Agent1", methods, NULL);
    if (r >= 0) r = sd_bus_add_match(bus, NULL, "type='signal',sender='org.freedesktop.DBus',interface='org.freedesktop.DBus',"
        "member='NameOwnerChanged',arg0='org.bluez'", on_owner, NULL);
    if (r >= 0) r = enlist();
    while (r >= 0) {
        r = sd_bus_process(bus, NULL);
        if (r != 0) continue;
        uint64_t until;
        int wait = -1, events = sd_bus_get_events(bus);
        if (sd_bus_get_timeout(bus, &until) >= 0 && until != UINT64_MAX) {
            struct timespec now;
            clock_gettime(CLOCK_MONOTONIC, &now);
            uint64_t at = now.tv_sec * 1000000ull + now.tv_nsec / 1000;
            wait = until > at ? (int)((until - at + 999) / 1000) : 0;
        }
        struct pollfd ends[] = { { sd_bus_get_fd(bus), events, 0 }, { ui, POLLIN, 0 } };   // poll skips a negative one
        if (poll(ends, 2, wait) < 0) { if (errno == EINTR) continue; r = -errno; break; }
        if (ui >= 0 && ends[1].revents) hear();
    }
    fprintf(stderr, "the system bus is gone: %s\n", strerror(-r));
    return 1;
}
