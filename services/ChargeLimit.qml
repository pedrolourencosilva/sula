pragma Singleton
import Quickshell
import Quickshell.Io

// How far the battery charges, kept by the laptop's firmware in a file that sula may be
// allowed to write (see docs/setup.md). What was chosen is applied again once per session.
Singleton {
    id: charge

    property int percent: 0   // 0 = cannot be changed here

    function set(value) { request = String(value); run(); }
    function refresh() { run(); }

    property string request: ""   // a new value, or empty to only read
    property bool again: false
    function run() {
        if (worker.running) { again = true; return; }
        worker.command = ["sh", "-c", `
            dir=$HOME/.config/sula
            mark=$XDG_RUNTIME_DIR/sula-charge-limit
            want=$1
            if [ -n "$want" ]; then mkdir -p "$dir" && echo "$want" > "$dir/charge-limit"
            elif [ ! -e "$mark" ] && [ -r "$dir/charge-limit" ]; then read -r want < "$dir/charge-limit"
            fi
            : > "$mark"
            for f in /sys/class/power_supply/*/charge_control_end_threshold; do
                [ -w "$f" ] || continue
                case $want in 60|80|100) echo "$want" > "$f";; esac
                read -r now < "$f" && echo "$now"
            done
        `, "sh", request];
        request = "";
        worker.running = true;
    }

    Process {
        id: worker
        stdout: StdioCollector { onStreamFinished: charge.percent = Number(text.split("\n")[0]) }
        onExited: if (charge.again) { charge.again = false; charge.run(); }
    }
}
