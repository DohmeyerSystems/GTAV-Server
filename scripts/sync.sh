#!/usr/bin/env bash
# Änderungen vom Server ins Repository hochladen und neue Änderungen holen.
#   sudo ./scripts/sync.sh "Was ich geändert habe"     -> zeigt die Änderungen, fragt nach, committet, holt, pusht
#   sudo ./scripts/sync.sh --nur-holen                  -> nur neue Änderungen holen (git pull)
# Danach gehört server-data wieder dem Benutzer fivem (sonst kann der Server nicht schreiben).
source "$(dirname "$0")/lib.sh"
cd "$REPO_DIR"

rechte() { id fivem >/dev/null 2>&1 && chown -R fivem:fivem "$SERVER_DATA" 2>/dev/null || true; }

zweig="$(git branch --show-current)"
[[ -n "$zweig" ]] || die "Kein Branch ausgecheckt (detached HEAD)."
info "Branch: $zweig"

if [[ "${1:-}" == "--nur-holen" ]]; then
  git pull --rebase --autostash origin "$zweig"
  rechte
  info "Fertig. Server bzw. geänderte Resources neu starten."
  exit 0
fi

nachricht="${1:-Änderungen vom Server}"
git add -A

if git diff --cached --quiet; then
  info "Keine eigenen Änderungen – hole nur neue Änderungen."
else
  echo
  git diff --cached --stat
  echo
  # Sicherheitsnetz: nichts Geheimes / Laufzeitdaten hochladen
  if git diff --cached --name-only | grep -Eiq '(secrets\.cfg|\.env$|\.sql$|txData/|server-data/cache/|\.log$)'; then
    git reset -q
    die "Darunter sind Geheimnisse oder Laufzeitdaten (secrets.cfg, .env, .sql, cache, Logs). Abgebrochen – bitte prüfen."
  fi
  # GitHub lehnt Dateien über 100 MB ab – vorher abbrechen statt beim Push zu scheitern
  gross="$(git diff --cached --name-only --diff-filter=AM -z | xargs -0 -r du -m 2>/dev/null | awk '$1 >= 95 { $1=""; print }')"
  if [[ -n "$gross" ]]; then
    git reset -q
    die "Dateien über 95 MB (GitHub-Limit 100 MB):$gross – in .gitignore aufnehmen (Spieldateien in [custom] sind es schon)."
  fi
  read -r -p "Diese Änderungen als \"$nachricht\" hochladen? [j/N] " antwort
  if [[ ! "$antwort" =~ ^[jJyY]$ ]]; then git reset -q; die "Abgebrochen, nichts hochgeladen."; fi
  git commit -q -m "$nachricht"
fi

git pull --rebase --autostash origin "$zweig" || die "Konflikt beim Holen. 'git status' zeigt die betroffenen Dateien – oder Claude fragen."
git push origin "$zweig"
rechte
info "Fertig: hochgeladen und auf dem neuesten Stand. Geänderte Resources ggf. neu starten."
