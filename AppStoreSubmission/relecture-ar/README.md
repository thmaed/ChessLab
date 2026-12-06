# ChessLab — Arabic review

Thank you for reviewing. The English text is the source; the Arabic was written by an AI (Claude), **never checked by a native speaker**.
Please correct what is wrong, awkward or too literal. Leave the **correction** column empty when the Arabic is fine.

## Files
1. `app-ar.csv` — the app's screens and messages (English | Arabic | correction).
2. `android-ar.csv` — a few hundred texts that exist only in the Android app (name | English | Arabic | correction).
3. `courses-ar.csv` — the explanations in the opening and endgame courses (about 2,400 sentences; each distinct sentence once).
4. `eco-ar.csv` — names of openings (Sicilian Defence, Queen's Gambit…).
5. `stores-ar.md` — the App Store and Google Play pages, and the release notes.

Open the CSV files in Excel / Numbers / Google Sheets (they are UTF-8).

## What to know
- **Register**: everyday Arabic that chess players across the Arab world understand — simple Modern Standard Arabic, no slang specific
  to one country; buttons use the masculine imperative (احفظ، ابدأ). Please flag any word that sounds regional, or that players in your
  country would not use, and suggest the one most players would recognise.
- **Moves are written in standard chess notation**, in Latin letters, exactly as in an English or French lesson: the d-pawn capturing on e5
  is `dxe5`, a knight to f3 is `Nf3`, castling is `O-O`. They are never translated or transliterated.
- **Chess words I used** (check them against what players actually say, e.g. on Lichess or Chess.com in Arabic):

| English | Arabic |
| --- | --- |
| game / move / board / square | مباراة / نقلة / رقعة / مربع |
| pawn / knight / bishop / rook / queen / king | بيدق / حصان / فيل / قلعة / وزير / ملك |
| check / checkmate / stalemate / draw | كش / كش مات / جمود / تعادل |
| castling (short / long) / en passant | تبييت (قصير / طويل) / الأخذ بالتجاوز |
| opening / middlegame / endgame | افتتاح / منتصف اللعب / نهاية اللعب |
| gambit / defence / fork / pin / skewer | غامبت / دفاع / شوكة / تثبيت / سيخ |
| puzzle / engine / analysis | لغز / محرك / تحليل |
| blunder / mistake / inaccuracy | خطأ فادح / خطأ / عدم دقة |
| brilliant / great / best / excellent / good | رائعة / عظيمة / الأفضل / ممتازة / جيدة |
| White / Black | الأبيض / الأسود |
| Masterstroke (a mode of the app) | ضربة المعلم |

- **Do not translate**: moves (Nf3, O-O, exd5…), ChessLab, Stockfish, Maia, Elo, FSRS, PGN, FEN, Lichess, Chess.com, iCloud.
- **Moves stay in Latin letters** (K Q R B N), like on Lichess; digits are Western (0-9). The board is never mirrored.
- Marks such as `%@`, `%lld`, `%1$d` are placeholders filled in by the app: keep them as they are. In `android-ar.csv`, `%%` means a literal %.
- Plurals: Arabic has six plural forms; I wrote number-neutral sentences (e.g. "النقلات الملعوبة: 3") to avoid agreement errors.
- The sentences in `courses-ar.csv` come from chess lessons; the idea of each position matters more than word-for-word fidelity.
