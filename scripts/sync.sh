#!/usr/bin/env bash
# Änderungen vom Server ins Repository hochladen und neue Änderungen holen.
#   sudo ./scripts/sync.sh "Was ich geändert habe"     -> zeigt die Änderungen, fragt nach, committet, holt, pusht
#   sudo ./scripts/sync.sh --nur-holen                  -> nur neue Änderungen holen (git pull)
# Danach gehört server-data wieder dem Benutzer fivem (sonst kann der Server nicht schreiben).
source "$(dirname "$0")/lib.sh"
cd "$REPO_DIR"
export GIT_PAGER=cat PAGER=cat # nie in einer Blätter-Ansicht (less) hängen bleiben

rechte() { id fivem >/dev/null 2>&1 && chown -R fivem:fivem "$SERVER_DATA" 2>/dev/null || true; }

zweig="$(git branch --show-current)"
[[ -n "$zweig" ]] || die "Kein Branch ausgecheckt (detached HEAD)."
info "Branch: $zweig"

# Neue/geänderte Resources seit dem Holen anzeigen (neue starten erst nach "refresh" + "ensure" oder Serverneustart)
hinweise() {
  local vorher="$1" neu geaendert
  [[ "$vorher" == "$(git rev-parse HEAD)" ]] && return
  neu="$(git diff --name-only --diff-filter=A "$vorher" HEAD -- 'server-data/resources/*/fxmanifest.lua' 'server-data/resources/*/*/fxmanifest.lua' | xargs -r -n1 dirname | xargs -r -n1 basename | sort -u)"
  geaendert="$(git diff --name-only "$vorher" HEAD -- server-data/resources | awk -F/ '{ print ($3 ~ /^\[/ ? $4 : $3) }' | grep -v '\.' | sort -u)"
  if [[ -n "$neu" ]]; then
    warn "Neue Resources – in der Server-Konsole (txAdmin) eingeben, sonst laufen sie erst nach einem Serverneustart:"
    echo "  refresh"; sed 's/^/  ensure /' <<<"$neu"
  fi
  if [[ -n "$geaendert" ]]; then
    info "Geänderte Resources (neu starten):"
    comm -23 <(echo "$geaendert") <(echo "$neu") | sed '/^$/d; s/^/  restart /'
  fi
}

if [[ "${1:-}" == "--nur-holen" ]]; then
  vorher="$(git rev-parse HEAD)"
  git pull --rebase --autostash origin "$zweig"
  rechte
  hinweise "$vorher"
  info "Fertig. Server bzw. geänderte Resources neu starten."
  exit 0
fi

nachricht="${1:-Änderungen vom Server}"
# Reste eines abgebrochenen Laufs zurücksetzen (sonst greift .gitignore für bereits vorgemerkte Dateien nicht)
git reset -q
# Dateien, die inzwischen in .gitignore stehen, aber noch im Repo sind (z. B. server-data/db/):
# aus dem Repo nehmen – sie bleiben auf der Platte erhalten
verirrt="$(git ls-files -ci --exclude-standard)"
if [[ -n "$verirrt" ]]; then
  info "$(wc -l <<<"$verirrt") ignorierte Dateien werden aus dem Repo genommen (bleiben auf dem Server):"
  awk -F/ '{ OFS="/"; NF = (NF > 3 ? 3 : NF); print "  " $0 }' <<<"$verirrt" | sort -u | head -n 10
  git ls-files -ci --exclude-standard -z | xargs -0 git rm -q --cached --
fi
git add -A
# bei Abbruch (Strg+C) nichts vorgemerkt lassen
trap 'git reset -q; echo; warn "Abgebrochen, nichts hochgeladen."; exit 1' INT

if git diff --cached --quiet; then
  info "Keine eigenen Änderungen – hole nur neue Änderungen."
else
  liste="$(git diff --cached --name-status)"
  neu="$(git diff --cached --name-only --diff-filter=ACMR)" # Entfernen aus dem Repo ist immer erlaubt
  # Sicherheitsnetz 1: nichts Geheimes / Laufzeitdaten
  geheim="$(grep -Ei '(secrets\.cfg|\.env$|txData/|server-data/cache/|server-data/db/|\.replxx_history|\.log$)' <<<"$neu" || true)"
  # .sql: nur Installationsdateien von Resources (unter server-data/resources/, < 1 MB, ohne Spieler-Kennungen).
  # Alles andere könnte ein Datenbank-Dump mit Spielerdaten sein.
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    if [[ "$f" == server-data/resources/* && -f "$f" && "$(du -k "$f" | cut -f1)" -lt 1024 ]] \
       && ! grep -Eqi '(license2?|discord|steam|fivem|xbl|live|ip):[0-9a-z]' "$f"; then
      continue
    fi
    geheim="$(printf '%s\n%s' "$geheim" "$f" | sed '/^$/d')"
  done < <(grep -Ei '\.sql$' <<<"$neu" || true)
  if [[ -n "$geheim" ]]; then
    git reset -q
    echo "$geheim" | head -n 10
    die "Darunter sind Geheimnisse oder Laufzeitdaten (siehe Liste). Abgebrochen – bitte prüfen."
  fi
  # Sicherheitsnetz 2: keine Spieldateien (MLOs, Fahrzeuge) – die bleiben nur auf dem Server
  spiel="$(grep -Ei '\.(ytd|ydr|ydd|yft|ybn|ymap|ytyp|ymf|ycd|ynv|ynd|ypt|awc|rpf|fxap)$' <<<"$neu" || true)"
  if [[ -n "$spiel" ]]; then
    git reset -q
    echo "$spiel" | head -n 10
    die "$(wc -l <<<"$spiel") Spieldateien wären hochgeladen worden. Spieldateien bleiben nur auf dem Server (.gitignore) – bitte Claude fragen, warum sie hier nicht ignoriert werden."
  fi
  # Sicherheitsnetz 3: GitHub lehnt Dateien über 100 MB ab
  gross="$(git diff --cached --name-only --diff-filter=AM -z | xargs -0 -r du -m 2>/dev/null | awk '$1 >= 95 { $1=""; print }')"
  if [[ -n "$gross" ]]; then
    git reset -q
    die "Dateien über 95 MB (GitHub-Limit 100 MB):$gross"
  fi
  echo
  anzahl="$(wc -l <<<"$liste")"
  info "$anzahl Dateien geändert:"
  head -n 40 <<<"$liste"
  [[ "$anzahl" -gt 40 ]] && echo "  … und $((anzahl - 40)) weitere"
  echo
  read -r -p "Diese Änderungen als \"$nachricht\" hochladen? [j/N] " antwort
  if [[ ! "$antwort" =~ ^[jJyY]$ ]]; then git reset -q; die "Abgebrochen, nichts hochgeladen."; fi
  git commit -q -m "$nachricht"
fi
trap - INT

vorher="$(git rev-parse HEAD)"
git pull --rebase --autostash origin "$zweig" || die "Konflikt beim Holen. 'git status' zeigt die betroffenen Dateien – oder Claude fragen."
git push origin "$zweig"
rechte
hinweise "$vorher"
info "Fertig: hochgeladen und auf dem neuesten Stand. Geänderte Resources ggf. neu starten."
