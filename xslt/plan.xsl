<?xml version="1.0" encoding="UTF-8"?>
<!--
  IOXML Catalog — the project's goals and workplan, from plan/ioxml-catalog.xml (StratML, ISO 17469-1).

  export-plan  writes data/plan.xml: the plan with its counts filled in from the records
  plan-page    writes plan.html
  Included by site.xsl.
-->
<xsl:stylesheet version="3.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:s="urn:ISO:std:iso:17469:tech:xsd:PerformancePlanOrReport"
    xmlns:c="urn:ioxml:catalog"
    xmlns:f="urn:ioxml:xslt-functions"
    xmlns:map="http://www.w3.org/2005/xpath-functions/map"
    exclude-result-prefixes="#all"
    expand-text="yes">

  <xsl:variable name="plan-source" select="doc($src || 'plan/ioxml-catalog.xml')"/>

  <!-- Indicators measured from the records, by their Identifier. -->
  <xsl:variable name="plan-counts" as="map(xs:string, xs:integer)" select="map {
      'entries-count': count($entries),
      'reviewed-count': count($entries[c:record-info/c:curation/@state = 'reviewed']),
      'flagged-count': count($entries[@status != 'active']) }"/>

  <!-- The published plan: the source, with counts and dates filled in. -->
  <xsl:variable name="plan" as="document-node()">
    <xsl:document><xsl:apply-templates select="$plan-source/node()" mode="plan-fill"/></xsl:document>
  </xsl:variable>

  <xsl:mode name="plan-fill" on-no-match="shallow-copy"/>
  <xsl:template match="comment()" mode="plan-fill"/>
  <xsl:template match="s:PerformanceIndicator[map:contains($plan-counts, string(s:Identifier))]//s:ActualResult"
                mode="plan-fill">
    <xsl:copy>
      <xsl:element name="EndDate" namespace="{namespace-uri()}">{current-date() => format-date('[Y0001]-[M01]-[D01]')}</xsl:element>
      <xsl:element name="NumberOfUnits" namespace="{namespace-uri()}">{$plan-counts(string(ancestor::s:PerformanceIndicator/s:Identifier))}</xsl:element>
      <xsl:copy-of select="s:Descriptor, s:Description"/>
    </xsl:copy>
  </xsl:template>
  <xsl:template match="s:AdministrativeInformation/s:PublicationDate" mode="plan-fill">
    <xsl:copy>{current-date() => format-date('[Y0001]-[M01]-[D01]')}</xsl:copy>
  </xsl:template>
  <xsl:template match="s:AdministrativeInformation/s:Source" mode="plan-fill">
    <xsl:copy>{$base}data/plan.xml</xsl:copy>
  </xsl:template>

  <xsl:template name="export-plan">
    <xsl:result-document href="{$out}data/plan.xml" format="xml">
      <xsl:comment> {$site-title}: goals, workplan and progress, in StratML (ISO 17469-1), Part 2. Generated {current-date() => format-date('[Y0001]-[M01]-[D01]')} from plan/ioxml-catalog.xml. </xsl:comment>
      <xsl:sequence select="$plan"/>
    </xsl:result-document>
  </xsl:template>

  <!-- Status of an objective, and of a goal from its objectives. -->
  <xsl:function name="f:objective-status" as="xs:string">
    <xsl:param name="o" as="element(s:Objective)"/>
    <xsl:sequence select="string(($o//s:ActualResult/s:Descriptor[s:DescriptorName = 'Status']/s:DescriptorValue)[1])"/>
  </xsl:function>
  <xsl:function name="f:goal-status" as="xs:string">
    <xsl:param name="g" as="element(s:Goal)"/>
    <xsl:variable name="all" select="$g/s:Objective ! f:objective-status(.)"/>
    <xsl:sequence select="if (every $x in $all satisfies $x = 'Done') then 'Done'
                          else if ($all = ('Done', 'In progress')) then 'In progress'
                          else 'Planned'"/>
  </xsl:function>
  <xsl:function name="f:status-badge" as="element()">
    <xsl:param name="status" as="xs:string"/>
    <span class="badge p-{lower-case(replace($status, ' ', '-'))}">{$status}</span>
  </xsl:function>

  <!-- The workplan steps, as shown on the About page and the plan page. -->
  <xsl:template name="plan-steps">
    <xsl:param name="objectives" as="xs:boolean" select="false()"/>
    <div class="steps">
      <xsl:for-each select="$plan//s:Goal">
        <xsl:variable name="status" select="f:goal-status(.)"/>
        <div class="step{if (. is ($plan//s:Goal[f:goal-status(.) != 'Done'])[1]) then ' now' else ''}" id="{s:Identifier}">
          <span class="num">{s:SequenceIndicator}</span>
          <div>
            <h3>{s:Name} <xsl:sequence select="f:status-badge($status)"/></h3>
            <p>{s:Description}</p>
            <xsl:if test="$objectives">
              <xsl:for-each select="s:OtherInformation"><p>{.}</p></xsl:for-each>
              <ol class="objectives">
                <xsl:for-each select="s:Objective">
                  <li id="{s:Identifier}">
                    <span class="seq">{s:SequenceIndicator}</span>
                    <div>
                      <h4>{s:Name} <xsl:sequence select="f:status-badge(f:objective-status(.))"/></h4>
                      <p>{s:Description}</p>
                      <xsl:for-each select=".//s:ActualResult/s:Description"><p class="result">{.}</p></xsl:for-each>
                      <xsl:for-each select="s:PerformanceIndicator[@PerformanceIndicatorType = 'Quantitative']">
                        <p class="measure"><b>{.//s:ActualResult/s:NumberOfUnits}</b> {lower-case(s:MeasurementDimension)}</p>
                      </xsl:for-each>
                    </div>
                  </li>
                </xsl:for-each>
              </ol>
            </xsl:if>
          </div>
        </div>
      </xsl:for-each>
    </div>
  </xsl:template>

  <xsl:template name="plan-page">
    <xsl:variable name="core" select="$plan/s:PerformancePlanOrReport/s:StrategicPlanCore"/>
    <xsl:call-template name="page">
      <xsl:with-param name="file" select="'plan.html'"/>
      <xsl:with-param name="title" select="'Goals and workplan'"/>
      <xsl:with-param name="description" select="string($core/s:Vision/s:Description)"/>
      <xsl:with-param name="current" select="'about'"/>
      <xsl:with-param name="content">
        <div class="page-head">
          <div class="wrap">
            <div class="eyebrow">About the project</div>
            <h1>Goals and workplan</h1>
            <p class="lede">{$core/s:Vision/s:Description}</p>
          </div>
        </div>
        <div class="wrap about">
          <nav aria-label="On this page">
            <a href="#mission">Mission</a>
            <a href="#workplan">Workplan and progress</a>
            <a href="#values">Values</a>
            <a href="#stakeholders">Stakeholders</a>
            <a href="#stratml">This plan in StratML</a>
          </nav>
          <div>
            <section id="mission">
              <h2>Mission</h2>
              <div class="prose"><p>{$core/s:Mission/s:Description}</p></div>
            </section>
            <section id="workplan">
              <h2>Workplan and progress</h2>
              <xsl:call-template name="plan-steps">
                <xsl:with-param name="objectives" select="true()"/>
              </xsl:call-template>
            </section>
            <section id="values">
              <h2>Values</h2>
              <div class="cards">
                <xsl:for-each select="$core/s:Value">
                  <div class="card"><div class="top"><h3>{s:Name}</h3></div><p class="desc">{s:Description}</p></div>
                </xsl:for-each>
              </div>
            </section>
            <section id="stakeholders">
              <h2>Stakeholders</h2>
              <table class="std-table">
                <thead><tr><th>Who</th><th>Role</th></tr></thead>
                <tbody>
                  <xsl:for-each select="$core/s:Organization/s:Stakeholder">
                    <tr><td>{s:Name}</td><td>{s:Description}</td></tr>
                  </xsl:for-each>
                </tbody>
              </table>
            </section>
            <section id="stratml">
              <h2>This plan in StratML</h2>
              <div class="prose">
                <p>This page is generated from a plan written in
                  <a href="entry/stratml.html">StratML</a> (ISO 17469-1), the standard XML vocabulary
                  for strategic and performance plans. The build validates it against the StratML
                  schema and fills in the counts from the records, so the progress shown here is
                  always current.</p>
              </div>
              <div class="data-links" style="margin-top:20px">
                <a href="data/plan.xml"><b>Goals and workplan</b><span>StratML, Part 2</span><br/><code>data/plan.xml</code></a>
              </div>
            </section>
          </div>
        </div>
      </xsl:with-param>
    </xsl:call-template>
  </xsl:template>

</xsl:stylesheet>
