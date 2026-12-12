# Privacy

Sumline keeps your notes on your Mac. It has no account, no analytics and no tracking.

| What | When | Where it goes |
|---|---|---|
| Your notes | Every edit (debounced) | `~/Library/Containers/com.arielefumagalli.sumline/Data/Library/Application Support/Sumline/notes.json`, on this Mac only |
| Settings | When you change them | The app's own `UserDefaults` in the same container |
| Note titles and tags | When the notes archive loads or a change is saved | The private, on-device Spotlight index. Note text is kept in the app container |
| Widget snapshot | After saving or updating the display of results, in builds with widget sharing configured | The local App Group shared with Sumline Widget. It contains one note identifier, its title and total, and up to three labels or expressions with their results |
| Exchange rates | At launch, at most every 6 hours | One `GET` to `https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml`. Nothing about you or your notes is sent; the response is cached next to your notes |
| Crypto prices | Only while a note names a coin (BTC, ETH, …), at most every 5 minutes | One `GET` to `https://api.coingecko.com/api/v3/simple/price` asking for the same fixed list of ten coins in EUR. The request never contains your notes, amounts or which coin you typed; the response is cached next to your notes |
| Clipboard | Only when you choose a Clipboard command (menu, menu bar, ⌥⌘K/V/E/S) | Read once, locally |
| Receipts and documents | Only files you pick in the open panel | Text is recognized on-device (Vision, PDFKit); the file is never changed or uploaded |
| AI suggestions | Only when you ask (fix, explain, scenario, metadata, inline completion) | Apple Intelligence's on-device model through the FoundationModels framework. If it is unavailable the app falls back to local rules; nothing is sent to a server |

AI output is always shown for review before it changes a note, and numbers always come from the deterministic calculation engine, never from the model.

The app is sandboxed. It can read and write only its own container and files you explicitly open or save, and its only network access is the two rate requests above.

`Sumline/PrivacyInfo.xcprivacy` declares the same: no tracking, no tracking domains (neither the ECB nor CoinGecko receives user data), no collected data, and `UserDefaults` used only for the app's own settings (reason `CA92.1`).
