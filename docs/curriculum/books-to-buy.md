# Books to buy

Paid books the roadmap names, in the order you will need them. Prices and editions change, so check before buying. An ebook or PDF is easiest: it goes straight into the book's `raw/` folder for digestion. A paper copy needs scanning first.

**Status 2026-11-26:** all 16 are in their `raw/` folders and prepped, with Rudin's *Real and Complex Analysis* in place of Folland and Lee for geometry. Spivak's *Combined Answer Book* was added the same day. Courant came as DjVu and was converted with `ddjvu -format=pdf` (`brew install djvulibre`). Courant, Dummit and Foote, Munkres, Schaum's, Evans and the Spivak answer book are scans with no text layer; Haiku reads them as page images, which tested fine.

Free books and OpenStax cover every subject through Phase 2 without buying anything. "Optional" means a free source in `manifest.json` already does the same job.

| When | Book | Manifest id | Need |
|---|---|---|---|
| Phase 2, calculus | Spivak, *Calculus* (4th ed.), plus its *Combined Answer Book* | `spivak-calculus` | Buy. The rigorous pass after Leonard; the answers make its exercises usable. |
| Phase 2, calculus | Courant and John, *Introduction to Calculus and Analysis*, Vol. 1 and 2 | `courant-calculus` | Optional. Vol. 2 is the rigorous multivariable text. |
| Phase 2, linear algebra | Hoffman and Kunze, *Linear Algebra* (2nd ed.) | `hoffman-kunze` | Optional. Treil and Axler are free. |
| Proofs bridge | Velleman, *How to Prove It* (3rd ed.) | `velleman-how-to-prove-it` | Optional. Hammack's *Book of Proof* is free. |
| Phase 3, real analysis | Abbott, *Understanding Analysis* (2nd ed.) | `abbott-understanding-analysis` | Buy. Read first. |
| Phase 3, real analysis | Rudin, *Principles of Mathematical Analysis* (3rd ed.) | `rudin-pma` | Buy. Chapters 1 to 7 after Abbott. |
| Phase 3, real analysis | Apostol, *Mathematical Analysis* (2nd ed.) | `apostol-analysis` | Optional. Only if Rudin is too terse. |
| Phase 3, abstract algebra | Scherk, *Algebra: A Computational Introduction* | `scherk-algebra` | Buy. The roadmap's primary text (it calls it *Abstract Algebra: A Computational Introduction*). |
| Phase 3, abstract algebra | Dummit and Foote, *Abstract Algebra* (3rd ed.) | `dummit-foote` | Optional. Reference. |
| Phase 3, abstract algebra | Gallian, *Contemporary Abstract Algebra* | `gallian` | Optional. Gentler exercises; Judson is free. |
| Phase 3, topology | Munkres, *Topology* (2nd ed.) | `munkres-topology` | Buy. The main problem source; chapter 1 also helps the proofs bridge. |
| Phase 3, topology | Lipschutz, *Schaum's Outline of General Topology* | `schaum-topology` | Buy. Cheap, many solved problems. |
| Phase 3, topology | Willard, *General Topology* (Dover) | `willard-topology` | Optional. Alternative to Munkres. |
| Phase 3, PDEs | Evans, *Partial Differential Equations* (2nd ed.) | `evans-pde` | Later. Only after measure theory. |
| Phase 4, measure theory | Folland, *Real Analysis* (2nd ed.), or Rudin, *Real and Complex Analysis* | `folland-real-analysis` | Buy one, if you take the analysis track. |
| Phase 4, differential geometry | Lee, *Introduction to Smooth Manifolds* (2nd ed.), or do Carmo | `lee-smooth-manifolds` | Buy one, if you take the geometry track. |

Not a book: Jason Gibson's courses (mathandscience.com) are a paid subscription. The roadmap mentions them only as an alternative for precalculus, and Leonard covers the same ground for free.

## After buying

1. Put the PDF in `staging/curriculum/<subject>/<manifest id>/raw/`.
2. Change the book's `digest` in `manifest.json` from `after_purchase` to `yes`.
3. Run `scripts/curriculum/prep.py prep <manifest id>`, then `run`.
