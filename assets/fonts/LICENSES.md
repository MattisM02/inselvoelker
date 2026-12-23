# Schriften

Alle drei Schriften stehen unter der SIL Open Font License 1.1 (Lizenztexte daneben). Quelle: offizielles
Google-Fonts-Repository https://github.com/google/fonts (Ordner `ofl/`), unverändert; einzige Ausnahme ist die daraus erzeugte `InselTitel-Bold.ttf`.

| Datei | Schrift | Urheber | Lizenz | Einsatz |
| --- | --- | --- | --- | --- |
| `Alegreya-Variable.ttf` | Alegreya (variabel, Gewicht 400–900) | The Alegreya Project Authors (Huerta Tipográfica) | `OFL-Alegreya.txt` | Fließtext, Menüs, HUD |
| `CinzelDecorative-Bold.ttf` | Cinzel Decorative Bold | Natanael Gama | `OFL-CinzelDecorative.txt` | Titel und Überschriften |
| `InselTitel-Bold.ttf` | Insel Titel Bold: Cinzel Decorative Bold ohne die Ziffern 0–9 und ohne 75 fehlerhafte Paar-Unterschneidungen (h→e, o→o, i→E mit −384/−464), umbenannt (OFL: veränderte Fassungen dürfen nicht „Cinzel“ heißen); erzeugt mit `tools/make_title_font.py` | Natanael Gama (Original) | `OFL-CinzelDecorative.txt` | Titel und Überschriften; Ziffern kommen aus Alegreya Bold |
| `NotoSansSymbols2-Regular.ttf` | Noto Sans Symbols 2 | The Noto Project Authors | `OFL-NotoSansSymbols2.txt` | Rückfall für Symbole, die Alegreya nicht hat (Stick-Pfeile ⯇ ⯈) |

Eingebunden in `scripts/ui/ui_theme.gd` (`font_body()`, `font_bold()`, `font_title()`).
