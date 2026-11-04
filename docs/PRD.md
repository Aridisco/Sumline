# PRD — Calcolatore testuale per macOS in SwiftUI

**Nome:** Sumline (nome di lavoro iniziale: NUMI Calculator)  
**Data:** 14 settembre 2026  
**Stato:** documento storico di requisiti e ricerca, scritto prima dell'implementazione; il codice e [Syntax.md](Syntax.md) sono la fonte per ciò che l'app fa oggi  
**Piattaforma:** macOS, SwiftUI, Apple Silicon; Intel se compatibile con il deployment target

> Questo documento definisce una ricostruzione funzionale e visiva dell’esperienza Numi, con implementazione indipendente. Non riutilizzare nome, logo, screenshot, codice o asset proprietari nella distribuzione finale senza autorizzazione: mantenere il modello d’interazione, ma creare brand, icona e visual identity propri.

## 1. Executive summary

Numi è un calcolatore “notepad”: l’utente scrive testo leggibile e operazioni su più righe, mentre l’app interpreta ogni riga e mostra il risultato allineato a destra. Il valore principale è preservare il contesto: etichette, commenti, variabili e passaggi restano nello stesso documento e si aggiornano quando cambia un input.

La ricostruzione deve privilegiare:

1. editor multilinea immediato;
2. valutazione reattiva per riga;
3. variabili e ricalcolo a cascata;
4. conversioni di unità, valute, date e fusi orari;
5. note persistenti, ricerca e import/export;
6. esperienza nativa macOS, veloce, accessibile e keyboard-first.

## 2. Ricerca e fonti

