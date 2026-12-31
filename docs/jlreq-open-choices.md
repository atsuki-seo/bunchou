# JLREQ open choices

These items stay unimplemented. Experiments did not settle them. Official product promise remains `platform_closure_ids` in `docs/house-style-execution-plan.json`.

## Table 4 and Table 5 as author profiles

Table 3 is the default reduction table. Table 6 is the default expansion table. Table 4 and Table 5 are alternative preference profiles. No manuscript key selects them today.

Measured options:

- Keep Table 3 and Table 6 as the only engine defaults.
- Add an author profile that selects Table 4 or Table 5.

## Authoring grammar that does not exist yet

Current grammar has no notation for jidori, furiwake, tabs, superscripts, sidenotes, or naka-tobira. Notation-dependent processing stays at measurement and gap recording.

## JLREQ rows in `platform_closure_ids`

This work puts JLREQ rows on a traceability matrix and greens the adopted rows. Adding those rows to official `platform_closure_ids` is a separate product decision. Baseline gaps are in `docs/jlreq-preimplementation-gaps.md`.

## Copying the corpus into this repository

The corpus stays at `~/Documents/jlreq-corpus`. Bunchou reads it through lookup, inventory, and images. It does not vendor the corpus.

## Hanging punctuation default

NOTE describes hanging punctuation as optional. Figure `fig2_54` shows the hanging form. Bunchou currently wraps. jlreq hangs only when `hanging_punctuation` is set. Default remains wrap unless a later profile asks for hanging.
