.pragma library

// Whether a line in the menu of a tray icon already opens the app: "Open", "Show Discord", "Abrir ChatGPT", "Show/Hide window".
// Not "Open settings" or "Show notifications". Only the verbs of some languages are known: in the others sula's own line shows too.
const verbs = "open|show|restore|abrir|mostrar|exibir|ouvrir|afficher|öffnen|anzeigen|apri|mostra|openen|tonen|otwórz|pokaż|öppna|visa|открыть|показать|打开|显示|開く|表示";
const others = "hide|minimi[sz]e|toggle|ocultar|esconder|masquer|ausblenden|verbergen|nascondi|ukryj|dölj|скрыть|隐藏|and|or|e|y|et|und|the|a|o|la|le|das|die|il";
const things = "app|application|window|main|aplicação|aplicativo|aplicación|janela|principal|ventana|fenêtre|principale|fenster|hauptfenster|anwendung|finestra|applicazione|venster|okno|fönster|окно|窗口|ウィンドウ";
const verb = new RegExp("^(" + verbs + ")$"), rest = new RegExp("^(" + verbs + "|" + others + "|" + things + ")$");

function opens(text, name) {
    const plain = text.toLowerCase().replace(/[_&](?=\S)/g, "");
    const words = part => part.split(/[\s\/|,.…:()"“”-]+/).filter(word => word);
    const own = words((name ?? "").toLowerCase()), all = words(plain);
    return all.some(word => verb.test(word)) && all.every(word => rest.test(word) || own.includes(word));
}
