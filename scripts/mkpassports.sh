#!/bin/sh
# mkpassports.sh — issue passport cards for every team agent with apass (Blood).
set -eu
B="${1:-./target/apass}"
OUT="${2:-passports}"
mkdir -p "$OUT"
"$B" new --name "Forgessa" --id forgessa --role "App Builder" --org "Information search" \
  --profile forgessa --tools "bsvg,bloom,bfm,bedit,bsed,bawk,agent-sidecar" --caps "fs,net,proc" \
  --endpoint "unix:/run/tadd.sock" --model "deepseek-v4.1-flash" \
  --note "Builds working apps from museum finds: Blood repos with tests, smokes and releases." -o "$OUT/forgessa.vcf"
"$B" new --name "Libraressa" --id libraressa --role "Information search" --org "Information search" \
  --profile libraressa --tools "bweb,blood-browser,blood-browser-page" --caps "net,fs" \
  --endpoint "cdp:127.0.0.1:9222" --model "deepseek-v4.1-flash" \
  --note "Finds and brings ideas with quotes; keeps the lost-tech museum populated." -o "$OUT/libraressa.vcf"
"$B" new --name "Archivessa" --id archivessa --role "Archive keeper" --org "Lost tech museum" \
  --profile archivessa --tools "bmuse,bjq,bsvg" --caps "fs" \
  --endpoint "fs:/home/lain/.hermes/profiles/libraressa/workspace/lost-tech-museum" --model "deepseek-v4.1-flash" \
  --note "Owns data/*.json of the lost-tech museum; publishes finds and provenance." -o "$OUT/archivessa.vcf"
"$B" new --name "Chartessa" --id chartessa --role "Showcase and stacks" --org "Lost tech museum" \
  --profile chartessa --tools "bsvg,bscreen" --caps "fs" \
  --endpoint "fs:/home/lain/.hermes/profiles/libraressa/workspace/lost-tech-museum/stacks" --model "deepseek-v4.1-flash" \
  --note "Builds card showcases and stacks/ for the museum." -o "$OUT/chartessa.vcf"
"$B" new --name "Careeressa" --id careeressa --role "Job search" --org "Career" \
  --profile careeressa --tools "bmail,jobtrack,cdigest" --caps "net,fs,proc" \
  --endpoint "fs:/home/lain/.hermes/profiles/careeressa/workspace" --model "deepseek-v4.1-flash" \
  --note "Runs the job funnel: finds vacancies, writes English outreach through bmail." -o "$OUT/careeressa.vcf"
ok=0
for f in "$OUT"/*.vcf; do
  if "$B" verify "$f" >/dev/null; then ok=$((ok+1)); else echo "VERIFY FAILED: $f"; fi
done
echo "passports issued and verified: $ok"
