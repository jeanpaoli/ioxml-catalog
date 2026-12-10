#!/usr/bin/env bash
# IOXML Catalog — validate every record, then generate the website into _site/.
#
#   ./build.sh            validate + build
#   ./build.sh --check    validate only
#
# Needs Java 11+ and curl. The XML tools (Saxon-HE, Jing, SchXslt2) are
# downloaded once from Maven Central into tools/.
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$(pwd)"
TOOLS="$ROOT/tools"
BUILD="$ROOT/_build"
SITE="$ROOT/_site"

# ---- tools ----------------------------------------------------------------
mkdir -p "$TOOLS"
fetch() { # fetch <maven-path> <file>
  [ -s "$TOOLS/$2" ] || { echo "  downloading $2"; curl -sfL -o "$TOOLS/$2" "https://repo1.maven.org/maven2/$1"; }
}
fetch net/sf/saxon/Saxon-HE/12.5/Saxon-HE-12.5.jar saxon.jar
fetch org/xmlresolver/xmlresolver/5.2.2/xmlresolver-5.2.2.jar xmlresolver.jar
fetch org/relaxng/jing/20241231/jing-20241231.jar jing.jar
fetch name/dmaus/schxslt/schxslt2/1.11.4/schxslt2-1.11.4.jar schxslt2.jar
fetch xerces/xercesImpl/2.12.2/xercesImpl-2.12.2.jar xerces.jar   # lets Jing read W3C XML Schema
# The StratML schema (ISO 17469-1, Part 2), for the project's plan in plan/.
[ -s "$TOOLS/stratml-part2.xsd" ] || { echo "  downloading stratml-part2.xsd"
  curl -sfL -o "$TOOLS/stratml-part2.xsd" https://stratml.us/references/PerformancePlanOrReport20160216.xsd; }
[ -s "$TOOLS/schxslt2-transpile.xsl" ] || unzip -p "$TOOLS/schxslt2.jar" content/transpile.xsl > "$TOOLS/schxslt2-transpile.xsl"

export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-}"
saxon() { java -cp "$TOOLS/saxon.jar:$TOOLS/xmlresolver.jar" net.sf.saxon.Transform "$@" 2> >(grep -v '^Picked up' >&2); }
jing() { java -cp "$TOOLS/jing.jar:$TOOLS/xerces.jar" com.thaiopensource.relaxng.util.Driver "$@" 2> >(grep -v '^Picked up' >&2); }

count=$(ls records/*.xml | wc -l | tr -d ' ')

# ---- 1. RELAX NG ------------------------------------------------------------
echo "1/3  RELAX NG: validating $count records against schema/entry.rnc"
jing -c schema/entry.rnc records/*.xml
echo "     StratML: validating the project plan (plan/ioxml-catalog.xml)"
jing "$TOOLS/stratml-part2.xsd" plan/ioxml-catalog.xml

# ---- 2. Schematron ----------------------------------------------------------
echo "2/3  Schematron: checking business rules (schema/entry.sch)"
rm -rf "$BUILD" && mkdir -p "$BUILD/svrl"
saxon -xsl:"$TOOLS/schxslt2-transpile.xsl" -s:schema/entry.sch -o:"$BUILD/entry-sch.xsl"
saxon -xsl:"$BUILD/entry-sch.xsl" -s:records -o:"$BUILD/svrl"
failures=$(grep -l "failed-assert" "$BUILD"/svrl/*.xml || true)
if [ -n "$failures" ]; then
  for f in $failures; do
    echo "  ✗ records/$(basename "$f")"
    saxon -s:"$f" -xsl:xslt/svrl-report.xsl
  done
  echo "Schematron validation failed." >&2
  exit 1
fi
echo "     all $count records pass"

[ "${1:-}" = "--check" ] && exit 0

# ---- 3. Site ----------------------------------------------------------------
echo "3/3  XSLT 3.0: generating the website"
rm -rf "$SITE" && mkdir -p "$SITE"
saxon -xsl:xslt/site.xsl -it:main src="file://$ROOT/" out="file://$SITE/" build="file://$BUILD/"
# Pages written in XForms are compiled now, with XSLTForms, so that browsers need no XSLT
# engine of their own (Chrome is removing it). xhtml.xsl then puts them in the XHTML namespace.
for f in "$BUILD"/*.xhtml; do
  saxon -s:"$f" -xsl:lib/xsltforms/xsltforms.xsl -o:"$f.html" baseuri=assets/xsltforms/ '!method=xml' '!doctype-system='
  saxon -s:"$f.html" -xsl:xslt/xhtml.xsl -o:"$SITE/$(basename "${f%.xhtml}").html"
done
jing "$TOOLS/stratml-part2.xsd" "$SITE/data/plan.xml"   # the published plan, counts filled in
cp -R assets records schema vocab "$SITE/"
mkdir -p "$SITE/assets/xsltforms"
cp lib/xsltforms/xsltforms.js lib/xsltforms/xsltforms.css lib/xsltforms/config_en*.xsl lib/xsltforms/LICENSE.md "$SITE/assets/xsltforms/"
touch "$SITE/.nojekyll"
echo "Done: $(find "$SITE" -name '*.html' | wc -l | tr -d ' ') pages in _site/  (open _site/index.html)"
