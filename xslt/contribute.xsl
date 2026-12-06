<?xml version="1.0" encoding="UTF-8"?>
<!--
  IOXML Catalog: the "Suggest an application" page, written in XForms 1.1.

  This module writes an XHTML + XForms document into _build/. build.sh then runs it
  through XSLTForms (xsltforms.xsl, with Saxon) to produce _site/contribute.html, so
  browsers never need their own XSLT engine.

  The record being written is an XForms instance shaped like a catalogue entry; a
  second instance holds the vocabularies, generated here from vocab/*.rdf. Braces in
  XForms attribute value templates are doubled ({{ }}) because this is XSLT.
-->
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:xf="http://www.w3.org/2002/xforms"
    xmlns:ev="http://www.w3.org/2001/xml-events"
    xmlns:c="urn:ioxml:catalog"
    xmlns:dc="http://purl.org/dc/elements/1.1/"
    xmlns:dcterms="http://purl.org/dc/terms/"
    xmlns:doap="http://usefulinc.com/ns/doap#"
    xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
    xmlns:skos="http://www.w3.org/2004/02/skos/core#"
    xmlns:f="urn:ioxml:xslt-functions"
    exclude-result-prefixes="#all"
    expand-text="yes">


  <!-- XPath (for XForms) that turns a ' '-separated list of ids into a test on @id -->
  <xsl:function name="f:picked" as="xs:string">
    <xsl:param name="list" as="xs:string"/>
    <xsl:sequence select="'contains(concat('' '', ' || $list || ', '' ''), concat('' '', @id, '' ''))'"/>
  </xsl:function>

  <!-- ============================================================ -->
  <!-- Model                                                        -->
  <!-- ============================================================ -->

  <xsl:template name="contribute-model">
    <xf:model id="m">

      <!-- The record being written, in schema order. Empty parts are left out of the output. -->
      <xf:instance id="rec">
        <entry xmlns="urn:ioxml:catalog" id="" status="active" xml-role="primary">
          <dc:title/>
          <dcterms:alternative/>
          <dc:description/>
          <dcterms:type uri=""/>
          <dc:publisher/>
          <dcterms:issued/>
          <formal-standard/>
          <doap:homepage/>
          <specification/>
          <doap:repository/>
          <license spdx=""/>
          <classification/>
          <status-note/>
          <record-info>
            <dcterms:created/>
            <dcterms:modified/>
            <curation state="draft">Submitted through the website; pending review by a curator.</curation>
          </record-info>
        </entry>
      </xf:instance>

      <!-- New rows for the repeats -->
      <xf:instance id="tpl">
        <tpl xmlns="">
          <dc:publisher/>
          <c:formal-standard/>
        </tpl>
      </xf:instance>

      <!-- Choices and working values that are not part of the record -->
      <xf:instance id="ui">
        <ui xmlns="" functions="" domains="">
          <nl/>
          <fsel>
            <xsl:for-each select="f:top($F)"><g id="{f:id(.)}"/></xsl:for-each>
          </fsel>
          <dsel>
            <xsl:for-each select="f:top($D)"><g id="{f:id(.)}"/></xsl:for-each>
          </dsel>
          <pathways/>
          <contributor/>
          <comment/>
          <paste/>
          <wrapped/>
          <xml/>
          <problems/>
          <tried>false</tried>
          <unknown/>
          <pastemsg/>
          <pasteok>false</pasteok>
          <today/>
        </ui>
      </xf:instance>

      <!-- Vocabularies, generated from vocab/*.rdf -->
      <xf:instance id="vocab">
        <vocab xmlns="">
          <types>
            <xsl:for-each select="f:top($TY)">
              <group label="{skos:prefLabel}">
                <xsl:for-each select="f:children($TY, f:id(.))">
                  <t uri="{resolve-uri(@rdf:about, base-uri(.))}" label="{skos:prefLabel}"/>
                </xsl:for-each>
              </group>
            </xsl:for-each>
          </types>
          <functions>
            <xsl:for-each select="f:top($F)">
              <g id="{f:id(.)}" label="{skos:prefLabel}">
                <xsl:for-each select="f:children($F, f:id(.))">
                  <i id="{f:id(.)}" label="{skos:prefLabel}"><c:function ref="{f:id(.)}"/></i>
                </xsl:for-each>
              </g>
            </xsl:for-each>
          </functions>
          <domains>
            <xsl:for-each select="f:top($D)">
              <g id="{f:id(.)}" label="{skos:prefLabel}">
                <xsl:for-each select="f:children($D, f:id(.))">
                  <i id="{f:id(.)}" label="{skos:prefLabel}"><c:domain ref="{f:id(.)}"/></i>
                </xsl:for-each>
              </g>
            </xsl:for-each>
          </domains>
          <pathways>
            <xsl:for-each select="f:top($P)">
              <i id="{f:id(.)}" label="{skos:prefLabel}"><c:pathway ref="{f:id(.)}"/></i>
            </xsl:for-each>
          </pathways>
          <statuses>
            <xsl:for-each select="f:top($S)">
              <i id="{f:id(.)}" label="{skos:prefLabel}"/>
            </xsl:for-each>
          </statuses>
          <roles>
            <i id="primary" label="Yes, XML is the main format"/>
            <i id="one-of-several" label="XML is one of several formats"/>
          </roles>
        </vocab>
      </xf:instance>

      <xf:instance id="out"><out xmlns=""/></xf:instance>
      <!-- XPath string literals cannot hold a line break here, so one is taken from serialize() -->
      <xf:instance id="nlsrc"><a xmlns=""><b/></a></xf:instance>
      <xf:bind ref="instance('ui')/nl" calculate="substring(substring-after(serialize(instance('nlsrc'), 'application/xml', 'yes'), '/&gt;'), 1, 1)"/>
      <xf:instance id="pasted"><none xmlns=""/></xf:instance>

      <!-- Rules (they mirror schema/entry.rnc and schema/entry.sch) -->
      <xf:bind ref="instance('ui')/@functions" calculate="normalize-space(string-join(../fsel/g, ' '))"/>
      <xf:bind ref="instance('ui')/@domains" calculate="normalize-space(string-join(../dsel/g, ' '))"/>
      <xf:bind ref="instance('rec')">
        <xf:bind ref="dc:title" required="true()"/>
        <xf:bind ref="dc:description" required="true()"/>
        <xf:bind ref="dcterms:type/@uri" required="true()"
                 constraint=". = instance('vocab')/types/group/t/@uri"/>
        <xf:bind ref="dc:publisher[1]" required="true()"/>
        <xf:bind ref="dcterms:issued"
                 constraint=". = '' or (translate(., '0123456789', '') = '' and string-length(.) = 4)
                             or (translate(., '0123456789', '') = '--' and string-length(.) = 10)"/>
        <xf:bind ref="doap:homepage | specification | doap:repository"
                 constraint=". = '' or starts-with(., 'https://') or starts-with(., 'http://')"/>
        <xf:bind ref="c:license/@spdx"
                 constraint=". = '' or translate(., 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.-+', '') = ''"/>
        <xf:bind ref="c:status-note" required="../@status != 'active'"/>
      </xf:bind>
      <xf:bind ref="instance('ui')/problems" calculate="concat(
          if(normalize-space(instance('rec')/dc:title) = '', concat('• the name', instance('ui')/nl), ''),
          if(normalize-space(instance('rec')/dc:description) = '', concat('• what it is for', instance('ui')/nl), ''),
          if(instance('rec')/dcterms:type/@uri = '', concat('• its type', instance('ui')/nl), ''),
          if(normalize-space(instance('rec')/dc:publisher[1]) = '', concat('• who maintains it', instance('ui')/nl), ''),
          if(../@functions = '', concat('• at least one technical function', instance('ui')/nl), ''),
          if(instance('rec')/@status != 'active' and normalize-space(instance('rec')/c:status-note) = '',
             concat('• a note on its status (it is not marked active)', instance('ui')/nl), ''),
          if(count(instance('rec')/*[self::doap:homepage or self::c:specification or self::doap:repository]
                   [. != '' and not(starts-with(., 'http'))]) > 0, concat('• web addresses that start with https://', instance('ui')/nl), ''),
          if(instance('rec')/dcterms:issued != '' and string-length(instance('rec')/dcterms:issued) != 4
             and string-length(instance('rec')/dcterms:issued) != 10, concat('• a year like 2004 for first publication', instance('ui')/nl), ''))"/>

      <!-- The text sent when pasting: wrap a fragment in <entry>, add missing namespace declarations -->
      <xf:bind ref="instance('ui')/wrapped" calculate="replace(
          if(starts-with(replace(../paste, '^[^&lt;]*(&lt;[?!][^&gt;]*&gt;[^&lt;]*)*', ''), '&lt;entry'),
             replace(../paste, '^[^&lt;]*(&lt;[?!][^&gt;]*&gt;[^&lt;]*)*', ''),
             concat('&lt;entry&gt;', ../paste, '&lt;/entry&gt;')),
          '^&lt;entry',
          concat('&lt;entry',
            if(contains(../paste, 'xmlns=&quot;urn:ioxml:catalog&quot;'), '', ' xmlns=&quot;urn:ioxml:catalog&quot;'),
            if(contains(../paste, 'xmlns:dc=&quot;'), '', ' xmlns:dc=&quot;http://purl.org/dc/elements/1.1/&quot;'),
            if(contains(../paste, 'xmlns:dcterms=&quot;'), '', ' xmlns:dcterms=&quot;http://purl.org/dc/terms/&quot;'),
            if(contains(../paste, 'xmlns:doap=&quot;'), '', ' xmlns:doap=&quot;http://usefulinc.com/ns/doap#&quot;')))"/>

      <!-- Start: today's date in the record -->
      <xf:action ev:event="xforms-ready">
        <xf:setvalue ref="instance('ui')/today" value="substring(local-date(), 1, 10)"/>
        <xf:setvalue ref="instance('rec')/c:record-info/dcterms:created" value="instance('ui')/today"/>
        <xf:setvalue ref="instance('rec')/c:record-info/dcterms:modified" value="instance('ui')/today"/>
        <xf:dispatch name="ioxml-build" targetid="m"/>
      </xf:action>

      <!-- Build the output record from the form: copy, add the classification, drop empty parts, serialize -->
      <xf:action ev:event="ioxml-build">
        <xf:insert ref="instance('out')" origin="instance('rec')"/>
        <xf:insert context="instance('out')/c:classification"
                   origin="instance('vocab')/pathways/i[{f:picked('instance(''ui'')/pathways')}]/c:pathway"/>
        <xf:insert context="instance('out')/c:classification"
                   origin="instance('vocab')/domains/g/i[{f:picked('instance(''ui'')/@domains')}]/c:domain"/>
        <xf:insert context="instance('out')/c:classification"
                   origin="instance('vocab')/functions/g/i[{f:picked('instance(''ui'')/@functions')}]/c:function"/>
        <xf:setvalue ref="instance('out')/dcterms:type"
                     value="instance('vocab')/types/group/t[@uri = instance('out')/dcterms:type/@uri]/@label"/>
        <xf:setvalue ref="instance('out')/@id"
                     value="replace(replace(lower-case(normalize-space(../dc:title)), '[^a-z0-9]+', '-'), '^-+|-+$', '')"/>
        <xf:delete ref="instance('out')//*[not(*) and normalize-space(.) = '' and not(@*[normalize-space(.) != ''])]"/>
        <xf:setvalue ref="instance('ui')/xml" value="concat('&lt;?xml version=&quot;1.0&quot; encoding=&quot;UTF-8&quot;?&gt;', instance('ui')/nl,
            replace(replace(serialize(instance('out'), 'application/xml', 'yes'),
              '^[^&lt;]*&lt;[?]xml[^&gt;]*&gt;[^&lt;]*', ''),
              ' xmlns(:c|:dc|:dcterms|:doap)?=&quot;[^&quot;]*&quot;', ''))"/>
        <xf:setvalue ref="instance('ui')/xml" value="replace(., '&lt;entry ', concat('&lt;entry xmlns=&quot;urn:ioxml:catalog&quot;', instance('ui')/nl,
            '       xmlns:dc=&quot;http://purl.org/dc/elements/1.1/&quot;', instance('ui')/nl,
            '       xmlns:dcterms=&quot;http://purl.org/dc/terms/&quot;', instance('ui')/nl,
            '       xmlns:doap=&quot;http://usefulinc.com/ns/doap#&quot;', instance('ui')/nl, '       '))"/>
      </xf:action>

      <!-- Paste: read the XML through a data: address, then fill the form with it -->
      <xf:submission id="read-xml" method="get" serialization="none" replace="instance" instance="pasted">
        <xf:resource value="concat('data://application/xml,', encode-for-uri(instance('ui')/wrapped))"/>
        <xf:action ev:event="xforms-submit-done">
          <xf:setvalue ref="instance('rec')/@id" value="instance('pasted')/@id"/>
          <xf:setvalue ref="instance('rec')/@status" value="if(instance('pasted')/@status = instance('vocab')/statuses/i/@id, instance('pasted')/@status, 'active')"/>
          <xf:setvalue ref="instance('rec')/@xml-role" value="if(instance('pasted')/@xml-role = 'one-of-several', 'one-of-several', 'primary')"/>
          <xsl:for-each select="'dc:title', 'dcterms:alternative', 'dc:description', 'dcterms:issued',
                                'doap:homepage', 'c:specification', 'doap:repository', 'c:status-note'">
            <xf:setvalue ref="instance('rec')/{.}" value="normalize-space(instance('pasted')/{.}[1])"/>
          </xsl:for-each>
          <xf:setvalue ref="instance('rec')/dcterms:type/@uri" value="instance('pasted')/dcterms:type[1]/@uri"/>
          <xf:setvalue ref="instance('rec')/c:license/@spdx" value="instance('pasted')/c:license[1]/@spdx"/>
          <!-- repeated elements. Each insert is guarded: XSLTForms copies the target node when origin is empty. -->
          <xf:delete ref="instance('rec')/dc:publisher"/>
          <xf:insert if="instance('pasted')/dc:publisher" ref="instance('rec')/dcterms:type" position="after" origin="instance('pasted')/dc:publisher"/>
          <xf:insert if="not(instance('rec')/dc:publisher)" ref="instance('rec')/dcterms:type" position="after"
                     origin="instance('tpl')/dc:publisher"/>
          <xf:delete ref="instance('rec')/c:formal-standard"/>
          <xf:insert if="instance('pasted')/c:formal-standard" ref="instance('rec')/dcterms:issued" position="after" origin="instance('pasted')/c:formal-standard"/>
          <xf:insert if="not(instance('rec')/c:formal-standard)" ref="instance('rec')/dcterms:issued" position="after"
                     origin="instance('tpl')/c:formal-standard"/>
          <!-- kept as pasted: UNESCO subjects and links to other entries -->
          <xf:delete ref="instance('rec')/c:classification/*"/>
          <xf:insert if="instance('pasted')/c:classification/dc:subject" context="instance('rec')/c:classification" origin="instance('pasted')/c:classification/dc:subject"/>
          <xf:delete ref="instance('rec')/c:related"/>
          <xf:insert if="instance('pasted')/c:related" ref="instance('rec')/c:status-note" position="after" origin="instance('pasted')/c:related"/>
          <!-- dates and curation -->
          <xf:setvalue ref="instance('rec')/c:record-info/dcterms:created"
                       value="if(instance('pasted')/c:record-info/dcterms:created != '', instance('pasted')/c:record-info/dcterms:created, instance('ui')/today)"/>
          <xf:setvalue ref="instance('rec')/c:record-info/dcterms:modified" value="instance('ui')/today"/>
          <!-- classification choices -->
          <xsl:for-each select="f:top($F)">
            <xf:setvalue ref="instance('ui')/fsel/g[@id = '{f:id(.)}']"
                         value="string-join(instance('pasted')/c:classification/c:function/@ref[. = instance('vocab')/functions/g[@id = '{f:id(.)}']/i/@id], ' ')"/>
          </xsl:for-each>
          <xsl:for-each select="f:top($D)">
            <xf:setvalue ref="instance('ui')/dsel/g[@id = '{f:id(.)}']"
                         value="string-join(instance('pasted')/c:classification/c:domain/@ref[. = instance('vocab')/domains/g[@id = '{f:id(.)}']/i/@id], ' ')"/>
          </xsl:for-each>
          <xf:setvalue ref="instance('ui')/pathways"
                       value="string-join(instance('pasted')/c:classification/c:pathway/@ref[. = instance('vocab')/pathways/i/@id], ' ')"/>
          <xf:setvalue ref="instance('ui')/unknown" value="normalize-space(concat(
              string-join(instance('pasted')/c:classification/c:function/@ref[not(. = instance('vocab')/functions/g/i/@id)], ' '), ' ',
              string-join(instance('pasted')/c:classification/c:domain/@ref[not(. = instance('vocab')/domains/g/i/@id)], ' '), ' ',
              string-join(instance('pasted')/c:classification/c:pathway/@ref[not(. = instance('vocab')/pathways/i/@id)], ' ')))"/>
          <xf:setvalue ref="instance('ui')/pasteok">true</xf:setvalue>
          <xf:setvalue ref="instance('ui')/pastemsg" value="if(local-name(instance('pasted')) = 'entry' and namespace-uri(instance('pasted')) = 'urn:ioxml:catalog',
              'Your XML was read and the form below now holds it. Check the fields, then submit.',
              'This XML was read, but it is not a catalogue entry: its root should be &lt;entry&gt;.')"/>
          <xf:dispatch name="ioxml-build" targetid="m"/>
          <xf:toggle case="case-form"/>
        </xf:action>
        <xf:action ev:event="xforms-submit-error">
          <xf:setvalue ref="instance('ui')/pasteok">false</xf:setvalue>
          <xf:setvalue ref="instance('ui')/pastemsg">This is not well-formed XML yet. Check that every tag is closed and that attribute values are in quotes.</xf:setvalue>
        </xf:action>
      </xf:submission>
    </xf:model>
  </xsl:template>

  <!-- ============================================================ -->
  <!-- Page                                                         -->
  <!-- ============================================================ -->

  <xsl:template name="contribute-page">
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'contribute.html'"/>
      <xsl:with-param name="xforms" select="true()"/>
      <xsl:with-param name="title" select="'Suggest an application'"/>
      <xsl:with-param name="current" select="'contribute'"/>
      <xsl:with-param name="head"><xsl:call-template name="contribute-model"/></xsl:with-param>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">Contribute</div>
            <h1>Suggest an application</h1>
            <p class="lede">Tell us about an XML application that belongs in the catalogue: a standard
              or vocabulary, a language, a piece of software, a library or a project. No XML
              knowledge needed: as you type, the form writes a catalogue record for you. Already
              speak XML? Choose <b>Paste XML</b> and paste a record directly.</p>
          </div>
        </div>
        <div class="wrap contrib">
          <div class="form-card" id="suggest">
            <xf:group ref="instance('ui')/self::*[pastemsg != '' and pasteok = 'true']" class="paste-msg ok">
              <xf:output ref="pastemsg"/>
            </xf:group>
            <xf:group ref="instance('ui')/self::*[pastemsg != '' and pasteok = 'false']" class="paste-msg bad">
              <xf:output ref="pastemsg"/>
            </xf:group>
            <xf:switch>
              <xf:case id="case-form" selected="true">
                <div class="mode-tabs">
                  <span class="tab on">Fill in the form</span>
                  <xf:trigger appearance="minimal" class="tab"><xf:label>Paste XML</xf:label>
                    <xf:toggle ev:event="DOMActivate" case="case-xml"/></xf:trigger>
                </div>
                <xf:group ref="instance('rec')">
                  <xf:action ev:event="xforms-value-changed"><xf:dispatch name="ioxml-build" targetid="m"/></xf:action>
                  <xsl:call-template name="form-fields"/>
                </xf:group>
              </xf:case>
              <xf:case id="case-xml">
                <div class="mode-tabs">
                  <xf:trigger appearance="minimal" class="tab"><xf:label>Fill in the form</xf:label>
                    <xf:toggle ev:event="DOMActivate" case="case-form"/></xf:trigger>
                  <span class="tab on">Paste XML</span>
                </div>
                <fieldset>
                  <legend>Paste a record</legend>
                  <p class="legend-note">Paste a complete <code>&lt;entry&gt;</code> record, or just some of its
                    elements: the wrapper and the namespace declarations are added for you. The form is
                    then filled in from your XML, and what it has no field for (UNESCO subjects, links to
                    related entries) is kept. See any <a href="records/tei.xml">existing record</a> or the
                    <a href="schema/entry.rnc">schema</a> for the format.</p>
                  <xf:textarea ref="instance('ui')/paste" class="f xml-input" incremental="true">
                    <xf:label>Your XML</xf:label>
                    <xf:hint>For example: &lt;dc:title&gt;TBX&lt;/dc:title&gt; &lt;dc:publisher&gt;ISO/TC 37&lt;/dc:publisher&gt;</xf:hint>
                  </xf:textarea>
                  <div class="form-actions tight">
                    <xf:trigger class="button accent"><xf:label>Read it into the form</xf:label>
                      <xf:send ev:event="DOMActivate" submission="read-xml"/></xf:trigger>
                  </div>
                </fieldset>
              </xf:case>
            </xf:switch>

            <fieldset>
              <legend>About you</legend>
              <p class="legend-note">Optional, and public: it appears in the review queue.</p>
              <div class="two">
                <xf:input ref="instance('ui')/contributor" class="f"><xf:label>Your name or affiliation</xf:label></xf:input>
                <xf:input ref="instance('ui')/comment" class="f"><xf:label>Note to the curators</xf:label></xf:input>
              </div>
            </fieldset>

            <xf:group ref="instance('ui')/self::*[tried = 'true' and problems != '']" class="problems">
              <p>Before you submit, please add:</p>
              <xf:output ref="problems" class="list"/>
            </xf:group>
            <xf:group ref="instance('ui')/self::*[unknown != '']" class="problems soft">
              <p>These ids from your XML are not in the catalogue vocabularies and were left out:</p>
              <xf:output ref="unknown" class="list"/>
            </xf:group>

            <div class="form-actions">
              <xf:trigger class="button accent">
                <xf:label>Submit for review →</xf:label>
                <xf:action ev:event="DOMActivate">
                  <xf:dispatch name="ioxml-build" targetid="m"/>
                  <xf:setvalue ref="instance('ui')/tried">true</xf:setvalue>
                  <xf:load if="instance('ui')/problems = ''" show="new">
                    <xf:resource value="concat('{$repo-url}/issues/new?labels=catalog-entry&amp;title=',
                      encode-for-uri(concat('New entry: ', normalize-space(instance('rec')/dc:title))),
                      '&amp;body=', encode-for-uri(concat(
                        'Suggested through the IOXML Catalog website.', instance('ui')/nl, instance('ui')/nl,
                        if(normalize-space(instance('ui')/contributor) != '', concat('**Contributor:** ', instance('ui')/contributor, instance('ui')/nl), ''),
                        if(normalize-space(instance('ui')/comment) != '', concat('**Note:** ', instance('ui')/comment, instance('ui')/nl), ''),
                        instance('ui')/nl, '```xml', instance('ui')/nl, instance('ui')/xml, instance('ui')/nl, '```', instance('ui')/nl)))"/>
                  </xf:load>
                </xf:action>
              </xf:trigger>
              <a class="button secondary" download="record.xml"
                 href="data:application/xml;charset=utf-8,{{encode-for-uri(instance('ui')/xml)}}">Download XML</a>
            </div>
          </div>
          <aside class="preview">
            <div class="how">
              <h3>What happens next</h3>
              <ol>
                <li><span><b>You submit</b> the form. Your answers become a catalogue record, shown below.</span></li>
                <li><span><b>A curator reviews it</b>, checks the facts and refines the classification.</span></li>
                <li><span><b>It is published.</b> The record joins the catalogue and the site is rebuilt.</span></li>
              </ol>
              <div class="note">For now, submissions go to the curators' queue on GitHub, which asks
                you to sign in. A version that needs no account is planned.</div>
            </div>
            <div class="code-card">
              <div class="bar"><div class="dots"><i></i><i></i><i></i></div><span>your-record.xml</span></div>
              <pre id="xml-preview" aria-label="Catalogue record preview"><xf:output ref="instance('ui')/xml"/></pre>
            </div>
            <p class="xforms-note">This form is written in <b>XForms 1.1</b> and runs in your browser with
              <a href="https://www.agencexml.com/xsltforms">XSLTForms</a>.</p>
          </aside>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <!-- The form fields, inside a group bound to the record -->
  <xsl:template name="form-fields">
    <fieldset>
      <legend>The application</legend>
      <div class="two">
        <xf:input ref="dc:title" class="f" incremental="true"><xf:label>Name</xf:label>
          <xf:hint appearance="minimal">e.g. MusicXML, Saxon</xf:hint><xf:alert>Please give a name.</xf:alert></xf:input>
        <xf:input ref="dcterms:alternative" class="f" incremental="true"><xf:label>Full name</xf:label>
          <xf:hint appearance="minimal">e.g. Music Extensible Markup Language</xf:hint></xf:input>
      </div>
      <xf:textarea ref="dc:description" class="f" incremental="true"><xf:label>What is it for?</xf:label>
        <xf:hint>Two or three sentences: what it describes, who uses it, why it matters.</xf:hint>
        <xf:alert>Please describe it in a few sentences.</xf:alert></xf:textarea>
      <xf:select1 ref="dcterms:type/@uri" class="f"><xf:label>Type</xf:label>
        <xf:item><xf:label>Choose a type…</xf:label><xf:value></xf:value></xf:item>
        <xsl:for-each select="f:top($TY)">
          <xf:choices><xf:label>{skos:prefLabel}</xf:label>
            <xf:itemset ref="instance('vocab')/types/group[{position()}]/t">
              <xf:label ref="@label"/><xf:value ref="@uri"/>
            </xf:itemset>
          </xf:choices>
        </xsl:for-each>
        <xf:hint>Most XML vocabularies are a Schema; programs are Software.</xf:hint>
        <xf:alert>Please choose a type.</xf:alert>
      </xf:select1>
      <div class="two">
        <div class="f repeat-field">
          <span class="label">Maintained by</span>
          <xf:repeat ref="dc:publisher" id="rep-publisher">
            <div class="row">
              <xf:input ref="." incremental="true"><xf:label class="sr-only">Maintainer</xf:label>
                <xf:alert>Who maintains it?</xf:alert></xf:input>
              <xf:trigger appearance="minimal" class="remove" ref=".[count(../dc:publisher) &gt; 1]">
                <xf:label>✕</xf:label><xf:hint>Remove</xf:hint>
                <xf:action ev:event="DOMActivate"><xf:delete ref="."/><xf:dispatch name="ioxml-build" targetid="m"/></xf:action>
              </xf:trigger>
            </div>
          </xf:repeat>
          <xf:trigger appearance="minimal" class="add"><xf:label>+ Add another maintainer</xf:label>
            <xf:action ev:event="DOMActivate">
              <xf:insert ref="dc:publisher" at="last()" position="after" origin="instance('tpl')/dc:publisher"/>
            </xf:action></xf:trigger>
        </div>
        <div class="f repeat-field">
          <span class="label">Formal standard</span>
          <xf:repeat ref="c:formal-standard" id="rep-standard">
            <div class="row">
              <xf:input ref="." incremental="true"><xf:label class="sr-only">Standard</xf:label>
                <xf:hint appearance="minimal">e.g. ISO 17469-1</xf:hint></xf:input>
              <xf:trigger appearance="minimal" class="remove" ref=".[count(../c:formal-standard) &gt; 1]">
                <xf:label>✕</xf:label><xf:hint>Remove</xf:hint>
                <xf:action ev:event="DOMActivate"><xf:delete ref="."/><xf:dispatch name="ioxml-build" targetid="m"/></xf:action>
              </xf:trigger>
            </div>
          </xf:repeat>
          <xf:trigger appearance="minimal" class="add"><xf:label>+ Add another standard</xf:label>
            <xf:action ev:event="DOMActivate">
              <xf:insert ref="c:formal-standard" at="last()" position="after" origin="instance('tpl')/c:formal-standard"/>
            </xf:action></xf:trigger>
        </div>
      </div>
      <div class="two">
        <xf:input ref="dcterms:issued" class="f" incremental="true"><xf:label>First published</xf:label>
          <xf:hint appearance="minimal">Year, e.g. 2004</xf:hint><xf:alert>A year like 2004, or a date like 2004-06-30.</xf:alert></xf:input>
        <xf:input ref="c:license/@spdx" class="f" incremental="true"><xf:label>License</xf:label>
          <xf:hint>SPDX id, e.g. CC-BY-4.0</xf:hint>
          <xf:alert>An SPDX id has only letters, digits, dots, dashes and +.</xf:alert></xf:input>
      </div>
    </fieldset>
    <fieldset>
      <legend>Where to find it</legend>
      <xf:input ref="doap:homepage" class="f" incremental="true"><xf:label>Website</xf:label>
        <xf:hint appearance="minimal">https://</xf:hint><xf:alert>Start with https://</xf:alert></xf:input>
      <div class="two">
        <xf:input ref="c:specification" class="f" incremental="true"><xf:label>Specification</xf:label>
          <xf:hint appearance="minimal">https://</xf:hint><xf:alert>Start with https://</xf:alert></xf:input>
        <xf:input ref="doap:repository" class="f" incremental="true"><xf:label>Source repository</xf:label>
          <xf:hint appearance="minimal">https://</xf:hint><xf:alert>Start with https://</xf:alert></xf:input>
      </div>
    </fieldset>
    <fieldset>
      <legend>What does it do? <span class="req">*</span></legend>
      <p class="legend-note">Choose one or more technical functions.</p>
      <div class="checks">
        <xsl:for-each select="f:top($F)">
          <div class="check-group g-{f:id(.)}">
            <b><span class="dot"></span>{skos:prefLabel}</b>
            <xf:select ref="instance('ui')/fsel/g[@id = '{f:id(.)}']" appearance="full">
              <xf:label class="sr-only">{skos:prefLabel}</xf:label>
              <xf:itemset ref="instance('vocab')/functions/g[@id = '{f:id(.)}']/i">
                <xf:label ref="@label"/><xf:value ref="@id"/>
              </xf:itemset>
            </xf:select>
          </div>
        </xsl:for-each>
      </div>
    </fieldset>
    <fieldset>
      <legend>Where is it used?</legend>
      <p class="legend-note">Optional. Open a field to choose areas.</p>
      <div class="checks">
        <xsl:for-each select="f:top($D)">
          <details class="check-group" style="--c:{$domain-colors(f:id(.))[1]}">
            <summary>{skos:prefLabel}</summary>
            <xf:select ref="instance('ui')/dsel/g[@id = '{f:id(.)}']" appearance="full">
              <xf:label class="sr-only">{skos:prefLabel}</xf:label>
              <xf:itemset ref="instance('vocab')/domains/g[@id = '{f:id(.)}']/i">
                <xf:label ref="@label"/><xf:value ref="@id"/>
              </xf:itemset>
            </xf:select>
          </details>
        </xsl:for-each>
      </div>
    </fieldset>
    <fieldset>
      <legend>Pathways</legend>
      <p class="legend-note">Optional. Routes into the catalogue that cut across fields.</p>
      <div class="checks">
        <div class="check-group" style="--c:#7c3aed">
          <xf:select ref="instance('ui')/pathways" appearance="full">
            <xf:label class="sr-only">Pathways</xf:label>
            <xf:itemset ref="instance('vocab')/pathways/i"><xf:label ref="@label"/><xf:value ref="@id"/></xf:itemset>
          </xf:select>
        </div>
      </div>
    </fieldset>
    <fieldset>
      <legend>Its situation today</legend>
      <xf:select1 ref="@status" appearance="full" class="f seg"><xf:label>Status</xf:label>
        <xf:itemset ref="instance('vocab')/statuses/i"><xf:label ref="@label"/><xf:value ref="@id"/></xf:itemset>
      </xf:select1>
      <xf:input ref="c:status-note" class="f" incremental="true"><xf:label>Anything we should know about its status?</xf:label>
        <xf:hint appearance="minimal">e.g. Replaced by … ; the website went offline in …</xf:hint>
        <xf:alert>Please say why it is not active, and what replaced it if anything.</xf:alert></xf:input>
      <xf:select1 ref="@xml-role" appearance="full" class="f seg"><xf:label>Is XML its main format?</xf:label>
        <xf:itemset ref="instance('vocab')/roles/i"><xf:label ref="@label"/><xf:value ref="@id"/></xf:itemset>
      </xf:select1>
    </fieldset>
  </xsl:template>

</xsl:stylesheet>
