#!/bin/bash
# Which public addresses answer, and with what.
mkdir -p out
for u in https://bezel-liard.vercel.app/ https://apurvamukherjee.github.io/bezel/; do
  curl -sSL -m 20 -o page.html -w "%{http_code} %{size_download} %{url_effective}\n" "$u"
  grep -o '<title>[^<]*' page.html
  for t in 'has edges, too' 'any job' 'Slide the right edge' 'work straight away' 'work without it' 'Allow Accessibility' 'press the volume and brightness keys'; do echo "  says '$t': $(grep -c "$t" page.html)"; done
  img=$(grep -oE 'property="og:image" content="[^"]*' page.html | head -1 | sed 's/.*content="//')
  echo "og:image $img $(curl -sSL -m 20 -o /dev/null -w '%{http_code} %{content_type} %{size_download}' "$img")"
  a=$(grep -oE 'src="[^"]*\.js"' page.html | head -1 | sed 's/src="//;s/"//')
  echo "script $a $(curl -sSL -m 20 -o /dev/null -w '%{http_code}' "$(echo $u | cut -d/ -f1-3)$a")"
done | tee out/report.txt
curl -sSL -m 40 -o b.dmg -w "dmg %{http_code} %{size_download}\n" https://github.com/apurvamukherjee/bezel/releases/download/v0.4.0/Bezel-0.4.0.dmg | tee -a out/report.txt
sha256sum b.dmg | tee -a out/report.txt
