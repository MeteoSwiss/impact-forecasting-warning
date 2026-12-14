#!/usr/bin/env bash
# Renku app: compute a fresh wind impact forecast and serve its plots and CSV files.
#
# Started by the Procfile (`web:` process) in images built with the "none"
# frontend. Apps have no writable work folder, so the forecast is computed
# into a local folder at every start and is lost when the app stops: an
# idle app scales to zero, and the next visit starts a new run.
#
# The web server starts first, with a "running" page, so that the app
# answers at once; the pipeline runs in the background and the page is
# replaced by an index of the results when it ends.
#
# Variables: APP_OUTPUT_DIR (default $HOME/app-output), APP_N_DAYS (default 1).
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out="${APP_OUTPUT_DIR:-${HOME}/app-output}"
n_days="${APP_N_DAYS:-1}"
port="${RENKU_SESSION_PORT:-8000}"

mkdir -p "${out}"
python "${here}/app_index.py" "${out}" running

(
  cd "${out}" || exit 1
  python -m impact_forecasting_warning.pipelines.wind_impact_forecast --n-days "${n_days}" 2>&1 \
    | tee "${out}/pipeline.log"
  status="${PIPESTATUS[0]}"
  if [[ "${status}" == 0 ]]; then
    python "${here}/app_index.py" "${out}" done
  else
    python "${here}/app_index.py" "${out}" failed "${status}"
  fi
) &

exec python -m http.server "${port}" --bind 0.0.0.0 --directory "${out}"
