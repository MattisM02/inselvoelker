# Schriften

Alle Schriften stehen unter der SIL Open Font License 1.1 (Lizenztexte daneben). Quelle: offizielles
Google-Fonts-Repository https://github.com/google/fonts (Ordner `ofl/`), unverändert; einzige Ausnahme ist die daraus erzeugte `InselTitel-Bold.ttf`.

| Datei | Schrift | Urheber | Lizenz | Einsatz |
| --- | --- | --- | --- | --- |
| `Alegreya-Variable.ttf` | Alegreya (variabel, Gewicht 400–900) | The Alegreya Project Authors (Huerta Tipográfica) | `OFL-Alegreya.txt` | Fließtext, Menüs, HUD |
| `Alegreya-Italic-Variable.ttf` | Alegreya Italic (variabel, Gewicht 400–900) | The Alegreya Project Authors (Huerta Tipográfica) | `OFL-Alegreya.txt` | Kartennotizen (kursiv) |
| `Cinzel-Variable.ttf` | Cinzel (variabel, Gewicht 400–900) | The Cinzel Project Authors (Natanael Gama) | `OFL-Cinzel.txt` | Titel, Überschriften, Marken, Namen (seit 23.12.2026, Stil „Kartentisch“) |
| `CinzelDecorative-Bold.ttf` | Cinzel Decorative Bold | Natanael Gama | `OFL-CinzelDecorative.txt` | nur noch Quelle für `InselTitel-Bold.ttf` |
| `InselTitel-Bold.ttf` | Insel Titel Bold: Cinzel Decorative Bold ohne die Ziffern 0–9 und ohne 75 fehlerhafte Paar-Unterschneidungen (h→e, o→o, i→E mit −384/−464), umbenannt (OFL: veränderte Fassungen dürfen nicht „Cinzel“ heißen); erzeugt mit `tools/make_title_font.py` | Natanael Gama (Original) | `OFL-CinzelDecorative.txt` | nicht mehr im Spiel; nur noch Logo und Store-Bilder (`tools/make_store.py`) |
| `NotoSansSymbols2-Regular.ttf` | Noto Sans Symbols 2 | The Noto Project Authors | `OFL-NotoSansSymbols2.txt` | Rückfall für Symbole, die Alegreya nicht hat (Stick-Pfeile ⯇ ⯈) |

Eingebunden in `scripts/ui/ui_theme.gd` (`font_body()`, `font_bold()`, `font_italic()`, `font_title()`).
