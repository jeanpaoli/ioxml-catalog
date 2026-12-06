<?xml version="1.0" encoding="UTF-8"?>
<!--
  IOXML Catalog — site generator (XSLT 3.0).

  Input : records/*.xml (catalogue entries), vocab/*.rdf (SKOS vocabularies), config.xml
  Output: the static website (HTML) and open-data exports:
          data/catalog.rdf  DCAT catalogue of ADMS assets (RDF/XML)
          data/catalog.xml  all records in one XML document
          data/dublin-core.xml  simple Dublin Core (oai_dc) records, ready for OAI-PMH
          rss.xml           RSS 2.0 feed of entries
          feed.xml          Atom feed of entries
  Run   : java -cp saxon.jar net.sf.saxon.Transform -xsl:xslt/site.xsl -it:main out=file:/…/_site/
-->
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:map="http://www.w3.org/2005/xpath-functions/map"
    xmlns:c="urn:ioxml:catalog"
    xmlns:dc="http://purl.org/dc/elements/1.1/"
    xmlns:dcterms="http://purl.org/dc/terms/"
    xmlns:doap="http://usefulinc.com/ns/doap#"
    xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
    xmlns:skos="http://www.w3.org/2004/02/skos/core#"
    xmlns:f="urn:ioxml:xslt-functions"
    xmlns:xf="http://www.w3.org/2002/xforms"
    exclude-result-prefixes="#all"
    expand-text="yes">

  <xsl:output method="xhtml" html-version="5" encoding="UTF-8" indent="no" omit-xml-declaration="yes"/>
  <xsl:output name="xml" method="xml" encoding="UTF-8" indent="yes"/>

  <!-- Where the sources live, and where to write the site. -->
  <xsl:param name="src" as="xs:string" select="resolve-uri('../', static-base-uri())"/>
  <xsl:param name="out" as="xs:string" select="resolve-uri('../_site/', static-base-uri())"/>
  <!-- Pages written in XForms go here first; build.sh turns them into HTML with XSLTForms. -->
  <xsl:param name="build" as="xs:string" select="resolve-uri('../_build/', static-base-uri())"/>

  <xsl:include href="contribute.xsl"/>

  <xsl:variable name="config" select="doc($src || 'config.xml')/config"/>
  <xsl:variable name="site-title" select="string($config/title)"/>
  <xsl:variable name="tagline" select="string($config/tagline)"/>
  <xsl:variable name="base" select="string($config/base-url)"/>
  <xsl:variable name="repo" select="string($config/repository)"/>
  <xsl:variable name="repo-url" select="'https://github.com/' || $repo"/>

  <xsl:variable name="F" select="doc($src || 'vocab/functions.rdf')"/>
  <xsl:variable name="D" select="doc($src || 'vocab/domains.rdf')"/>
  <xsl:variable name="S" select="doc($src || 'vocab/status.rdf')"/>
  <xsl:variable name="TY" select="doc($src || 'vocab/types.rdf')"/>
  <xsl:variable name="P" select="doc($src || 'vocab/pathways.rdf')"/>

  <xsl:variable name="entries" as="element(c:entry)*">
    <xsl:perform-sort select="collection($src || 'records?select=*.xml')/c:entry">
      <xsl:sort select="lower-case(dc:title)"/>
    </xsl:perform-sort>
  </xsl:variable>

  <xsl:variable name="last-modified" select="max($entries/c:record-info/dcterms:modified/xs:date(.))"/>

  <!-- ============================================================ -->
  <!-- Vocabulary helpers                                            -->
  <!-- ============================================================ -->

  <xsl:function name="f:id" as="xs:string">
    <xsl:param name="concept" as="element()"/>
    <xsl:sequence select="substring-after($concept/@rdf:about, '#')"/>
  </xsl:function>

  <xsl:function name="f:concept" as="element(skos:Concept)?">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$vocab//skos:Concept[@rdf:about = '#' || $id]"/>
  </xsl:function>

  <xsl:function name="f:label" as="xs:string">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="string((f:concept($vocab, $id)/skos:prefLabel, $id)[1])"/>
  </xsl:function>

  <xsl:function name="f:top" as="element(skos:Concept)*">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:sequence select="$vocab//skos:Concept[skos:topConceptOf]"/>
  </xsl:function>

  <xsl:function name="f:children" as="element(skos:Concept)*">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$vocab//skos:Concept[skos:broader/@rdf:resource = '#' || $id]"/>
  </xsl:function>

  <!-- The top-level group a concept belongs to (itself, for a top concept). -->
  <xsl:function name="f:group" as="xs:string">
    <xsl:param name="vocab" as="document-node()"/>
    <xsl:param name="id" as="xs:string"/>
    <xsl:variable name="b" select="f:concept($vocab, $id)/skos:broader/@rdf:resource"/>
    <xsl:sequence select="if ($b) then substring-after($b, '#') else $id"/>
  </xsl:function>

  <xsl:function name="f:entry-groups" as="xs:string*">
    <xsl:param name="e" as="element(c:entry)"/>
    <xsl:sequence select="distinct-values($e/c:classification/c:function/@ref ! f:group($F, .))"/>
  </xsl:function>

  <xsl:function name="f:entry-domain-groups" as="xs:string*">
    <xsl:param name="e" as="element(c:entry)"/>
    <xsl:sequence select="distinct-values($e/c:classification/c:domain/@ref ! f:group($D, .))"/>
  </xsl:function>

  <xsl:function name="f:with-function" as="element(c:entry)*">
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$entries[c:classification/c:function/@ref = $id]"/>
  </xsl:function>

  <xsl:function name="f:with-function-group" as="element(c:entry)*">
    <xsl:param name="g" as="xs:string"/>
    <xsl:sequence select="$entries[f:entry-groups(.) = $g]"/>
  </xsl:function>

  <xsl:function name="f:with-domain" as="element(c:entry)*">
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$entries[c:classification/c:domain/@ref = $id]"/>
  </xsl:function>

  <xsl:function name="f:with-domain-group" as="element(c:entry)*">
    <xsl:param name="g" as="xs:string"/>
    <xsl:sequence select="$entries[f:entry-domain-groups(.) = $g]"/>
  </xsl:function>

  <xsl:function name="f:entry" as="element(c:entry)?">
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$entries[@id = $id]"/>
  </xsl:function>

  <!-- dcterms:type values: concepts of vocab/types.rdf, identified by their full URI. -->
  <xsl:function name="f:type-concept" as="element(skos:Concept)?">
    <xsl:param name="uri" as="xs:string"/>
    <xsl:sequence select="$TY//skos:Concept[resolve-uri(@rdf:about, base-uri(.)) = $uri]"/>
  </xsl:function>

  <xsl:function name="f:type-group" as="xs:string">
    <xsl:param name="e" as="element(c:entry)"/>
    <xsl:sequence select="string((f:type-concept($e/dcterms:type[1]/@uri)/skos:broader/substring-after(@rdf:resource, '#'), 'standards')[1])"/>
  </xsl:function>

  <xsl:function name="f:type-labels" as="xs:string">
    <xsl:param name="e" as="element(c:entry)"/>
    <xsl:sequence select="string-join($e/dcterms:type ! string((f:type-concept(@uri)/skos:prefLabel, .)[1]), ', ')"/>
  </xsl:function>

  <xsl:function name="f:with-type-group" as="element(c:entry)*">
    <xsl:param name="g" as="xs:string"/>
    <xsl:sequence select="$entries[f:type-group(.) = $g]"/>
  </xsl:function>

  <xsl:function name="f:with-pathway" as="element(c:entry)*">
    <xsl:param name="id" as="xs:string"/>
    <xsl:sequence select="$entries[c:classification/c:pathway/@ref = $id]"/>
  </xsl:function>

  <xsl:function name="f:plural" as="xs:string">
    <xsl:param name="n" as="xs:integer"/>
    <xsl:param name="word" as="xs:string"/>
    <xsl:sequence select="$n || ' ' || (if ($n = 1) then $word else if (ends-with($word, 'y')) then replace($word, 'y$', 'ies') else $word || 's')"/>
  </xsl:function>

  <xsl:function name="f:host" as="xs:string">
    <xsl:param name="url" as="xs:string"/>
    <xsl:sequence select="replace(replace($url, '^https?://(www\.)?', ''), '/$', '')"/>
  </xsl:function>

  <xsl:variable name="relation-labels" select="map {
      'see-also': 'See also', 'built-on': 'Built on',
      'superseded-by': 'Superseded by', 'alternative-to': 'Alternative' }"/>

  <xsl:variable name="domain-colors" select="map {
      'art-culture': ('#e11d48', '#f59e0b'), 'media': ('#db2777', '#8b5cf6'),
      'web-publishing': ('#2563eb', '#06b6d4'), 'knowledge-data': ('#0d9488', '#84cc16'),
      'industry': ('#475569', '#0ea5e9'), 'commerce': ('#047857', '#22c55e'),
      'aeronautic': ('#1d4ed8', '#38bdf8'), 'health': ('#dc2626', '#fb7185'),
      'biology': ('#15803d', '#a3e635') }"/>

  <xsl:variable name="icons" select="map {
      'foundations': 'M12 2 2 7l10 5 10-5-10-5z M2 17l10 5 10-5 M2 12l10 5 10-5',
      'description': 'M20.6 13.4 13.4 20.6a2 2 0 0 1-2.8 0L3 13V3h10l7.6 7.6a2 2 0 0 1 0 2.8z M7.5 7.5h.01',
      'content': 'M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z M14 2v6h6 M16 13H8 M16 17H8 M10 9H8',
      'processing': 'M16 3h5v5 M4 20 21 3 M21 16v5h-5 M15 15l6 6 M4 4l5 5',
      'delivery': 'M22 2 11 13 M22 2l-7 20-4-9-9-4 20-7z',
      'application': 'M3 3h18v18H3z M3 9h18 M9 21V9',
      'ai': 'M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9z M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z',
      'search': 'M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16z M21 21l-4.35-4.35',
      'alert': 'M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z M12 9v4 M12 17h.01',
      'arrow': 'M5 12h14 M12 5l7 7-7 7',
      'spark': 'M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9z M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z' }"/>

  <xsl:function name="f:icon" as="element()">
    <xsl:param name="name" as="xs:string"/>
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor"
         stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
      <path d="{$icons($name)}"/>
    </svg>
  </xsl:function>

  <!-- ============================================================ -->
  <!-- Entry point                                                  -->
  <!-- ============================================================ -->

  <xsl:template name="main">
    <xsl:call-template name="home"/>
    <xsl:call-template name="entries-page"/>
    <xsl:call-template name="functions-page"/>
    <xsl:call-template name="domains-page"/>
    <xsl:call-template name="stewardship-page"/>
    <xsl:for-each select="f:top($P)"><xsl:call-template name="pathway-page"/></xsl:for-each>
    <xsl:call-template name="about-page"/>
    <xsl:call-template name="contribute-page"/>
    <xsl:apply-templates select="$entries" mode="entry-page"/>
    <xsl:call-template name="export-rdf"/>
    <xsl:call-template name="export-xml"/>
    <xsl:call-template name="export-dc"/>
    <xsl:call-template name="export-rss"/>
    <xsl:call-template name="export-atom"/>
    <xsl:message>Built {count($entries)} entries into {$out}</xsl:message>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Page shell                                                   -->
  <!-- ============================================================ -->

  <xsl:template name="page">
    <xsl:param name="file" as="xs:string"/>
    <xsl:param name="title" as="xs:string"/>
    <xsl:param name="description" as="xs:string" select="$tagline"/>
    <xsl:param name="root" as="xs:string" select="''"/>
    <xsl:param name="current" as="xs:string" select="''"/>
    <xsl:param name="dark" as="xs:boolean" select="false()"/>
    <xsl:param name="scripts" as="xs:string*" select="()"/>
    <xsl:param name="content" as="node()*"/>
    <xsl:param name="head" as="node()*" select="()"/>
    <xsl:param name="xforms" as="xs:boolean" select="false()"/>
    <xsl:variable name="html" as="element()">
      <html lang="en">
        <head>
          <meta charset="utf-8"/>
          <meta name="viewport" content="width=device-width, initial-scale=1"/>
          <title>{if ($title = $site-title) then $title else $title || ' · ' || $site-title}</title>
          <meta name="description" content="{$description}"/>
          <meta name="generator" content="XSLT 3.0"/>
          <link rel="icon" href="{$root}assets/favicon.svg" type="image/svg+xml"/>
          <link rel="stylesheet" href="{$root}assets/style.css"/>
          <link rel="alternate" type="application/rss+xml" title="{$site-title}" href="{$root}rss.xml"/>
          <link rel="alternate" type="application/atom+xml" title="{$site-title}" href="{$root}feed.xml"/>
          <link rel="alternate" type="application/rdf+xml" title="DCAT catalogue" href="{$root}data/catalog.rdf"/>
          <xsl:for-each select="$scripts">
            <script src="{$root}assets/{.}" defer="defer"></script>
          </xsl:for-each>
          <xsl:sequence select="$head"/>
        </head>
        <body>
          <header class="site-header{if ($dark) then ' on-dark' else ''}">
            <div class="wrap">
              <a class="brand" href="{$root}index.html">
                <img class="brand-mark" src="{$root}assets/logo.svg" alt=""/>
                <span class="brand-name">IO<span>XML</span> Catalog</span>
              </a>
              <nav class="nav" aria-label="Main">
                <xsl:for-each select="(['entries', 'Entries'], ['functions', 'Functions'], ['domains', 'Domains'],
                                       ['stewardship', 'Status'], ['about', 'About'])">
                  <a href="{$root}{?1}.html">
                    <xsl:if test="?1 = $current"><xsl:attribute name="class">current</xsl:attribute></xsl:if>
                    {?2}
                  </a>
                </xsl:for-each>
                <a class="cta" href="{$root}contribute.html">Suggest<span class="cta-long"> an application</span></a>
              </nav>
            </div>
          </header>
          <main>
            <xsl:sequence select="$content"/>
          </main>
          <footer class="site-footer">
            <div class="wrap">
              <div class="cols">
                <div>
                  <a class="brand" href="{$root}index.html">
                    <img class="brand-mark" src="{$root}assets/logo.svg" alt=""/>
                    <span class="brand-name">IO<span>XML</span> Catalog</span>
                  </a>
                  <p>{$tagline} Curated by people, built entirely with XML technologies.</p>
                </div>
                <div>
                  <h4>Explore</h4>
                  <a href="{$root}entries.html">All entries</a>
                  <a href="{$root}functions.html">By function</a>
                  <a href="{$root}domains.html">By domain</a>
                  <a href="{$root}stewardship.html">Lifecycle status</a>
                </div>
                <div>
                  <h4>Project</h4>
                  <a href="{$root}about.html">About the catalogue</a>
                  <a href="{$root}contribute.html">Suggest an application</a>
                  <a href="{$repo-url}">Source on GitHub</a>
                </div>
                <div>
                  <h4>Open data</h4>
                  <a href="{$root}data/catalog.rdf">DCAT</a>
                  <a href="{$root}data/catalog.xml">Catalogue XML</a>
                  <a href="{$root}data/dublin-core.xml">Dublin Core</a>
                  <a href="{$root}rss.xml">RSS feed</a>
                  <a href="{$root}feed.xml">Atom feed</a>
                </div>
              </div>
              <div class="fine">
                <span>Generated with XSLT 3.0 from {count($entries)} XML records · validated with RELAX NG and Schematron</span>
                <span>Updated {format-date($last-modified, '[MNn] [D], [Y]')}</span>
              </div>
            </div>
          </footer>
        </body>
      </html>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="$xforms">
        <xsl:result-document href="{$build}{replace($file, '\.html$', '.xhtml')}" method="xml" indent="no">
          <xsl:apply-templates select="$html" mode="xhtml"/>
        </xsl:result-document>
      </xsl:when>
      <xsl:otherwise>
        <xsl:result-document href="{$out}{$file}">
          <xsl:apply-templates select="$html" mode="xhtml">
            <xsl:with-param name="xforms" select="false()" tunnel="yes"/>
          </xsl:apply-templates>
        </xsl:result-document>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- XHTML output: HTML elements move into the XHTML namespace. On the XForms page, XForms markup
       and instance data stay as they are, and the prefixes used in XForms XPath are declared on <html>. -->
  <xsl:template match="html" mode="xhtml" priority="2">
    <xsl:param name="xforms" select="true()" tunnel="yes"/>
    <html xmlns="http://www.w3.org/1999/xhtml">
      <xsl:if test="$xforms">
      <xsl:namespace name="xf" select="'http://www.w3.org/2002/xforms'"/>
      <xsl:namespace name="ev" select="'http://www.w3.org/2001/xml-events'"/>
      <xsl:namespace name="c" select="'urn:ioxml:catalog'"/>
      <xsl:namespace name="dc" select="'http://purl.org/dc/elements/1.1/'"/>
      <xsl:namespace name="dcterms" select="'http://purl.org/dc/terms/'"/>
      <xsl:namespace name="doap" select="'http://usefulinc.com/ns/doap#'"/>
      </xsl:if>
      <xsl:apply-templates select="@*, node()" mode="xhtml"/>
    </html>
  </xsl:template>
  <xsl:template match="*[namespace-uri() = '']" mode="xhtml">
    <xsl:element name="{local-name()}" namespace="http://www.w3.org/1999/xhtml">
      <xsl:apply-templates select="@*, node()" mode="xhtml"/>
    </xsl:element>
  </xsl:template>
  <xsl:template match="*" mode="xhtml">
    <xsl:copy copy-namespaces="no">
      <xsl:apply-templates select="@*, node()" mode="xhtml"/>
    </xsl:copy>
  </xsl:template>
  <xsl:template match="xf:instance" mode="xhtml">
    <xsl:copy-of select="."/>
  </xsl:template>
  <xsl:template match="@* | text() | comment()" mode="xhtml">
    <xsl:copy/>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Reusable fragments                                           -->
  <!-- ============================================================ -->

  <xsl:template match="c:entry" mode="card">
    <xsl:param name="root" select="''"/>
    <xsl:variable name="groups" select="f:entry-groups(.)"/>
    <xsl:variable name="search" select="lower-case(string-join((dc:title, dcterms:alternative, dc:description,
        dc:publisher, c:formal-standard, c:classification/c:function/@ref ! f:label($F, .),
        c:classification/c:domain/@ref ! f:label($D, .), c:classification/c:pathway/@ref ! f:label($P, .),
        f:type-labels(.), c:classification/dc:subject), ' '))"/>
    <a class="card" href="{$root}entry/{@id}.html" data-search="{$search}"
       data-groups="{$groups}" data-functions="{c:classification/c:function/@ref}"
       data-domains="{distinct-values((c:classification/c:domain/@ref, f:entry-domain-groups(.)))}"
       data-status="{@status}" data-role="{@xml-role}" data-type="{f:type-group(.)}"
       data-pathways="{c:classification/c:pathway/@ref}">
      <div class="top">
        <div>
          <div class="type-line">{f:type-labels(.)}</div>
          <h3>{dc:title}</h3>
          <xsl:if test="dcterms:alternative"><div class="alt">{dcterms:alternative[1]}</div></xsl:if>
        </div>
        <xsl:if test="@status != 'active'">
          <span class="badge s-{@status}">{f:label($S, @status)}</span>
        </xsl:if>
      </div>
      <p class="desc">{dc:description}</p>
      <div class="chips">
        <xsl:for-each select="c:classification/c:function">
          <span class="chip g-{f:group($F, @ref)}"><span class="dot"></span>{f:label($F, @ref)}</span>
        </xsl:for-each>
        <xsl:if test="@xml-role = 'one-of-several'">
          <span class="chip plain">XML + other formats</span>
        </xsl:if>
        <xsl:for-each select="c:classification/c:pathway">
          <span class="chip pathway p-{@ref}">{if (@ref = 'ai') then 'AI' else f:label($P, @ref)}</span>
        </xsl:for-each>
      </div>
    </a>
  </xsl:template>

  <xsl:template name="entry-chip">
    <xsl:param name="e" as="element(c:entry)"/>
    <xsl:param name="root" select="''"/>
    <a class="chip g-{f:entry-groups($e)[1]}" href="{$root}entry/{$e/@id}.html">
      <span class="dot"></span>{$e/dc:title}
    </a>
  </xsl:template>

  <xsl:template name="monogram">
    <xsl:param name="g" as="xs:string"/>
    <xsl:variable name="colors" select="($domain-colors($g), '#6366f1', '#a855f7')"/>
    <span class="monogram" style="--m1:{$colors[1]};--m2:{$colors[2]}">{substring(f:label($D, $g), 1, 1)}</span>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Home                                                         -->
  <!-- ============================================================ -->

  <!-- Hero: one real element per vocabulary (entry id, element name). The first entries are the
       ones shown without JavaScript; assets/hero.js picks 12 at random on each visit. -->
  <xsl:variable name="hero-tags" as="array(xs:string)*" select="(
      ['dgml', 'dg:chunk'], ['tei', 'persName'], ['ubl', 'Invoice'], ['musicxml', 'score-partwise'],
      ['sbml', 'reaction'], ['s1000d', 'dmodule'], ['mathml', 'mfrac'], ['hl7-cda', 'ClinicalDocument'],
      ['ead', 'archdesc'], ['jats', 'article-title'], ['darwin-core', 'dwc:scientificName'], ['stratml', 'Goal'],
      ['automationml', 'InternalElement'], ['alto', 'String'], ['svg', 'circle'], ['xbrl', 'xbrli:context'],
      ['mei', 'note'], ['dita', 'topic'], ['docbook', 'chapter'], ['mets', 'mets:fileSec'],
      ['premis', 'premis:event'], ['xslt', 'xsl:template'], ['xproc', 'p:declare-step'], ['schematron', 'sch:assert'],
      ['skos', 'skos:prefLabel'], ['dublin-core', 'dc:creator'], ['xforms', 'xf:input'], ['relax-ng', 'element'])"/>

  <xsl:template name="home">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'index.html'"/>
      <xsl:with-param name="title" select="$site-title"/>
      <xsl:with-param name="dark" select="true()"/>
      <xsl:with-param name="scripts" select="'hero.js'"/>
      <xsl:with-param name="content">
        <section class="hero">
          <div class="wrap hero-grid">
            <div class="hero-main">
            <div class="eyebrow">A directory of XML applications</div>
            <h1>Every field runs on <em>XML</em>.</h1>
            <p class="lede">From medieval manuscripts to aircraft maintenance, from e-invoices to
              documents prepared for AI: a curated directory of XML applications (standards and
              vocabularies, languages, software and projects) at work in every field.</p>
            <form class="search" action="entries.html" method="get" role="search">
              <xsl:sequence select="f:icon('search')"/>
              <label class="sr-only" for="hero-q">Search the catalogue</label>
              <input id="hero-q" name="q" type="search" placeholder="Search applications, publishers, fields…" autocomplete="off"/>
              <button type="submit">Search</button>
            </form>
            <div class="search-hint">Try
              <a href="domains.html#health">{f:label($D, 'health')}</a>
              <a href="functions.html#ai">{f:label($F, 'ai')}</a>
              <a href="domains.html#commerce">{f:label($D, 'commerce')}</a>
              <a href="domains.html#art-culture">{f:label($D, 'art-culture')}</a>
              <a href="domains.html#music">{f:label($D, 'music')}</a>
            </div>
            </div>
            <!-- Real element names from catalogued vocabularies, each linking to its entry -->
            <div class="tag-cloud" aria-label="Elements from XML vocabularies in the catalogue">
              <xsl:for-each select="$hero-tags">
                <xsl:variable name="e" select="f:entry(?1)"/>
                <xsl:if test="$e">
                  <a class="xtag g-{f:entry-groups($e)[1]}" href="entry/{?1}.html"
                     title="{$e/dc:title}">
                    <xsl:if test="position() gt 12"><xsl:attribute name="hidden">hidden</xsl:attribute></xsl:if>
                    <code><span class="b">&lt;</span>{?2}<span class="b">&gt;</span></code>
                    <small>{$e/dc:title}</small>
                  </a>
                </xsl:if>
              </xsl:for-each>
            </div>
            <div class="stats">
              <div class="stat"><b>{count($entries)}</b><span>XML applications</span></div>
              <div class="stat"><b>{count(distinct-values($entries ! f:entry-domain-groups(.)))}</b><span>fields of use</span></div>
              <div class="stat"><b>{count(distinct-values($entries/c:classification/c:function/@ref))}</b><span>technical functions</span></div>
              <div class="stat"><b>{count(f:with-type-group('standards'))}</b><span>standards, languages and vocabularies</span></div>
              <div class="stat"><b>{count(f:with-type-group('software'))}</b><span>software tools</span></div>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="section-head">
              <div>
                <h2>Browse by function</h2>
                <p>What does the technology do? Seven families, from the syntax itself and XML for AI to
                  the applications built on it.</p>
              </div>
              <a class="more" href="functions.html">Full classification</a>
            </div>
            <div class="groups">
              <xsl:for-each select="f:top($F)">
                <xsl:variable name="g" select="f:id(.)"/>
                <a class="group-card g-{$g}" href="entries.html?group={$g}">
                  <span class="icon"><xsl:sequence select="f:icon($g)"/></span>
                  <h3>{skos:prefLabel}</h3>
                  <p>{skos:definition}</p>
                  <div class="meta">
                    <span>{f:plural(count(f:children($F, $g)), 'function')}</span>
                    <b>{f:plural(count(f:with-function-group($g)), 'entry')} →</b>
                  </div>
                </a>
              </xsl:for-each>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="section-head">
              <div>
                <h2>Browse by field</h2>
                <p>Archives and airlines, hospitals and stock exchanges, laboratories and orchestras.</p>
              </div>
              <a class="more" href="domains.html">All domains</a>
            </div>
            <div class="domains-grid">
              <xsl:for-each select="f:top($D)">
                <xsl:variable name="g" select="f:id(.)"/>
                <a class="domain-tile" href="domains.html#{$g}">
                  <xsl:call-template name="monogram"><xsl:with-param name="g" select="$g"/></xsl:call-template>
                  <div>
                    <b>{skos:prefLabel}</b>
                    <span>{f:plural(count(f:with-domain-group($g)), 'entry')} · {count(f:children($D, $g))} areas</span>
                  </div>
                </a>
              </xsl:for-each>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="section-head">
              <div>
                <h2>Browse by type</h2>
                <p>Standards and vocabularies, languages, software. Types come from ADMS and the
                  DCMI Type vocabulary.</p>
              </div>
            </div>
            <div class="type-grid">
              <xsl:for-each select="f:top($TY)">
                <xsl:variable name="g" select="f:id(.)"/>
                <div class="type-col">
                  <a class="type-head" href="entries.html?type={$g}">
                    <b>{skos:prefLabel}</b><span>{f:plural(count(f:with-type-group($g)), 'entry')} →</span>
                  </a>
                  <div class="chips">
                    <xsl:for-each select="f:children($TY, $g)">
                      <xsl:variable name="uri" select="resolve-uri(@rdf:about, base-uri(.))"/>
                      <xsl:variable name="n" select="count($entries[dcterms:type/@uri = $uri])"/>
                      <xsl:if test="$n">
                        <a class="chip plain" href="entries.html?q={encode-for-uri(lower-case(skos:prefLabel))}">{skos:prefLabel} · {$n}</a>
                      </xsl:if>
                    </xsl:for-each>
                  </div>
                </div>
              </xsl:for-each>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <a class="status-strip" href="stewardship.html">
              <b>Lifecycle status</b>
              <xsl:for-each select="f:top($S)">
                <xsl:variable name="n" select="count($entries[@status = f:id(current())])"/>
                <xsl:if test="$n"><span class="badge s-{f:id(.)}">{$n} {skos:prefLabel}</span></xsl:if>
              </xsl:for-each>
              <span class="more">Why the catalogue tracks status</span>
            </a>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="stack">
              <div>
                <div class="eyebrow">Eat our own dog food</div>
                <h2>Built with what it catalogues</h2>
                <p>Every record is an XML file described with international metadata standards,
                  validated with RELAX NG and Schematron, classified with SKOS and the UNESCO
                  Thesaurus, and turned into this website by XSLT 3.0. The contribution form is written
                  in XForms.</p>
              </div>
              <div class="stack-list">
                <xsl:for-each select="(['relax-ng', 'RELAX NG', 'Record schema'], ['schematron', 'Schematron', 'Business rules'],
                                       ['saxon', 'XSLT 3.0', 'Site generation, with Saxon'], ['skos', 'SKOS', 'Classifications'],
                                       ['dublin-core', 'Dublin Core', 'Descriptions'], ['', 'DOAP', 'Project links'],
                                       ['', 'SPDX', 'License identifiers'], ['xforms', 'XForms', 'Contribution form'])">
                  <a class="stack-item" href="{if (?1) then 'entry/' || ?1 || '.html' else 'about.html#standards'}">
                    <b>{?2}</b><span>{?3}</span>
                  </a>
                </xsl:for-each>
              </div>
            </div>
          </div>
        </section>

        <section class="block">
          <div class="wrap">
            <div class="cta-band">
              <div>
                <h2>Know an XML application that belongs here?</h2>
                <p>Suggest it in a few minutes. A curator reviews every entry before it is published.</p>
              </div>
              <a class="button accent" href="contribute.html">Suggest an application <xsl:sequence select="f:icon('arrow')"/></a>
            </div>
          </div>
        </section>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- All entries (searchable)                                     -->
  <!-- ============================================================ -->

  <xsl:template name="entries-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'entries.html'"/>
      <xsl:with-param name="title" select="'All entries'"/>
      <xsl:with-param name="current" select="'entries'"/>
      <xsl:with-param name="scripts" select="'catalog.js'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">The catalogue</div>
            <h1>All entries</h1>
            <p class="lede">{count($entries)} XML applications (standards, languages, vocabularies
              and software), each described by a structured record. Search, or filter by type,
              function, field, pathway and status.</p>
          </div>
        </div>
        <div class="toolbar">
          <div class="wrap">
            <div class="row">
              <label class="field-search">
                <xsl:sequence select="f:icon('search')"/>
                <span class="sr-only">Search</span>
                <input id="q" type="search" placeholder="Search by name, publisher, type, standard number, subject…" autocomplete="off"/>
              </label>
              <select id="f-type" aria-label="Type">
                <option value="">All types</option>
                <xsl:for-each select="f:top($TY)">
                  <option value="{f:id(.)}">{skos:prefLabel}</option>
                </xsl:for-each>
              </select>
              <select id="f-pathway" aria-label="Pathway">
                <option value="">All pathways</option>
                <xsl:for-each select="f:top($P)">
                  <option value="{f:id(.)}">{skos:prefLabel}</option>
                </xsl:for-each>
              </select>
              <select id="f-domain" aria-label="Field">
                <option value="">All fields</option>
                <xsl:for-each select="f:top($D)">
                  <option value="{f:id(.)}">{skos:prefLabel}</option>
                </xsl:for-each>
              </select>
              <select id="f-status" aria-label="Status">
                <option value="">Any status</option>
                <xsl:for-each select="f:top($S)">
                  <option value="{f:id(.)}">{skos:prefLabel}</option>
                </xsl:for-each>
              </select>
              <select id="f-role" aria-label="Role of XML">
                <option value="">XML role: any</option>
                <option value="primary">XML is the main format</option>
                <option value="one-of-several">XML is one of several formats</option>
              </select>
            </div>
            <div class="row filter-chips">
              <xsl:for-each select="f:top($F)">
                <button type="button" class="g-{f:id(.)}" data-group-filter="{f:id(.)}" aria-pressed="false">
                  <span class="dot"></span>{skos:prefLabel}
                </button>
              </xsl:for-each>
              <button type="button" id="f-reset">Clear filters</button>
            </div>
          </div>
        </div>
        <div class="wrap">
          <p class="result-count" id="result-count" aria-live="polite">Showing all {count($entries)} entries</p>
          <div class="cards" id="entry-list">
            <xsl:apply-templates select="$entries" mode="card"/>
          </div>
          <div class="empty" id="empty">
            <h3>Nothing matches yet</h3>
            <p>Perhaps it belongs in the catalogue? <a href="contribute.html">Suggest an application</a>.</p>
          </div>
          <div style="height:72px"></div>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Functions                                                    -->
  <!-- ============================================================ -->

  <xsl:template name="functions-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'functions.html'"/>
      <xsl:with-param name="title" select="'Technical functions'"/>
      <xsl:with-param name="current" select="'functions'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Classification</div>
            <h1>Technical functions</h1>
            <p class="lede">No established terminology describes XML applications by what they do,
              so the IOXML project proposes this one, published as a SKOS concept scheme
              (<a href="vocab/functions.rdf">functions.rdf</a>). Comments are welcome.</p>
            <div class="toc">
              <xsl:for-each select="f:top($F)">
                <a class="chip g-{f:id(.)}" href="#{f:id(.)}"><span class="dot"></span>{skos:prefLabel}</a>
              </xsl:for-each>
            </div>
          </div>
        </div>
        <div class="wrap">
          <xsl:for-each select="f:top($F)">
            <xsl:variable name="g" select="f:id(.)"/>
            <section class="tax-group g-{$g}" id="{$g}">
              <div class="side">
                <span class="icon"><xsl:sequence select="f:icon($g)"/></span>
                <h2>{skos:prefLabel}</h2>
                <p>{skos:definition}</p>
                <a class="count" href="entries.html?group={$g}">{f:plural(count(f:with-function-group($g)), 'entry')} →</a>
              </div>
              <div class="tax-rows">
                <xsl:for-each select="f:children($F, $g)">
                  <xsl:variable name="hits" select="f:with-function(f:id(.))"/>
                  <div class="tax-row" id="{f:id(.)}">
                    <div class="head">
                      <h3>{skos:prefLabel}</h3>
                      <span class="n">{f:plural(count($hits), 'entry')}</span>
                    </div>
                    <xsl:choose>
                      <xsl:when test="$hits">
                        <div class="chips">
                          <xsl:for-each select="$hits">
                            <xsl:call-template name="entry-chip"><xsl:with-param name="e" select="."/></xsl:call-template>
                          </xsl:for-each>
                        </div>
                      </xsl:when>
                      <xsl:otherwise><div class="none">No entry yet. <a href="contribute.html">Suggest one</a>.</div></xsl:otherwise>
                    </xsl:choose>
                    <xsl:if test="skos:example"><div class="examples"><b>Examples:</b> {skos:example}</div></xsl:if>
                  </div>
                </xsl:for-each>
              </div>
            </section>
          </xsl:for-each>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Domains                                                      -->
  <!-- ============================================================ -->

  <xsl:template name="domains-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'domains.html'"/>
      <xsl:with-param name="title" select="'Fields of use'"/>
      <xsl:with-param name="current" select="'domains'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Classification</div>
            <h1>Fields of use</h1>
            <p class="lede">Where XML applications are used, organised by the IOXML domain scheme
              (<a href="vocab/domains.rdf">domains.rdf</a>, SKOS). Entries are also indexed with the
              UNESCO Thesaurus for subjects. Grey examples are standards not yet catalogued.</p>
            <div class="toc">
              <xsl:for-each select="f:top($D)">
                <a class="chip plain" href="#{f:id(.)}">{skos:prefLabel}</a>
              </xsl:for-each>
            </div>
          </div>
        </div>
        <div class="wrap">
          <xsl:for-each select="f:top($D)">
            <xsl:variable name="g" select="f:id(.)"/>
            <xsl:variable name="colors" select="$domain-colors($g)"/>
            <section class="tax-group" id="{$g}" style="--c:{$colors[1]}">
              <div class="side">
                <xsl:call-template name="monogram"><xsl:with-param name="g" select="$g"/></xsl:call-template>
                <h2 style="margin-top:16px">{skos:prefLabel}</h2>
                <p>{count(f:children($D, $g))} areas</p>
                <a class="count" href="entries.html?domain={$g}">{f:plural(count(f:with-domain-group($g)), 'entry')} →</a>
              </div>
              <div class="tax-rows">
                <xsl:variable name="direct" select="f:with-domain($g)"/>
                <xsl:if test="$direct">
                  <div class="tax-row">
                    <div class="head"><h3>General</h3><span class="n">{f:plural(count($direct), 'entry')}</span></div>
                    <div class="chips">
                      <xsl:for-each select="$direct">
                        <xsl:call-template name="entry-chip"><xsl:with-param name="e" select="."/></xsl:call-template>
                      </xsl:for-each>
                    </div>
                  </div>
                </xsl:if>
                <xsl:for-each select="f:children($D, $g)">
                  <xsl:variable name="hits" select="f:with-domain(f:id(.))"/>
                  <div class="tax-row" id="{f:id(.)}">
                    <div class="head">
                      <h3>{skos:prefLabel}</h3>
                      <span class="n">{f:plural(count($hits), 'entry')}</span>
                    </div>
                    <xsl:if test="$hits">
                      <div class="chips">
                        <xsl:for-each select="$hits">
                          <xsl:call-template name="entry-chip"><xsl:with-param name="e" select="."/></xsl:call-template>
                        </xsl:for-each>
                      </div>
                    </xsl:if>
                    <xsl:if test="normalize-space(skos:example)"><div class="examples"><b>Examples:</b> {skos:example}</div></xsl:if>
                  </div>
                </xsl:for-each>
              </div>
            </section>
          </xsl:for-each>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Stewardship                                                  -->
  <!-- ============================================================ -->

  <xsl:template name="stewardship-page">
    <xsl:variable name="mixed" select="$entries[@xml-role = 'one-of-several']"/>
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'stewardship.html'"/>
      <xsl:with-param name="title" select="'Lifecycle status'"/>
      <xsl:with-param name="current" select="'stewardship'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Status</div>
            <h1>Lifecycle status</h1>
            <p class="lede">Each entry records where the application stands: active, dormant, at
              risk or superseded. For dormant or superseded projects, the catalogue points to archived
              resources and successors, and helps organise their transfer and stewardship: step 3 of
              the workplan.</p>
          </div>
        </div>
        <div class="wrap">
          <section class="block" style="padding-top:44px">
            <div class="cards">
              <xsl:for-each select="f:top($S)">
                <xsl:variable name="s" select="f:id(.)"/>
                <a class="card" href="entries.html?status={$s}">
                  <div class="top"><h3>{skos:prefLabel}</h3><span class="badge s-{$s}">{count($entries[@status = $s])}</span></div>
                  <p class="desc">{skos:definition}</p>
                </a>
              </xsl:for-each>
            </div>
          </section>
          <section class="block">
            <div class="section-head"><div><h2>Flagged entries</h2>
              <p>Early test cases for step 3: contacting the people in charge and, where useful,
                arranging stewardship or custody.</p></div></div>
            <div class="watch-list">
              <xsl:for-each select="$entries[@status != 'active']">
                <a class="watch-item" href="entry/{@id}.html" style="background:#fffbeb">
                  <h3>{dc:title} <span class="badge s-{@status}">{f:label($S, @status)}</span></h3>
                  <p>{c:status-note}</p>
                </a>
              </xsl:for-each>
            </div>
          </section>
          <xsl:if test="$mixed">
            <section class="block">
              <div class="section-head"><div><h2>XML among other formats</h2>
                <p>For these standards, XML is one serialization among others.</p></div></div>
              <div class="cards">
                <xsl:apply-templates select="$mixed" mode="card"/>
              </div>
            </section>
          </xsl:if>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Pathways (one page per pathway concept)                      -->
  <!-- ============================================================ -->

  <xsl:template name="pathway-page">
    <xsl:variable name="id" select="f:id(.)"/>
    <xsl:variable name="hits" select="f:with-pathway($id)"/>
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'pathway-' || $id || '.html'"/>
      <xsl:with-param name="title" select="if ($id = 'ai') then 'XML and AI' else string(skos:prefLabel)"/>
      <xsl:with-param name="current" select="'pathway-' || $id"/>
      <xsl:with-param name="content">
        <div class="page-head pathway-head p-{$id}">
          <div class="wrap">
            <div class="eyebrow">Pathway</div>
            <h1>{if ($id = 'ai') then 'XML and AI' else skos:prefLabel}</h1>
            <p class="lede">{skos:definition}</p>
            <xsl:if test="$id = 'ai'">
              <p class="lede">Language models and agents work best on documents whose structure
                and meaning are explicit. XML has carried exactly that for decades: elements say
                what each part of a document is, nesting and order are preserved, and every
                element can be addressed, validated and transformed. These applications put XML to
                work for AI.</p>
            </xsl:if>
          </div>
        </div>
        <div class="wrap">
          <section class="block" style="padding-top:44px">
            <xsl:choose>
              <xsl:when test="$hits">
                <div class="cards"><xsl:apply-templates select="$hits" mode="card"/></div>
              </xsl:when>
              <xsl:otherwise>
                <div class="empty show"><h3>No entries yet</h3>
                  <p>Know one? <a href="contribute.html">Suggest an application</a>.</p></div>
              </xsl:otherwise>
            </xsl:choose>
          </section>
          <section class="block">
            <div class="cta-band">
              <div>
                <h2>Know another one?</h2>
                <p>Tick the "{skos:prefLabel}" pathway when you suggest it.</p>
              </div>
              <a class="button accent" href="contribute.html">Suggest an application <xsl:sequence select="f:icon('arrow')"/></a>
            </div>
          </section>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- About                                                        -->
  <!-- ============================================================ -->

  <xsl:template name="about-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'about.html'"/>
      <xsl:with-param name="title" select="'About'"/>
      <xsl:with-param name="current" select="'about'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">About the project</div>
            <h1>Why a catalogue of XML applications?</h1>
            <p class="lede">One place to find XML applications in every field: what they do,
              where they are used and who maintains them.</p>
          </div>
        </div>
        <div class="wrap about">
          <nav aria-label="On this page">
            <a href="#goals">Goals</a>
            <a href="#audience">Audience</a>
            <a href="#workplan">Workplan</a>
            <a href="#curation">How entries are curated</a>
            <a href="#standards">Standards used</a>
            <a href="#data">Open data</a>
          </nav>
          <div>
            <section id="goals">
              <h2>Goals</h2>
              <div class="prose">
                <p>The directory brings together XML applications from every field, and describes
                  what each one does, where it is used and who maintains it.</p>
                <p>It also records where each application stands in its lifecycle. For dormant or
                  superseded projects, it points users to archived resources and successors, and
                  helps organise their transfer and stewardship. This work could eventually lead to a
                  stewardship strategy taken on by an international XML organisation.</p>
              </div>
            </section>
            <section id="audience">
              <h2>Audience</h2>
              <div class="prose">
                <p>XML users, and the wider technical community. Because XML technologies are used
                  in so many contexts, the catalogue aims to offer differentiated pathways (AI,
                  minimal computing and low tech, and others) and learning paths that make these
                  technologies easier to adopt.</p>
              </div>
            </section>
            <section id="workplan">
              <h2>Workplan</h2>
              <div class="steps">
                <div class="step now"><span class="num">1</span><div>
                  <h3>Adopt a standard and create the directory <span class="here">This prototype</span></h3>
                  <p>A record format built on existing standards, controlled vocabularies, and a published directory.</p></div></div>
                <div class="step"><span class="num">2</span><div>
                  <h3>Make it collaborative and spread the word</h3>
                  <p>Contributions through a public form and Git-based review; dissemination; possibly an MCP interface for AI agents.</p></div></div>
                <div class="step"><span class="num">3</span><div>
                  <h3>Identify dormant projects and organise stewardship</h3>
                  <p>Get in touch with the people in charge of dormant projects and arrange stewardship and custody.</p></div></div>
              </div>
            </section>
            <section id="curation">
              <h2>How entries are curated</h2>
              <div class="prose">
                <p>An authoritative directory needs human curation. The catalogue follows a hybrid
                  model: suggestions, whether submitted by people or one day harvested automatically,
                  become <em>candidate entries</em>, and are published only after a curator has
                  validated them.</p>
                <p>Every record shows its curation state. The seed entries of this prototype are
                  marked <span class="badge draft">Draft</span> until a curator reviews them.</p>
              </div>
            </section>
            <section id="standards">
              <h2>Standards used</h2>
              <table class="std-table">
                <thead><tr><th>Standard</th><th>Used for</th></tr></thead>
                <tbody>
                  <tr><td>Dublin Core</td><td>Title, description, publisher, dates and subjects of every record; the oai_dc export for OAI-PMH.</td></tr>
                  <tr><td>DOAP</td><td>Project homepage and source repository.</td></tr>
                  <tr><td>SPDX</td><td>License identifiers.</td></tr>
                  <tr><td>ADMS and DCMI Type</td><td>The type of each entry (dcterms:type): ADMS asset types for schemas and vocabularies, DCMI Type for software. One catalogue value, Language, fills a gap in both.</td></tr>
                  <tr><td>SKOS</td><td>The type, function, domain, pathway and status vocabularies.</td></tr>
                  <tr><td>UNESCO Thesaurus</td><td>Subject indexing, with links to the thesaurus concepts.</td></tr>
                  <tr><td>DCAT and ADMS</td><td>The RDF export: a DCAT catalogue whose entries are ADMS semantic assets.</td></tr>
                  <tr><td>RELAX NG</td><td>The record schema.</td></tr>
                  <tr><td>Schematron</td><td>Business rules: vocabulary lookups, links between records, stewardship notes.</td></tr>
                  <tr><td>XSLT 3.0</td><td>Generation of this website and of every export.</td></tr>
                  <tr><td>XHTML</td><td>Every page of this website.</td></tr>
                  <tr><td>XForms 1.1</td><td>The contribution form, run in the browser by XSLTForms.</td></tr>
                  <tr><td>RSS 2.0 and Atom</td><td>Feeds of entries.</td></tr>
                </tbody>
              </table>
            </section>
            <section id="data">
              <h2>Open data</h2>
              <div class="data-links">
                <a href="data/catalog.rdf"><b>DCAT catalogue</b><span>RDF/XML, entries as ADMS assets</span><br/><code>data/catalog.rdf</code></a>
                <a href="data/catalog.xml"><b>All records</b><span>One XML document</span><br/><code>data/catalog.xml</code></a>
                <a href="data/dublin-core.xml"><b>Dublin Core</b><span>oai_dc records</span><br/><code>data/dublin-core.xml</code></a>
                <a href="rss.xml"><b>RSS feed</b><span>RSS 2.0, entries by date</span><br/><code>rss.xml</code></a>
                <a href="feed.xml"><b>Atom feed</b><span>Entries by date</span><br/><code>feed.xml</code></a>
                <a href="vocab/functions.rdf"><b>Functions</b><span>SKOS concept scheme</span><br/><code>vocab/functions.rdf</code></a>
                <a href="vocab/domains.rdf"><b>Domains</b><span>SKOS concept scheme</span><br/><code>vocab/domains.rdf</code></a>
                <a href="vocab/types.rdf"><b>Types</b><span>ADMS + DCMI Type selection</span><br/><code>vocab/types.rdf</code></a>
                <a href="vocab/pathways.rdf"><b>Pathways</b><span>SKOS concept scheme</span><br/><code>vocab/pathways.rdf</code></a>
                <a href="schema/entry.rnc"><b>Record schema</b><span>RELAX NG compact</span><br/><code>schema/entry.rnc</code></a>
                <a href="schema/entry.sch"><b>Record rules</b><span>Schematron</span><br/><code>schema/entry.sch</code></a>
              </div>
            </section>
          </div>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Contribute                                                   -->
  <!-- ============================================================ -->


  <!-- ============================================================ -->
  <!-- Entry pages                                                  -->
  <!-- ============================================================ -->

  <xsl:template match="c:entry" mode="entry-page">
    <xsl:variable name="e" select="."/>
    <xsl:variable name="g1" select="f:entry-groups(.)[1]"/>
    <xsl:variable name="backlinks" select="$entries[c:related/@ref = current()/@id][not(@id = current()/c:related/@ref)]"/>
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'entry/' || @id || '.html'"/>
      <xsl:with-param name="title" select="string(dc:title)"/>
      <xsl:with-param name="description" select="string(dc:description)"/>
      <xsl:with-param name="root" select="'../'"/>
      <xsl:with-param name="current" select="'entries'"/>
      <xsl:with-param name="content">
        <div class="entry-head g-{$g1}">
          <div class="wrap">
            <div class="crumbs"><a href="../entries.html">Entries</a> /
              <a href="../functions.html#{$g1}">{f:label($F, $g1)}</a></div>
            <div class="title-row">
              <h1>{dc:title}</h1>
            </div>
            <xsl:if test="dcterms:alternative"><div class="alt">{string-join(dcterms:alternative, ' · ')}</div></xsl:if>
            <div class="badges">
              <span class="badge type">{f:type-labels(.)}</span>
              <xsl:for-each select="c:classification/c:pathway">
                <a class="badge pathway-badge" href="../pathway-{@ref}.html">{f:label($P, @ref)}</a>
              </xsl:for-each>
              <span class="badge s-{@status}">{f:label($S, @status)}</span>
              <span class="badge role">{if (@xml-role = 'primary') then 'XML is the main format' else 'XML is one of several formats'}</span>
              <xsl:if test="c:record-info/c:curation/@state = 'draft'">
                <span class="badge draft" title="{c:record-info/c:curation}">Draft record</span>
              </xsl:if>
            </div>
          </div>
        </div>
        <div class="wrap entry-body">
          <div>
            <div class="prose"><p>{dc:description}</p></div>
            <xsl:if test="c:status-note">
              <div class="callout">
                <xsl:sequence select="f:icon('alert')"/>
                <div><b>{f:label($S, @status)}.</b> {c:status-note}</div>
              </div>
            </xsl:if>
            <xsl:if test="c:related or $backlinks">
              <h2 class="subhead">Related entries</h2>
              <div class="related">
                <xsl:for-each select="c:related[f:entry(@ref)]">
                  <a href="{@ref}.html"><small>{$relation-labels(string(@type))}</small><b>{f:entry(@ref)/dc:title}</b></a>
                </xsl:for-each>
                <xsl:for-each select="$backlinks">
                  <a href="{@id}.html"><small>Referenced by</small><b>{dc:title}</b></a>
                </xsl:for-each>
              </div>
            </xsl:if>
            <!-- Neighbours: entries of the same field when the entry has one (a short list),
                 otherwise entries of the same technical function. -->
            <xsl:variable name="domain" select="string(c:classification/c:domain[1]/@ref)"/>
            <xsl:variable name="siblings" select="(if ($domain) then $entries[c:classification/c:domain/@ref = $domain]
              else f:with-function(c:classification/c:function[1]/@ref))[not(@id = $e/@id)]"/>
            <xsl:if test="$siblings">
            <h2 class="subhead">Also in {if ($domain) then f:label($D, $domain) else f:label($F, c:classification/c:function[1]/@ref)}</h2>
            <div class="chips">
              <xsl:for-each select="$siblings">
                <xsl:call-template name="entry-chip">
                  <xsl:with-param name="e" select="."/><xsl:with-param name="root" select="'../'"/>
                </xsl:call-template>
              </xsl:for-each>
            </div>
            </xsl:if>
          </div>
          <aside>
            <div class="panel">
              <h3>At a glance</h3>
              <dl class="facts">
                <div><dt>Type</dt><dd>
                  <xsl:for-each select="dcterms:type">
                    <a href="{replace(@uri, '^http://purl', 'https://purl')}" title="{f:type-concept(@uri)/skos:definition}">{(f:type-concept(@uri)/skos:prefLabel, .)[1]}</a><xsl:if test="position() != last()">, </xsl:if>
                  </xsl:for-each></dd></div>
                <div><dt>Maintained by</dt><dd>{string-join(dc:publisher, ', ')}</dd></div>
                <xsl:if test="dcterms:issued"><div><dt>First published</dt><dd>{dcterms:issued}</dd></div></xsl:if>
                <xsl:if test="c:formal-standard"><div><dt>Standard</dt><dd>{string-join(c:formal-standard, ', ')}</dd></div></xsl:if>
                <xsl:if test="doap:homepage"><div><dt>Website</dt><dd><a href="{doap:homepage}">{f:host(doap:homepage)}</a></dd></div></xsl:if>
                <xsl:if test="c:specification"><div><dt>Specification</dt><dd><a href="{c:specification}">{f:host(c:specification)}</a></dd></div></xsl:if>
                <xsl:if test="doap:repository"><div><dt>Source</dt><dd><a href="{doap:repository}">{f:host(doap:repository)}</a></dd></div></xsl:if>
                <xsl:if test="c:license"><div><dt>License</dt><dd>
                  <xsl:for-each select="c:license">
                    <a href="https://spdx.org/licenses/{@spdx}.html">{@spdx}</a><xsl:if test="position() != last()">, </xsl:if>
                  </xsl:for-each></dd></div></xsl:if>
              </dl>
            </div>
            <div class="panel">
              <h3>Classification</h3>
              <div class="group-label">Function</div>
              <div class="chips">
                <xsl:for-each select="c:classification/c:function">
                  <a class="chip g-{f:group($F, @ref)}" href="../functions.html#{@ref}"><span class="dot"></span>{f:label($F, @ref)}</a>
                </xsl:for-each>
              </div>
              <xsl:if test="c:classification/c:domain">
                <div class="group-label">Field</div>
                <div class="chips">
                  <xsl:for-each select="c:classification/c:domain">
                    <a class="chip plain" href="../domains.html#{@ref}">{f:label($D, f:group($D, @ref))}<xsl:if test="f:group($D, @ref) != @ref"> › {f:label($D, @ref)}</xsl:if></a>
                  </xsl:for-each>
                </div>
              </xsl:if>
              <xsl:if test="c:classification/c:pathway">
                <div class="group-label">Pathway</div>
                <div class="chips">
                  <xsl:for-each select="c:classification/c:pathway">
                    <a class="chip pathway p-{@ref}" href="../pathway-{@ref}.html">{f:label($P, @ref)}</a>
                  </xsl:for-each>
                </div>
              </xsl:if>
              <xsl:if test="c:classification/dc:subject">
                <div class="group-label">Subjects · UNESCO Thesaurus</div>
                <div class="chips">
                  <xsl:for-each select="c:classification/dc:subject">
                    <a class="chip plain ext" href="{replace(@uri, '^http:', 'https:')}" rel="noopener">{.}</a>
                  </xsl:for-each>
                </div>
              </xsl:if>
            </div>
            <div class="panel">
              <h3>This record</h3>
              <div class="record-links" style="margin-top:14px">
                <a href="../records/{@id}.xml">View the XML record <span>.xml</span></a>
                <a href="{$repo-url}/blob/main/records/{@id}.xml">See its history on GitHub <span>git</span></a>
                <a href="{$repo-url}/issues/new?labels=correction&amp;title={encode-for-uri('Correction: ' || dc:title)}&amp;body={encode-for-uri('What should be corrected in records/' || @id || '.xml?&#10;&#10;')}">Suggest a correction <span>→</span></a>
              </div>
              <div class="record-meta">
                Created {format-date(xs:date(c:record-info/dcterms:created), '[MNn] [D], [Y]')} ·
                updated {format-date(xs:date(c:record-info/dcterms:modified), '[MNn] [D], [Y]')}<br/>
                {c:record-info/c:curation}
              </div>
            </div>
          </aside>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Exports                                                      -->
  <!-- ============================================================ -->

  <xsl:template name="export-rdf">
    <xsl:result-document href="{$out}data/catalog.rdf" format="xml">
      <rdf:RDF xmlns:dcat="http://www.w3.org/ns/dcat#" xmlns:adms="http://www.w3.org/ns/adms#"
               xmlns:dcterms="http://purl.org/dc/terms/" xmlns:foaf="http://xmlns.com/foaf/0.1/"
               xmlns:doap="http://usefulinc.com/ns/doap#" xmlns:skos="http://www.w3.org/2004/02/skos/core#">
        <dcat:Catalog rdf:about="{$base}">
          <dcterms:title xml:lang="en">{$site-title}</dcterms:title>
          <dcterms:description xml:lang="en">{$tagline}</dcterms:description>
          <dcterms:modified rdf:datatype="http://www.w3.org/2001/XMLSchema#date">{$last-modified}</dcterms:modified>
          <foaf:homepage rdf:resource="{$base}"/>
          <dcat:themeTaxonomy rdf:resource="{$base}vocab/functions"/>
          <dcat:themeTaxonomy rdf:resource="{$base}vocab/domains"/>
          <xsl:for-each select="$entries">
            <dcat:resource rdf:resource="{$base}entry/{@id}.html"/>
          </xsl:for-each>
        </dcat:Catalog>
        <xsl:for-each select="$entries">
          <xsl:element name="{if (f:type-group(.) = 'standards') then 'adms:Asset' else 'dcat:Resource'}"
                       namespace="{if (f:type-group(.) = 'standards') then 'http://www.w3.org/ns/adms#' else 'http://www.w3.org/ns/dcat#'}">
            <xsl:attribute name="rdf:about" select="$base || 'entry/' || @id || '.html'"/>
            <xsl:if test="f:type-group(.) = 'standards'"><rdf:type rdf:resource="http://www.w3.org/ns/dcat#Resource"/></xsl:if>
            <xsl:for-each select="dcterms:type"><dcterms:type rdf:resource="{@uri}"/></xsl:for-each>
            <dcterms:identifier>{@id}</dcterms:identifier>
            <dcterms:title xml:lang="en">{dc:title}</dcterms:title>
            <xsl:for-each select="dcterms:alternative"><dcterms:alternative xml:lang="en">{.}</dcterms:alternative></xsl:for-each>
            <dcterms:description xml:lang="en">{dc:description}</dcterms:description>
            <xsl:for-each select="dc:publisher">
              <dcterms:publisher><foaf:Agent><foaf:name>{.}</foaf:name></foaf:Agent></dcterms:publisher>
            </xsl:for-each>
            <xsl:for-each select="dcterms:issued">
              <dcterms:issued rdf:datatype="http://www.w3.org/2001/XMLSchema#{if (string-length(.) = 4) then 'gYear' else 'date'}">{.}</dcterms:issued>
            </xsl:for-each>
            <xsl:for-each select="c:formal-standard">
              <adms:identifier><adms:Identifier><skos:notation>{.}</skos:notation></adms:Identifier></adms:identifier>
            </xsl:for-each>
            <xsl:for-each select="doap:homepage"><dcat:landingPage rdf:resource="{.}"/></xsl:for-each>
            <xsl:for-each select="c:specification"><foaf:page rdf:resource="{.}"/></xsl:for-each>
            <xsl:for-each select="doap:repository"><doap:repository rdf:resource="{.}"/></xsl:for-each>
            <xsl:for-each select="c:license[not(contains(@spdx, ' '))]">
              <dcterms:license rdf:resource="https://spdx.org/licenses/{@spdx}"/>
            </xsl:for-each>
            <adms:status rdf:resource="{$base}vocab/status#{@status}"/>
            <xsl:for-each select="c:classification/c:function"><dcat:theme rdf:resource="{$base}vocab/functions#{@ref}"/></xsl:for-each>
            <xsl:for-each select="c:classification/c:domain"><dcat:theme rdf:resource="{$base}vocab/domains#{@ref}"/></xsl:for-each>
            <xsl:for-each select="c:classification/c:pathway"><dcat:theme rdf:resource="{$base}vocab/pathways#{@ref}"/></xsl:for-each>
            <xsl:for-each select="c:classification/dc:subject"><dcterms:subject rdf:resource="{@uri}"/></xsl:for-each>
            <xsl:for-each select="c:related">
              <xsl:choose>
                <xsl:when test="@type = 'superseded-by'"><dcterms:isReplacedBy rdf:resource="{$base}entry/{@ref}.html"/></xsl:when>
                <xsl:when test="@type = 'built-on'"><dcterms:requires rdf:resource="{$base}entry/{@ref}.html"/></xsl:when>
                <xsl:otherwise><dcterms:relation rdf:resource="{$base}entry/{@ref}.html"/></xsl:otherwise>
              </xsl:choose>
            </xsl:for-each>
            <dcterms:created rdf:datatype="http://www.w3.org/2001/XMLSchema#date">{c:record-info/dcterms:created}</dcterms:created>
            <dcterms:modified rdf:datatype="http://www.w3.org/2001/XMLSchema#date">{c:record-info/dcterms:modified}</dcterms:modified>
          </xsl:element>
        </xsl:for-each>
      </rdf:RDF>
    </xsl:result-document>
  </xsl:template>

  <xsl:template name="export-xml">
    <xsl:result-document href="{$out}data/catalog.xml" format="xml">
      <c:catalog generated="{$last-modified}" count="{count($entries)}">
        <xsl:copy-of select="$entries" copy-namespaces="no"/>
      </c:catalog>
    </xsl:result-document>
  </xsl:template>

  <xsl:template name="export-dc">
    <xsl:result-document href="{$out}data/dublin-core.xml" format="xml">
      <c:records xmlns:oai_dc="http://www.openarchives.org/OAI/2.0/oai_dc/">
        <xsl:for-each select="$entries">
          <oai_dc:dc>
            <dc:identifier>{$base}entry/{@id}.html</dc:identifier>
            <dc:title>{dc:title}</dc:title>
            <dc:description>{dc:description}</dc:description>
            <xsl:for-each select="dc:publisher"><dc:publisher>{.}</dc:publisher></xsl:for-each>
            <xsl:for-each select="dcterms:issued"><dc:date>{.}</dc:date></xsl:for-each>
            <xsl:for-each select="dcterms:type"><dc:type>{(f:type-concept(@uri)/skos:prefLabel, .)[1]}</dc:type></xsl:for-each>
            <xsl:for-each select="c:classification/c:function"><dc:subject>{f:label($F, @ref)}</dc:subject></xsl:for-each>
            <xsl:for-each select="c:classification/c:domain"><dc:subject>{f:label($D, @ref)}</dc:subject></xsl:for-each>
            <xsl:for-each select="c:classification/dc:subject"><dc:subject>{.}</dc:subject></xsl:for-each>
            <xsl:for-each select="doap:homepage"><dc:relation>{.}</dc:relation></xsl:for-each>
            <xsl:for-each select="c:license"><dc:rights>{@spdx}</dc:rights></xsl:for-each>
          </oai_dc:dc>
        </xsl:for-each>
      </c:records>
    </xsl:result-document>
  </xsl:template>

  <!-- RSS 2.0 (RSS Advisory Board specification). Dates use the RFC 822 format it requires. -->
  <xsl:function name="f:rfc822" as="xs:string">
    <xsl:param name="d" as="xs:anyAtomicType"/>
    <xsl:sequence select="format-date(xs:date(string($d)), '[FNn,3-3], [D01] [MNn,3-3] [Y0001]', 'en', (), ()) || ' 00:00:00 GMT'"/>
  </xsl:function>

  <xsl:template name="export-rss">
    <xsl:result-document href="{$out}rss.xml" format="xml">
      <rss version="2.0" xmlns:atom="http://www.w3.org/2005/Atom">
        <channel>
          <title>{$site-title}</title>
          <link>{$base}</link>
          <description>{$tagline}</description>
          <language>en</language>
          <lastBuildDate>{f:rfc822($last-modified)}</lastBuildDate>
          <atom:link href="{$base}rss.xml" rel="self" type="application/rss+xml"/>
          <xsl:for-each select="$entries">
            <xsl:sort select="c:record-info/dcterms:created" order="descending"/>
            <xsl:sort select="dc:title"/>
            <item>
              <title>{dc:title}</title>
              <link>{$base}entry/{@id}.html</link>
              <guid isPermaLink="true">{$base}entry/{@id}.html</guid>
              <pubDate>{f:rfc822(c:record-info/dcterms:created)}</pubDate>
              <description>{dc:description}</description>
              <xsl:for-each select="c:classification/c:function">
                <category domain="{$base}vocab/functions">{f:label($F, @ref)}</category>
              </xsl:for-each>
            </item>
          </xsl:for-each>
        </channel>
      </rss>
    </xsl:result-document>
  </xsl:template>

  <xsl:template name="export-atom">
    <xsl:result-document href="{$out}feed.xml" format="xml">
      <feed xmlns="http://www.w3.org/2005/Atom">
        <title>{$site-title}</title>
        <subtitle>{$tagline}</subtitle>
        <id>{$base}</id>
        <link rel="self" href="{$base}feed.xml"/>
        <link href="{$base}"/>
        <updated>{$last-modified}T00:00:00Z</updated>
        <author><name>IOXML Catalog curators</name></author>
        <xsl:for-each select="$entries">
          <xsl:sort select="c:record-info/dcterms:created" order="descending"/>
          <entry>
            <title>{dc:title}</title>
            <id>{$base}entry/{@id}.html</id>
            <link href="{$base}entry/{@id}.html"/>
            <updated>{c:record-info/dcterms:modified}T00:00:00Z</updated>
            <summary>{dc:description}</summary>
            <xsl:for-each select="c:classification/c:function">
              <category term="{@ref}" label="{f:label($F, @ref)}" scheme="{$base}vocab/functions"/>
            </xsl:for-each>
          </entry>
        </xsl:for-each>
      </feed>
    </xsl:result-document>
  </xsl:template>

</xsl:stylesheet>
