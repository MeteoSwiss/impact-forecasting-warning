#!/usr/bin/env bash
# Prepare a Renku session for impact-forecasting-warning, at every start.
# Replaces the manual `bash scripts/setup-renku-session.sh`.
#
# Renku runs init.d scripts before the session opens. This script must be
# quick and must never stop the session from starting: problems are logged.

work="${RENKU_MOUNT_DIR:-$HOME/work}"
log() { echo "renku-session: $*" >&2; }

# 1. GDAL and PROJ data. Conda sets these when an environment is activated,
#    but Renku images never activate it. Exported to the session via fd 3.
prefix="$(dirname "$(dirname "$(command -v python)")")"
for pair in "PROJ_DATA=share/proj" "PROJ_LIB=share/proj" "GDAL_DATA=share/gdal"; do
  name="${pair%%=*}"; dir="${prefix}/${pair#*=}"
  if [[ -z "${!name:-}" && -d "${dir}" ]]; then
    { printf '%s = "%s"\n' "${name}" "${dir}" >&3; } 2>/dev/null || true
  fi
done

# 2. Make the package importable from the cloned repository (any branch),
#    or from the copy in the image when the repository is not cloned
#    (e.g. in a job). A .pth file needs no build step and also works with
#    `python -I`.
code=""
for d in "${work}/impact-forecasting-warning" "${CNB_APP_DIR:-}" /workspace/source /workspace; do
  if [[ -n "${d}" && -d "${d}/impact_forecasting_warning" ]]; then code="${d}"; break; fi
done
site="$(python -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])' 2>/dev/null)"
if [[ -n "${code}" && -w "${site}" ]]; then
  echo "${code}" > "${site}/impact_forecasting_warning_source.pth"
else
  log "could not make impact_forecasting_warning importable (code: '${code}', site-packages: '${site}')"
fi

# 3. CLIMADA configuration: data and results in the persistent session folder.
mkdir -p "${HOME}/.config" "${work}/climada/data" "${work}/results"
cat > "${HOME}/.config/climada.conf" <<CONF
{
    "local_data": {
        "system": "${work}/climada/data",
        "demo": "${work}/climada/demo/data",
        "save_dir": "${work}/results"
    }
}
CONF

# 4. Population data (GPW v4) from the data connector, where CLIMADA expects it.
gpw="${work}/climada/data/gpw-v4-population-count-rev11_2020_30_sec_tif"
if [[ -d "${work}/polybox-schmide" && ! -e "${gpw}" ]]; then
  ln -s "${work}/polybox-schmide" "${gpw}"
elif [[ ! -d "${work}/polybox-schmide" ]]; then
  log "data connector polybox-schmide is not mounted: population data unavailable"
fi
exit 0
