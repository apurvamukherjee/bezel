#!/bin/bash
# Which public addresses answer, and with what.
mkdir -p out
for u in https://bezel-liard.vercel.app/ https://apurvamukherjee.github.io/bezel/; do
  curl -sSL -m 20 -o page.html -w "%{http_code} %{size_download} %{url_effective}\n" "$u"
  grep -oE 'or keep scrolling|or double-tap a top corner' page.html | sort | uniq -c
  curl -sSIL -m 20 "$u" | grep -iE '^(age|x-vercel-cache|last-modified|etag|cache-control):'
  img=$(grep -oE 'property="og:image" content="[^"]*' page.html | head -1 | sed 's/.*content="//')
  echo "og:image $img $(curl -sSL -m 20 -o /dev/null -w '%{http_code} %{content_type} %{size_download}' "$img")"
  a=$(grep -oE 'src="[^"]*\.js"' page.html | head -1 | sed 's/src="//;s/"//')
  echo "script $a $(curl -sSL -m 20 -o /dev/null -w '%{http_code}' "$(echo $u | cut -d/ -f1-3)$a")"
done | tee out/report.txt
curl -sSL -m 40 -o b.dmg -w "dmg %{http_code} %{size_download}\n" https://github.com/apurvamukherjee/bezel/releases/download/v0.3.0/Bezel-0.3.0.dmg | tee -a out/report.txt