| Fonte | Tipo | Evidenza raccolta | Confidenza |
|---|---|---|---|
| [Sito ufficiale Numi](https://numi.app/) | ufficiale | download Mac, posizionamento, lingue, link Docs/GitHub | alta |
| [Wiki ufficiale](https://github.com/nikolaeu/numi/wiki) | ufficiale | sintassi, operatori, variabili, funzioni, unità, date, formattazione, scorciatoie, plugin, import/export | alta |
| [Repository GitHub](https://github.com/nikolaeu/numi) | ufficiale | README, CLI, integrazione Alfred e differenza tra capacità desktop/CLI | alta |
| [Release GitHub](https://github.com/nikolaeu/numi/releases) | ufficiale | macOS 3.34 rilevata; cronologia release e fix | alta |
| [ScreenCastsOnline](https://www.screencastsonline.com/tutorials/utilities/numi) | tutorial | flussi base, percentuali, conversioni, variabili, preferenze, Alfred | media-alta |
| [BizStack/Setapp](https://bizstack.tech/numi-on-setapp-calculator-app-that-goes-beyond-the-basics/) | recensione | calcoli simultanei, iCloud dichiarato, fusi orari, Alfred, CSS, note e cronologia | media |
| [Discussioni Reddit](https://www.reddit.com/r/macapps/search/?q=numi&restrict_sr=1) | feedback aneddotico | vantaggi del notepad e frizioni sull’interpretazione automatica delle righe/copia | bassa-media |

### Fatto, inferenza, da validare

- **Verificato:** espressioni naturali, multi-linea, variabili con il simbolo =, conversioni, percentuali, date, fusi orari, funzioni matematiche, commenti/header, sum, average, prev, file .numi, scorciatoie, Alfred e plugin JavaScript.
- **Inferito dalla UI:** testo a sinistra e risultato a destra; il documento è il centro della finestra; una riga vuota separa i blocchi per sum/average; il piccolo controllo inferiore e la freccia sono azioni di visualizzazione/condivisione da verificare.
- **Da validare con test sull’app originale:** formato completo .numi, errori parziali, variabili duplicate/cicliche, copia della selezione, aggiornamento valutario, iCloud, accessibilità e scorciatoie non documentate.

## 3. Screenshot raccolti

La ricerca ha usato schermate pubbliche dell'app originale come riferimento. Non sono incluse in questo repository perché appartengono ai rispettivi autori e non sono asset da distribuire.

## 4. Problema, utenti e obiettivi

### Problema

Una calcolatrice tradizionale fa sparire i passaggi e obbliga a lavorare un’operazione alla volta. Un foglio di calcolo è più potente ma troppo strutturato per stime e ragionamenti veloci.

### Job to be done

> Quando devo esplorare una spesa, una conversione o un problema quantitativo, voglio scrivere il ragionamento in modo naturale e mantenere i passaggi visibili, così posso correggere un valore e riusare variabili senza perdere contesto.

### Utenti principali

- professionisti per stime, preventivi e percentuali;
- sviluppatori/designer per unità, CSS, dimensioni e tempi;
- studenti e utenti tecnici che vogliono vedere i passaggi;
- utenti macOS che cercano un calcolo rapido richiamabile da tastiera.

### Obiettivi v1

- ricreare il modello editoriale a righe;
- calcolare automaticamente senza un pulsante uguale obbligatorio;
- implementare variabili, conversioni, percentuali, date e fusi;
- conservare più note nominate con ricerca;
- importare/esportare testo .numi;
- offrire scorciatoie, menu bar opzionale, tema chiaro/scuro e accessibilità.

### Non-obiettivi MVP

- celle/tabelle/grafici da foglio di calcolo;
- AI generativa o interpretazione non deterministica;
- plugin JavaScript arbitrari;
- sincronizzazione multipiattaforma completa;
- copia di branding, codice o asset di Numi.

## 5. UX e flussi

### Apertura e primo risultato

1. Apertura da Dock, menu bar o hotkey globale.
2. Nota vuota già focalizzata.
3. L’utente scrive 20 USD in EUR.
4. Il risultato appare a destra senza submit manuale.
5. Autosave della nota locale.

### Calcolo multilinea

~~~text
# Preventivo

Quantità = 3
Prezzo = 24 EUR
Sconto = 10%
Subtotale = Quantità * Prezzo
Totale = Subtotale - Sconto
~~~

Modificando una variabile, tutte le righe dipendenti devono aggiornarsi senza perdere il cursore.

### Conversioni e tempo

~~~text
4 cm in inches
30 ml in tea spoons
15 hours in min
today + 2 weeks
2:30 pm HKT in Berlin
~~~

### Note

- ⌘N crea una nota;
- elenco con titolo, modifica recente e ricerca;
- rinomina, duplica, elimina con conferma/recupero;
- autosave non rumoroso;
- import/export .numi in UTF-8;
- apertura del file importato senza modificarlo fino all’export esplicito.

## 6. Requisiti funzionali

### P0 — MVP

| ID | Requisito | Accettazione |
|---|---|---|
| F-001 | Editor multilinea | scrittura, selezione, copia, incolla, undo/redo e focus standard macOS |
| F-002 | Valutazione per riga | espressione valida valutata live; testo senza calcolo preservato |
| F-003 | Aritmetica | +, -, *, /, ^, parentesi, modulo e operatori verbali |
| F-004 | Formattazione | Label: expression, header #, commento //, testo tra virgolette |
| F-005 | Variabili | x = 20, x * 3, ricalcolo a cascata, diagnostica sui cicli |
| F-006 | Risultati | colonna allineata, unità/precisione configurabili, risultato copiabile |
| F-007 | Note | creazione, rinomina, apertura, duplicazione, persistenza e ricerca |
| F-008 | File | import/export .numi UTF-8, senza sovrascrivere automaticamente l’originale |
| F-009 | Preferenze | precisione, locale/separatore, tema, font/dimensione, hotkey |
| F-010 | Errori | diagnostica inline comprensibile senza bloccare l’editing |

### P1 — V1

- lunghezza, area, volume, peso, temperatura, dati, tempo e angoli;
- valute ISO 4217 con tasso, timestamp e cache;
- percentuali: of, on, off, confronto relativo;
- prev, sum/total, average/avg;
- pi, e, radici, logaritmi, trigonometria, arrotondamento, floor, ceiling, abs, factorial;
- binario, ottale, esadecimale e notazione scientifica;
- prefissi SI e scale k, M, billion;
- menu bar mode, always-on-top opzionale, condivisione/copia documento.

### P2 — Dopo validazione

- CloudKit/iCloud;
- App Intents/Shortcuts e adapter Alfred;
- estensioni sicure per unità/funzioni;
- temi avanzati e revisioni;
- modalità di calcolo esplicito per evitare risultati su righe narrative con numeri.

## 7. Sintassi compatibile

| Categoria | Sintassi |
|---|---|
| addizione | +, plus, and, with |
| sottrazione | -, minus, subtract, without |
| moltiplicazione | *, times, multiplied by, mul |
| divisione | /, divide, divide by |
| potenza/resto | ^, mod |
| bitwise | &, |, xor, <<, >> |

Funzioni/token: root, sqrt, cbrt, abs, log, ln, fact, round, ceil, floor, sin, cos, tan, arcsin, arccos, arctan, sinh, cosh, tanh, prev, sum, total, average, avg, fromunix.

Regole da fissare prima del codice:

- variabili iniziano con lettera o underscore, senza spazi/speciali;
- parole riservate/unità non sono nomi validi;
- locale, separatore decimale e separatore migliaia sono espliciti;
- gradi e radianti devono essere distinguibili;
- unità e scale rispettano la case sensitivity: m, M, b, B;
- precedenza definita in una grammatica versionata, non in sostituzioni regex.

## 8. UI macOS

### Layout

- finestra compatta e ridimensionabile;
- titolo e controlli standard macOS;
- editor monospaziato/quasi-monospaziato con righe ariose;
- input a sinistra e risultati in colonna stabile a destra;
- accent color per keyword/unità, output leggibile e non ambiguo;
- barra inferiore discreta con stato, totale e azioni;
- sidebar note opzionale;
- tema chiaro/scuro.

### Stati e accessibilità

Riga vuota senza risultato; riga valida con risultato/unità; riga in modifica senza salto di layout; warning con marker e spiegazione; errore con testo e colore; dato remoto stale/offline con timestamp o stato esplicito.

VoiceOver, focus visibile, ordine tab prevedibile, risultati associati alla riga, Reduce Motion, font grandi, contrasto adeguato e descrizioni per stato salvataggio, sidebar, hotkey e dati remoti sono requisiti P0.

## 9. Architettura SwiftUI

### Raccomandata: motore nativo separato

~~~text
SwiftUI App
 ├─ Window/MenuBar/AppIntents layer
 ├─ NotesStore
 ├─ EditorView + ResultColumn
 ├─ DocumentViewModel
 └─ CalculatorCore (Swift Package)
     ├─ Lexer
     ├─ Parser / AST
     ├─ VariableResolver + dependency graph
     ├─ Value + dimensional Unit
     ├─ Evaluator
     ├─ Date/TimeZone evaluator
     ├─ CurrencyProvider protocol
     └─ Formatter + Diagnostics
~~~

Il parser/evaluator deve essere testabile senza UI. SwiftUI gestisce stato, focus, rendering e interazione; non l’interpretazione delle stringhe.

### Alternative

| Opzione | Vantaggi | Svantaggi | Decisione |
|---|---|---|---|
| parser Swift nativo | controllo, sicurezza, performance, test, integrazione macOS | investimento maggiore | **raccomandata** |
| port del motore CLI open-source | compatibilità potenzialmente rapida | gap CLI/desktop e bridging | spike tecnico |
| WebView/JavaScript | prototipo veloce | UX meno nativa e bridge complesso | solo esplorazione |
| regex/NSExpression | MVP aritmetico rapido | insufficiente per unità/date/naturale | non finale |

### Persistenza e concorrenza

Fonte di verità consigliata: documento di testo .numi + indice locale per titolo e date. SwiftData può gestire metadati, ma non trasformare il testo in celle proprietarie. CalculatorCore deve essere puro e Sendable dove possibile; evaluation su task non-main per note grandi; UI sul MainActor; provider remoti asincroni e cancellabili; revision ID per evitare che dati vecchi sovrascrivano risultati nuovi.

## 10. Modello dati minimo

~~~swift
struct NoteDocument: Identifiable, Codable, Sendable {
    var id: UUID
    var title: String
    var text: String
    var createdAt: Date
    var modifiedAt: Date
}

struct EvaluatedLine: Identifiable, Sendable {
    var id: UUID
    var sourceText: String
    var result: Value?
    var diagnostics: [Diagnostic]
    var dependencies: Set<String>
}
~~~

Value deve rappresentare numero, unità/dimensione, valuta, data/ora, durata e precisione: un semplice Double perderebbe semantica e formattazione.

## 11. Valute, date e offline

### Currency

CurrencyRateProvider astratto, cache locale con timestamp/origine, timeout e retry limitato, fallback all’ultimo valore marcato stale, fixture congelate nei test. Non chiamare live un tasso vecchio.

### Date/timezone

Identificatori IANA, locale e formato 12/24 ore solo in output, gestione DST e date ambigue, timezone dell’utente come default. La wiki documenta che un anno vale 365 giorni e un mese 1/12 di anno per alcune durate: confermare questa semantica prima di dichiarare compatibilità.

## 12. Scorciatoie

| Comando | Azione |
|---|---|
| ⇧⌘0 | racchiudi selezione tra parentesi |
| ⇧⌘C | copia risultato riga corrente |
| ⌘A | seleziona tutto |
| ⌥⌘⌫ | elimina tutto |
| ⌥⌘C | copia tutto |
| ⌘O | importa |
| ⌘S | esporta |
| ⌘P | stampa |
| ⌘N | nuova nota |

## 13. Piano di rilascio

### Milestone 0 — Core spike

Grammatica P0, AST, diagnostics, variabili/dependency graph, 50–100 golden tests dalla wiki, benchmark su 1/100/1.000 righe, decisione sul port CLI.

### Milestone 1 — Editor

Editor SwiftUI/AppKit bridge se necessario, risultati allineati, autosave, note, import/export, menu, accessibilità, UI test di modifica e ricalcolo.

### Milestone 2 — Conversioni e qualità

Unità, percentuali, token, date/fusi, provider valutario, preferenze, temi, profiling e audit visuale.

### Milestone 3 — Distribuzione

Firma/notarizzazione, privacy review, update, documentazione sintassi, eventuali menu bar/App Intents/sync.

## 14. Test e definition of done

### Core

Parsing, precedenza, parentesi, variabili/cicli, unità compatibili/incompatibili, percentuali, sum/avg/prev, locali, precisione, date/DST/timezone, input enormi o malevoli senza crash.

### UI

Nuova nota, digitazione/autosave, modifica variabile, copia riga/tutto, import/export, ricerca, temi, font grandi, Reduce Motion, VoiceOver smoke test, hotkey e menu bar senza perdita focus.

### Done

- build release e test verdi;
- nessun warning Swift 6 introdotto;
- verifica visuale su dimensioni/temi diversi;
- audit accessibilità;
- dati remoti stale chiaramente indicati;
- controllo finale di git status, diff e asset.

## 15. Metriche

- primo risultato in meno di 2 secondi dall’apertura;
- ricalcolo locale percepito come istantaneo per note normali;
- almeno 95% degli esempi P0 della wiki nella compatibility suite;
- zero perdita di testo in editing/import/export;
- crash-free sessions ≥99,5% in beta;
- almeno 80% delle azioni frequenti da tastiera;
- errori comuni comprensibili senza consultare la documentazione.

## 16. Rischi e decisioni aperte

| Rischio | Mitigazione |
|---|---|
| copia troppo fedele dell’identità | nuovo brand/palette/iconografia |
| sintassi ambigua | grammar versionata, diagnostics, test golden, modalità esplicita |
| CLI non equivalente al desktop | CLI come riferimento, non come prova completa |
| tassi variabili | timestamp, cache, fixture |
| parser troppo ampio | P0 piccolo e milestone separate |
| TextEditor insufficiente | spike su selezione, highlighting, performance, accessibilità |
| iCloud non confermato | P2 e promessa solo dopo verifica |
| testo narrativo interpretato | warning o toggle calcolo esplicito |

Decisioni da prendere prima dell’implementazione: nome indipendente, deployment target, parser nativo vs port, semantica date/valute, formato compatibile, MVP con una o due modalità di finestra, lingua iniziale della grammar.

## 17. Prototipo di accettazione

~~~text
# Weekend trip

People = 2
Hotel = 140 EUR
Meals = 35 EUR per person
Transport = 48 EUR
Subtotal = Hotel + Meals * People + Transport
Discount = 10%
Total = Subtotal - Discount

1.5 kg in pounds
today + 2 weeks
~~~

Il prototipo è riuscito se dimostra variabili, cascata, valuta, percentuale esplicita, conversione peso e data con timezone dell’utente.

## 18. Conclusione

La documentazione ufficiale è sufficiente per definire il motore, ma non espone ogni dettaglio della desktop UI: formato completo dei documenti, sincronizzazione, controlli inferiori, comportamento esatto degli errori e plugin richiedono una sessione di verifica sull’app originale. Questo PRD mantiene quei punti separati e propone di implementare prima il nucleo deterministico, testabile e nativo, poi le integrazioni.

