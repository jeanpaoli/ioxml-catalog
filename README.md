# IOXML Catalog

A curated directory of XML applications across every field: standards and vocabularies,
languages, software and projects. It is built with XML technologies only.

**Website:** https://jeanpaoli.github.io/ioxml-catalog/

Each application has an XML record that says what it does, where it is used, who maintains
it and where it stands in its lifecycle. For dormant or superseded projects, the record points
to archives and successors, and helps organise their stewardship.

This catalogue was developed from a document describing the needs for an XML standards and
tools registry, spearheaded by Emmanuel Chateau-Dutier as part of the IOXML community initiative.
This repository is the prototype for **step 1** of that document's workplan: adopt a record
standard and create the directory.

## How it works

```
records/*.xml ──RELAX NG──▶ ──Schematron──▶ ──XSLT 3.0──▶ _site/  (XHTML)
      ▲                                                     │
 curators add files ◀── GitHub issue ◀── XForms form ◀──────┘
```

| Folder | What it holds |
|---|---|
| `records/` | One XML file per catalogued application. **This is the catalogue.** |
| `schema/entry.rnc` | Record structure (RELAX NG, compact syntax). |
| `schema/entry.sch` | Business rules (Schematron): vocabulary lookups, links between records, stewardship notes. |
| `vocab/` | Controlled vocabularies in SKOS: types (ADMS + DCMI Type), technical functions, subject domains, pathways (e.g. minimal computing), lifecycle status. |
| `xslt/site.xsl` | Generates every page and every export. |
| `xslt/contribute.xsl` | The contribution form, written in XForms 1.1. |
| `plan/ioxml-catalog.xml` | The project's goals, audience, workplan and principles, in **StratML** (ISO 17469-1). The About page is generated from it. |
| `xslt/plan.xsl` | Fills in the plan's counts from the records, and renders the workplan on the About page. |
| `xslt/xhtml.xsl` | Puts the compiled form page in the XHTML namespace, like every other page. |
| `assets/` | CSS, logo, and two small scripts (the search filters on the Entries page, the element cloud on the home page). |
| `lib/xsltforms/` | XSLTForms, the XForms engine (LGPL-2.1), used unmodified. |
| `config.xml` | Site title, base URL and repository name. Edit if the catalogue moves. |
| `relay/` | Optional relay so the form works without a GitHub account (not deployed). |

## Standards used

Each record reuses existing vocabularies rather than inventing new ones:

- **Dublin Core** for title, description, publisher, dates and subjects
- **DOAP** for homepage and source repository
- **SPDX** for license identifiers
- **dcterms:type** with values from **ADMS** asset types (Schema, Ontology, …) and the
  **DCMI Type** vocabulary (Software, Service, Text); one catalogue value, *Language*, fills a gap
  neither list covers (XSLT, XQuery, RELAX NG, …). See `vocab/types.rdf`.
- **SKOS** for the type, function, domain, pathway and status vocabularies
- **UNESCO Thesaurus** concept URIs for subject indexing

The project's own goals, audience, workplan and principles are written in **StratML**
(`plan/ioxml-catalog.xml`), validated against the StratML schema. The build counts entries,
reviewed entries and flagged entries from the records, writes them into the published plan
(`data/plan.xml`), and generates the About page from it.

Exports: a **DCAT** catalogue of **ADMS** assets (`data/catalog.rdf`), Dublin Core
`oai_dc` records ready for OAI-PMH (`data/dublin-core.xml`), all records in one
document (`data/catalog.xml`), an **RSS 2.0** feed (`rss.xml`) and an **Atom** feed (`feed.xml`).

## A record

```xml
<entry xmlns="urn:ioxml:catalog"
       xmlns:dc="http://purl.org/dc/elements/1.1/"
       xmlns:dcterms="http://purl.org/dc/terms/"
       xmlns:doap="http://usefulinc.com/ns/doap#"
       id="mei" status="active" xml-role="primary">
  <dc:title>MEI</dc:title>
  <dcterms:alternative>Music Encoding Initiative</dcterms:alternative>
  <dc:description>A community-driven framework for encoding music notation…</dc:description>
  <dcterms:type uri="http://purl.org/adms/assettype/Schema">Schema</dcterms:type>
  <dc:publisher>Music Encoding Initiative</dc:publisher>
  <doap:homepage>https://music-encoding.org/</doap:homepage>
  <doap:repository>https://github.com/music-encoding/music-encoding</doap:repository>
  <license spdx="ECL-2.0"/>
  <classification>
    <function ref="music-encoding"/>
    <domain ref="music"/>
    <dc:subject scheme="unesco" uri="http://vocabularies.unesco.org/thesaurus/concept353">Music</dc:subject>
  </classification>
  <related ref="musicxml" type="alternative-to"/>
  <record-info>
    <dcterms:created>2026-12-05</dcterms:created>
    <dcterms:modified>2026-12-05</dcterms:modified>
    <curation state="draft">Seed entry written from public sources; pending review by a curator.</curation>
  </record-info>
</entry>
```

## Building locally

Needs Java 11 or later. The XML tools (Saxon-HE, Jing, Xerces, SchXslt2) are
downloaded from Maven Central on the first run, and the StratML schema from stratml.us; XSLTForms is included in `lib/`.

```bash
./build.sh            # validate all records, then build _site/
./build.sh --check    # validate only
```

Open `_site/index.html` in a browser.

## Adding or correcting an entry

- **Anyone:** use the form on the website (*Suggest an application*), or open an issue.
- **XML people:** on the same page, choose *Paste XML* and paste a full `<entry>` record or just
  some of its elements. The wrapper and namespaces are added, and the form is filled in from it.

The form is written in **XForms 1.1**: the record you are writing is an XForms instance, and the
checks are XForms bindings that mirror the RELAX NG schema and the Schematron rules. At build time,
`build.sh` compiles the XForms page to XHTML with XSLTForms and Saxon, so browsers need no XSLT engine
of their own (Chrome is removing it); in the browser, XSLTForms' script runs the form.
- **Curators:** add or edit a file in `records/`, run `./build.sh --check`, and commit.
  On every push to `main`, GitHub Actions validates the records, rebuilds the site
  and publishes it to GitHub Pages.

## Status of the seed data

The 35 seed entries were written from public sources to show the format. Every
one is marked `curation state="draft"` until a curator has reviewed it.
UNESCO concept URIs were checked against the live thesaurus.
