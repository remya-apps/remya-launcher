# Emoji catalog

Run `python tool/emoji/build.py` to regenerate the Flutter assets. The
generator requires Python 3.10 or later and caches verified source archives
under `$XDG_CACHE_HOME/remya-emoji-sources` (default `~/.cache`). A cached
source with a mismatched hash is rejected. The app reads the checked-in
catalog and works offline.

- `python tool/emoji/build.py --check` regenerates and compares every asset.
- `python tool/emoji/build.py --offline-check` checks the tracked bundle
  against its manifest without downloading or generating anything.
- Add `--audit /tmp/remya-emoji-audit.json` to a regeneration or full check
  to inspect exact CLDR deltas, alias provenance by locale and RGI ID, and
  excluded non-RGI source entries. Ambiguous shortcodes remain searchable
  for each applicable emoji.

For an update, pin the new versions, URLs and SHA-256 values in
[sources.lock.json](sources.lock.json), regenerate and review the manifest
and audit report. Change the version-specific acceptance checks and search
fixtures when introducing a new Emoji standard version. The MIT and Unicode
license texts are regenerated from the pinned packages.

The Unicode test file defines the exact payload and order. The CLDR full
packages provide resolved base and derived annotations for seven languages,
with fallbacks from Emojibase and the Unicode test file. For 18.0 the final
CLDR data supplies all 3,963 short names in each locale. The audit separates
added keywords (including derived annotations missing tags in Emojibase)
from changed keyword sets. Project aliases are manually reviewed in
[aliases.json](aliases.json), including common Simplified and Traditional
Chinese expressions and a small set of pinyin and romaji readings.

## Search implementation decision

The released `emoji_picker_i18n 1.1.0` package exposes `EmojiSearch` with
caller-provided data. Its bundled catalog searches English, Chinese and
Japanese and resolves 👩‍💻, but lacks all 19 sequences introduced in
Emoji 18. Keep the library's search and ranking and replace its data with
the generated catalog. Each fully qualified sequence is a searchable
record, and the adapter resolves qualifiers and variant families from
the official data.

| Gate | Evidence |
| --- | --- |
| G0 — API | The release-package probe in `test/emoji_search_test.dart` exercises the public constructor, multilingual queries and reverse lookup. |
| G1 — Data | The generator checks the exact set of 3,963 fully qualified sequences and 1,272 qualification spellings. The Dart tests exercise exact lookup across the full catalog. |
| G2 — Relevance | The 170-case golden corpus achieved Recall@10 of 100% and MRR@10 of 0.985. |
| G3 — Performance | On Arch Linux with an Intel Core Ultra 7 255H and Flutter 3.50.0/Dart 3.14.0, the focused Flutter test run measured 4.36/7.47/11.34 ms warm P50/P95/P99 for 160 samples. Index load took 357 ms in the test VM, exceeding the proposed 150 ms budget. Decoding and indexing run in an isolate after opening the Emoji scope. The catalog is about 460 KB gzip-compressed. |
| G4 — Maintenance | The lockfile pins the package. The generator pins data archives and licenses by hash, and CI verifies the bundled files offline. |

## Symbols

`build.py` also generates `assets/emoji/symbols.json` in the same schema
as the Emoji catalog. The launcher loads it through `EmojiCatalog.loadSymbols`,
so Symbols use the same multilingual ranking, Latin folding, typo tolerance
and code-point lookup as Emoji.

- [symbols.json](symbols.json) lists ordered groups of inclusive code-point
  ranges and curated aliases for each locale. A character joins the first
  group whose range covers it. Browse order follows groups, then ranges, as
  listed.
- Every assigned character in those ranges is included, as is every
  non-emoji character with a CLDR annotation (characters outside every
  range join the fallback group). The generator excludes controls, marks,
  spaces, `|`, fully qualified RGI Emoji, Emoji components, and text forms
  of RGI Emoji unless a curated alias opts them in (for example `©`, `↔`).
- Labels and keywords come from the pinned CLDR annotations in all seven
  locales. For characters without them, the lowercased name from the pinned
  [UnicodeData.txt](https://www.unicode.org/Public/18.0.0/ucd/UnicodeData.txt)
  is the label. The English row always keeps the Unicode name as a keyword.
- English keywords also take the aliases in Unicode's
  [NamesList.txt](https://www.unicode.org/Public/18.0.0/ucd/NamesList.txt)
  ("gradient" for ∇), the names in Typst's
  [codex](https://crates.io/crates/codex) ("in not" for ∉) and the LaTeX
  commands in Julia's `latex_symbols.jl` ("notin", also found as `\notin`).
  None of them has everyday synonyms or Chinese, which is what the curated
  aliases are for.
- A query that is a symbol's whole keyword ranks above Emoji that only
  contain it, so "in" offers ∈ first.
- Multi-word queries also match words in any order, and match partial words
  ("arrow right double" finds ⇒). These hits rank after direct matches,
  tightest label first. The same applies to Emoji.

The manifest records the hashes of both the config and the generated asset.
`--check` and `--offline-check` cover them.
