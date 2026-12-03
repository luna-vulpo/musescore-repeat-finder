# Repeat Finder – MuseScore Studio plugin

Finds repeated passages in a score and rewrites them with repeat barlines and
1st/2nd endings, so the score gets shorter.

```
A B C D A B C E   →   |: A B C [1. D] :| [2. E]
```

**[Documentation & demo](https://luna-vulpo.github.io/musescore-repeat-finder/)** ·
[Download](https://github.com/luna-vulpo/musescore-repeat-finder/releases/latest) ·
[Changelog](CHANGELOG.md) · [License (GPL-3.0)](LICENSE) ·
[Polski opis poniżej](#polski)

## Screenshots

Before – 8 bars:

![Score before: 8 bars, second verse written out](docs/images/before.png)

After – 5 bars, with repeat, 1st/2nd endings and the second verse moved under the first copy:

![Score after: 5 bars with repeat and voltas](docs/images/after.png)

Try it: open [`docs/examples/before.musicxml`](docs/examples/before.musicxml)
in MuseScore and run the plugin.

## Features

- Detects `X X` → `|: X :|` and `X Y X Z` → `|: X [1. Y] :| [2. Z]`.
- Compares bars on **all staves and voices**: pitch, rhythm, ties. Piano
  (grand staff) is supported.
- **Lyrics:** if the second copy has different lyrics, they are moved to the
  next verse line under the first copy.
- Adds repeat barlines and voltas, and removes the duplicate bars.
- Shows a list of proposals first. Uncheck the ones you don't want.
- The whole change is **one undo step** (Ctrl+Z).

### Safety rules

A passage is skipped when:
- a tie, slur, hairpin or pedal line crosses a repeat or volta boundary, or
  lies in the copy that would be removed;
- the key or time signature changes inside it;
- it already has repeat barlines;
- it contains only rests (e.g. empty bars at the end of the score).

Lyrics, dynamics and articulation are **not** compared. If the removed copy
has dynamics or texts, the plugin warns you before applying.

### Not supported yet

D.C., D.S., Coda, Fine and nested repeats.

## Requirements

MuseScore Studio 4.4 or later. Tested on 4.7.7.

## Installation

1. Download `repeat-finder-<version>.zip` from
   [Releases](https://github.com/luna-vulpo/musescore-repeat-finder/releases).
2. Unzip it into your plugins folder, e.g. `~/Documents/MuseScore4/Plugins/`.
3. In MuseScore: **Plugins → Manage plugins**, then enable **Repeat Finder**.

## Usage

1. Open a score. Work on a copy the first time.
2. **Plugins → Composing/arranging tools → Repeat Finder**.
3. Click **Find repeats**, review the list, click **Apply selected**.

The interface is in English, or in Polish when the system language is Polish.

## License

GPL-3.0-only © 2026 luna-vulpo

---

## Polski

Wtyczka do MuseScore Studio. Znajduje powtórzone fragmenty i zapisuje je
repetycjami z woltami 1. i 2., dzięki czemu partytura jest krótsza.

### Co robi

- Rozpoznaje układy `X X` → `|: X :|` oraz `X Y X Z` → `|: X [1. Y] :| [2. Z]`.
- Porównuje takty na **wszystkich pięcioliniach i w każdym głosie**: wysokość
  dźwięków, rytm i łuki przedłużające. Obsługuje fortepian.
- **Tekst piosenki:** jeśli druga kopia ma inny tekst, wtyczka przenosi go do
  kolejnego wiersza pod pierwszą kopią.
- Wstawia znaki repetycji i wolty, a powtórzone takty usuwa.
- Najpierw pokazuje listę propozycji, z której możesz odznaczyć niechciane.
- Całą zmianę cofa **jedno Ctrl+Z**.

### Kiedy wtyczka pomija fragment

- Łuk przedłużający, łuk legato, widełki albo pedał przechodzi przez granicę
  repetycji lub wolty albo leży w usuwanej kopii.
- Wewnątrz fragmentu zmienia się tonacja lub metrum.
- Fragment ma już znaki repetycji.
- Fragment składa się z samych pauz, na przykład pustych taktów na końcu.

Wtyczka nie porównuje tekstu, dynamiki ani artykulacji. Jeśli w usuwanej
kopii są oznaczenia dynamiki albo napisy, ostrzeże o tym przed zmianą.

### Czego jeszcze nie obsługuje

D.C., D.S., Cody, Fine ani zagnieżdżonych repetycji.

### Instalacja

1. Pobierz `repeat-finder-<wersja>.zip` z zakładki
   [Releases](https://github.com/luna-vulpo/musescore-repeat-finder/releases).
2. Rozpakuj go do katalogu wtyczek, np. `~/Dokumenty/MuseScore4/Plugins/`.
3. W MuseScore otwórz **Wtyczki → Zarządzaj wtyczkami** i włącz **Repeat Finder**.

Gdy system działa po polsku, interfejs wtyczki też jest po polsku.

Wymagania: MuseScore Studio 4.4 lub nowszy, testowane na 4.7.7.
Licencja: GPL-3.0-only © 2026 luna-vulpo.
