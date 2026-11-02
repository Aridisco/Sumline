# Privacy

Sumline keeps your notes on your Mac. It has no account, no analytics and no tracking.

| What | When | Where it goes |
|---|---|---|
| Your notes | Every edit (debounced) | `~/Library/Containers/com.arielefumagalli.sumline/Data/Library/Application Support/Sumline/notes.json`, on this Mac only |
| Settings | When you change them | The app's own `UserDefaults` in the same container |
| Exchange rates | At launch, at most every 6 hours | One `GET` to `https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml`. Nothing about you or your notes is sent; the response is cached next to your notes |
| Clipboard | Only when you choose a Clipboard command (menu, menu bar, ⌥⌘K/V/E/S) | Read once, locally |
| Receipts and documents | Only files you pick in the open panel | Text is recognized on-device (Vision, PDFKit); the file is never changed or uploaded |
| AI suggestions | Only when you ask (fix, explain, scenario, metadata, inline completion) | Apple Intelligence's on-device model through the FoundationModels framework. If it is unavailable the app falls back to local rules; nothing is sent to a server |

AI output is always shown for review before it changes a note, and numbers always come from the deterministic calculation engine, never from the model.

The app is sandboxed. It can read and write only its own container and files you explicitly open or save, and its only network access is the exchange-rate request above.

`Sumline/PrivacyInfo.xcprivacy` declares the same: no tracking, no collected data, and `UserDefaults` used only for the app's own settings (reason `CA92.1`).
