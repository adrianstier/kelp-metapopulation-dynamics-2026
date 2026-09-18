# Literature provenance and review coverage

Collection and review date: **2026-09-17**. This is a scoped research library for this repository, not a systematic review or a complete copy of every local scientific PDF.

The source-snapshot and PDF links below require the local collection. The published validation report checks that local collection, not availability of every link on GitHub. Rebuild commands require the local inputs and cannot run from a fresh public clone alone.

## Discovery

- The read-only central catalog was `/Users/adrianstier/literature-db/literature.sqlite`. Its literature records and source-file mappings were used alongside the underlying local PDFs. The initial candidate snapshot contains 358 records; author/year and citation follow-ups recovered additional papers with filename-style titles.
- The local inventory covers **96 literature directories and 7,535 PDF paths**. These are paths, not unique papers. It includes substantial duplication among repositories and Zotero-derived copies. See [directory inventory](index/local_repository_inventory.json).
- The additional first-page scan covers **1,026 local PDF paths** not matched to catalog file paths. This was discovery screening, not full-text reading of all 1,026 documents. See [scan snapshot](index/unindexed_repo_pdf_scan.json).
- The live Zotero Web API was queried across the personal library and **63 accessible group libraries**, using `kelp`, `Macrocystis`, `metapopulation`, `synchrony`, `state-space`, and `occupancy`. Paginated results, query outcomes and live attachment metadata were saved. There are **595 returned library-item records**, including duplicates across libraries. All 384 library/query combinations completed. See [search log](index/zotero_api_search_log.json), [item snapshot](index/zotero_api_items.json), and [attachment inventory](index/zotero_attachment_inventory.json).
- The neighboring `sbc-el-nino-2026` library supplied additional PDFs and citation metadata. Its annotations were not reused; this project's notes were authored from inspected paper text.
- Citation follow-up recovered Wanner et al. (2024) from the [author-hosted PDF](https://castorani.evsc.virginia.edu/wp-content/uploads/2024/02/Wanner-et-al_Ecology.pdf) and the correctly identified Mann (1977) article from the [publisher PDF](https://hmr.biomedcentral.com/counter/pdf/10.1007/BF02207854.pdf).

The [source index](index/source_screening.csv) maps catalog candidates, Zotero hits and local paths to retained records where a match was established. An unmatched source is **not** automatically a distinct or irrelevant paper: some are aliases, datasets, peripheral topics or candidates outside this pass. Unselected sources were not all read. The API queries search Zotero item metadata; they are not a full-text search of every attachment. The directory inventory is the search boundary, not a claim to have found every PDF anywhere on the computer.

Dataset citations discovered through Zotero are retained separately in [dataset_discovery.csv](index/dataset_discovery.csv). They are metadata leads, not newly downloaded or verified data releases. Use the repository's existing `data/metadata/` manifests for actual analysis-input versions.

## Identity, versions and corrections

Each active main PDF was copied into this repository, checked for a valid PDF structure, identified from its opening text, and hashed. Copies are independent of the source library. Readable filenames retain stable IDs. Duplicate catalog records point to canonical records rather than contributing duplicate bibliography entries. The [identity audit](index/identity_audit.csv) and [curated source snapshot](index/merged_records.json) preserve corrections and rejected identifiers.

Crossref metadata was fetched for DOI-bearing selected citations and checked against their titles. The cache retains both the rejected Johansson DOI record and the corrected one. A rate-limited initial pass was retried with pacing and backoff; final responses were successful. Crossref metadata improves author lists, venue and pagination, but is not a substitute for inspecting PDF identity. Issue year is used where verified; online dates may differ.

Material corrections include:

| Record | Problem | Resolution |
|---|---|---|
| Mann 1977 (`p004524`) | The catalog DOI and PDF belonged to Platt & Denman's pelagic-ecosystem paper. | Wrong copy quarantined; correct Mann PDF recovered with DOI `10.1007/BF02207854`. |
| Steneck et al. 2013 (`p004690`) | The supplied PDF and DOI belonged to Stallings & Dingeldein's synergistic-predation paper. | Wrong copy quarantined; intended DOI corrected to `10.5343/bms.2011.1148`; main kelp PDF remains missing. |
| Wheeler 1980 (`p004536`) | The PDF was cataloged as Gerard's 1982 nitrogen-reserves paper. | Citation now matches Wheeler's actual PDF. Gerard's intended paper is retained separately as a missing-PDF citation with DOI `10.1007/BF00397251`. |
| Johansson et al. 2015 (`p004702`) | A plausible-looking Molecular Ecology DOI resolved to an insecticide/stinkbug paper. | Corrected to `10.1111/mec.13371`, matching the kelp PDF and publisher. |
| Liang et al. 2024 (`p004783`) | The initial file was only Appendix S1, and authors were misattributed. | Main article recovered from local Zotero storage; supplement retained separately; authors corrected. |
| Starko et al. 2022 | A duplicate accepted-manuscript record used a Zenodo dataset DOI. | Canonical article uses `10.1002/eap.2673`; duplicate provenance retained. |
| Reed 2006; Zimmerman 1986; Johansson 2015; Cavanaugh 2013 | Filename-style catalog records duplicated identified works. | Canonical IDs retained; extra copies archived and excluded from active counts. |
| Smith thesis (`p008399`) | The abbreviated catalog entry implied a different year/title. | Identified as the 2022 thesis *Novel interactions in tropicalised ecosystems* and archived outside the scoped active library. |
| Bell and Siegel | Online publication was December 2021; issue year is 2022. | Cite PNAS 119(1), 2022; both dates documented. |
| Castorani et al. 2017 (`p008301`) | A filename-style title omitted searchable kelp/metapopulation terms. | Recovered by author/year follow-up; full citation and annotation added. |

The two quarantined wrong-paper PDFs and six archived duplicate/excluded copies remain available for audit. They are not counted as reviewed kelp papers. Source libraries and Zotero records were not edited. The public repository contains authored notes and curated citation indexes; PDFs, extracted full text and raw snapshots remain local.

## What “read” means here

Every active main work has an authored annotation grounded in inspected text. Most received a **targeted full-text review**: opening/abstract plus selected relevant methods, results, discussion or synthesis passages. Core methodological and demographic papers received additional targeted inspection. This is **not cover-to-cover reading of every work**, a full replication audit, or verification of every table, numerical result and supplementary analysis. Page/section evidence is recorded in each note and [reading_status.csv](index/reading_status.csv).

The one-page Rassweiler et al. data paper was read in full, but its linked dataset supplement was not thereby reviewed. Liang's separate Appendix S1 received identity and selected figure-caption review; numerical tables and rendered figures were not independently audited. The six works without a verified main PDF are explicitly unread and excluded from the findings-based bibliography.

All active PDFs have searchable text with PDF-page markers. Column-aware extraction was preferred; the Halpern (2006), Dayton storm (1984), and Dayton patch-dynamics (1984) scans required OCR. Older publisher/JSTOR extractions can contain interleaved columns, broken mathematical symbols or adjacent article fragments. These limitations are stated in relevant notes. Consult the actual page before quoting, transcribing numbers or implementing equations.

Two herring technical reports carry a cover condition, “Not to be cited without permission of authors.” They remain internal background and are flagged in their notes and BibTeX entries.

## Rebuild and audit

The authoritative inputs for rendering are `index/merged_records.json` and `index/annotations.json`. Run:

```bash
python3 scripts/literature/build_library.py
python3 scripts/literature/build_source_index.py
python3 scripts/literature/validate_library.py
```

These commands use local curated snapshots. They do not refresh Zotero, change central-library files, or automatically declare papers read. Acquisition scripts record earlier stages and should be used against new staging snapshots rather than rerun over the curated library. See [build counts](index/build_summary.json) and [validation report](index/validation.json).
