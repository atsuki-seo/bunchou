# JLREQ open choices

These items stay unimplemented. Experiments did not settle them. Official product promise remains `platform_closure_ids` in `docs/house-style-execution-plan.json`.

## Table 4 and Table 5 as author profiles

Table 3 is the default reduction table. Table 6 is the default expansion table. Table 4 and Table 5 are alternative preference profiles. No manuscript key selects them today.

Measured options:

- Keep Table 3 and Table 6 as the only engine defaults.
- Add an author profile that selects Table 4 or Table 5.

## Authoring grammar that does not exist yet

Current grammar has no notation for jidori, furiwake, tabs, superscripts, sidenotes, or naka-tobira. Notation-dependent processing stays at measurement and gap recording. Chapter 3 must-not rows that need that grammar stay unclosed: `requirement-p0790` (superscript complexes must not split), `requirement-p0808` (one furiwake must not span lines), `requirement-p0824` (jidori must not split unbreakable sequences), and note `n151`.

## JLREQ rows in `platform_closure_ids`

This work puts JLREQ rows on a traceability matrix and greens the adopted rows. Adding those rows to official `platform_closure_ids` is a separate product decision. Baseline gaps are in `docs/jlreq-preimplementation-gaps.md`.

## Copying the corpus into this repository

The corpus stays at `~/Documents/jlreq-corpus`. Bunchou reads it through lookup, inventory, and images. It does not vendor the corpus.

## NOTE rows left open in the traceability matrix

Desirable, may, and alternate profile choices stay in this file instead of the engine. Examples include `requirement-p0614` (jukugo ruby on every kanji), `requirement-p0368` / `requirement-p0382` (optional running heads or folios), ruby hang allowances (`requirement-p0664` through `requirement-p0700`, including the `してもよい` slice of `requirement-p0680`), Table 4/5 profiles, hanging punctuation, jidori/furiwake/tabs/superscripts/sidenotes, relaxed line-start for cl-09/cl-10/cl-11 under n63, and alternate line-head opening-bracket methods (`requirement-p0458`, `requirement-p0460`) when they differ from the adopted Note 17 path. `layout-p0302` stays recorded because body lines currently use one kihon size. `requirement-p0556` stays recorded because mixed text uses proportional Latin, not fullwidth monospace upright Latin. `requirement-p0840` stays open because splitting around math symbols is `してもよい`. Note `n154` stays recorded because quarter aki before a signed numeral is `した方がよい`. `requirement-p0464` stays recorded because sentence-end `？` and `！` still keep solid after, while figure 73 asks for fullwidth aki. The item body has neither `してはならない` nor `原則として`.

The `may` slice of `requirement-p0478` (solid line-end close instead of half em) is documented here when authors choose solid setting at line ends. The engine accepts solid or half em leftovers at measured line ends.

## Table cell padding

`note-n267` asks for half of the table character size in horizontal tables, a quarter when space is tight, and not solid. The engine default is half. A document class may set `tableCellPadEm` to `0.25`. Values below `0.25`, including `0`, reject the class. The NOTE wording is `とするとよい`, so the traceability rows stay `recorded` and stay out of `platform_closure_ids`.

## Hanging punctuation default

NOTE describes hanging punctuation as optional. Figure `fig2_54` shows the hanging form. Bunchou currently wraps. jlreq hangs only when `hanging_punctuation` is set. Default remains wrap unless a later profile asks for hanging.
