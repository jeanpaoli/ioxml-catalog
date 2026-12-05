<?xml version="1.0" encoding="UTF-8"?>
<!-- IOXML Catalog — business rules that RELAX NG cannot express.
     Run with any XSLT 3 Schematron implementation (the build uses SchXslt2). -->
<schema xmlns="http://purl.oclc.org/dsdl/schematron" queryBinding="xslt3">
  <title>IOXML Catalog record rules</title>
  <ns prefix="c" uri="urn:ioxml:catalog"/>
  <ns prefix="xs" uri="http://www.w3.org/2001/XMLSchema"/>
  <ns prefix="dcterms" uri="http://purl.org/dc/terms/"/>
  <ns prefix="rdf" uri="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/>
  <ns prefix="skos" uri="http://www.w3.org/2004/02/skos/core#"/>

  <let name="vocab" value="resolve-uri('../vocab/', base-uri(/))"/>
  <let name="functions" value="doc($vocab || 'functions.rdf')//skos:Concept[skos:broader]/substring-after(@rdf:about, '#')"/>
  <let name="types" value="doc($vocab || 'types.rdf')//skos:Concept[skos:broader]/resolve-uri(@rdf:about, base-uri(.))"/>
  <let name="pathways" value="doc($vocab || 'pathways.rdf')//skos:Concept/substring-after(@rdf:about, '#')"/>
  <let name="domains" value="doc($vocab || 'domains.rdf')//skos:Concept/substring-after(@rdf:about, '#')"/>

  <pattern id="identity">
    <rule context="c:entry">
      <let name="file" value="replace(tokenize(base-uri(.), '/')[last()], '\.xml$', '')"/>
      <assert test="@id = $file">The id "<value-of select="@id"/>" must match the file name "<value-of select="$file"/>.xml".</assert>
    </rule>
  </pattern>

  <pattern id="vocabularies">
    <rule context="c:function">
      <assert test="@ref = $functions">Unknown function "<value-of select="@ref"/>": it must be a concept in vocab/functions.rdf.</assert>
    </rule>
    <rule context="c:domain">
      <assert test="@ref = $domains">Unknown domain "<value-of select="@ref"/>": it must be a concept in vocab/domains.rdf.</assert>
    </rule>
    <rule context="dcterms:type">
      <assert test="@uri = $types">Unknown type "<value-of select="@uri"/>": it must be a concept in vocab/types.rdf (an ADMS asset type, a DCMI Type, or the catalogue's Language).</assert>
    </rule>
    <rule context="c:pathway">
      <assert test="@ref = $pathways">Unknown pathway "<value-of select="@ref"/>": it must be a concept in vocab/pathways.rdf.</assert>
    </rule>
    <rule context="c:license">
      <assert test="matches(@spdx, '^[A-Za-z0-9.+\-]+( (OR|AND|WITH) [A-Za-z0-9.+\-]+)*$')">"<value-of select="@spdx"/>" is not a valid SPDX license expression.</assert>
    </rule>
  </pattern>

  <pattern id="links">
    <rule context="c:related">
      <assert test="doc-available(resolve-uri(@ref || '.xml', base-uri(.)))">Related entry "<value-of select="@ref"/>" does not exist in records/.</assert>
      <assert test="@ref != ancestor::c:entry/@id">An entry cannot be related to itself.</assert>
    </rule>
  </pattern>

  <pattern id="stewardship">
    <rule context="c:entry[@status = ('dormant', 'at-risk', 'superseded')]">
      <assert test="normalize-space(c:status-note)">An entry marked "<value-of select="@status"/>" needs a status-note explaining why.</assert>
    </rule>
  </pattern>

  <!-- Separate pattern: in Schematron only the first matching rule of a pattern fires. -->
  <pattern id="succession">
    <rule context="c:entry[@status = 'superseded']">
      <assert test="c:related[@type = 'superseded-by'] or contains(c:status-note, 'replaced')">A superseded entry should say what replaced it.</assert>
    </rule>
  </pattern>

  <pattern id="dates">
    <rule context="c:record-info">
      <assert test="xs:date(dcterms:modified) ge xs:date(dcterms:created)">The modified date cannot be earlier than the created date.</assert>
    </rule>
  </pattern>
</schema>
