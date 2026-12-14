#!/usr/bin/env bash
# Prepare a Renku session for impact-forecasting-warning, at every start.
# Replaces the manual `bash scripts/setup-renku-session.sh`.
#
# Renku runs init.d scripts before the session opens (also in jobs and apps).
# This script must be quick and must never stop the session from starting:
# problems are logged.

work="${RENKU_MOUNT_DIR:-$HOME/work}"
log() { echo "renku-session: $*" >&2; }

# Writable folder for CLIMADA data and results. Sessions and jobs have a
# persistent, writable work folder; apps do not (their work folder only holds
# the data connectors), so they use a folder in $HOME instead.
data="${work}"
if ! mkdir -p "${data}" 2>/dev/null || [[ ! -w "${data}" ]]; then
  data="${HOME}/.local/share/impact-forecasting-warning"
  mkdir -p "${data}" 2>/dev/null || log "no writable folder for CLIMADA data (${work}, ${data})"
fi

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
#    The image's conda environment is read-only in a session. The builder
#    creates a writable virtualenv on top of it (.venv in the working
#    directory), used by terminals and the Jupyter kernel: the .pth goes
#    there, and the virtualenv comes first on PATH so that non-interactive
#    commands (e.g. a job) use the same Python.
code=""
for d in "${work}/impact-forecasting-warning" "${CNB_APP_DIR:-}" /workspace/source /workspace; do
  if [[ -n "${d}" && -d "${d}/impact_forecasting_warning" ]]; then code="${d}"; break; fi
done
python="python"
venv="${RENKU_WORKING_DIR:-${work}}/.venv"
if [[ -x "${venv}/bin/python" ]]; then
  python="${venv}/bin/python"
  { printf 'PATH = "%s"\n' "${venv}/bin:${PATH}" >&3; } 2>/dev/null || true
  # eccodes-cosmo-resources (used by meteodata-lab) looks for its GRIB
  # definitions under the running Python's prefix, i.e. the virtualenv:
  # link them from the conda environment where they are installed.
  cosmo_defs="${prefix}/share/eccodes-cosmo-resources"
  if [[ -d "${cosmo_defs}" && ! -e "${venv}/share/eccodes-cosmo-resources" ]]; then
    mkdir -p "${venv}/share" && ln -s "${cosmo_defs}" "${venv}/share/eccodes-cosmo-resources" \
      || log "could not link the COSMO GRIB definitions into ${venv}"
  fi
fi
site="$("${python}" -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])' 2>/dev/null)"
if [[ -n "${code}" && -w "${site}" ]]; then
  echo "${code}" > "${site}/impact_forecasting_warning_source.pth"
elif [[ -n "${code}" ]]; then
  # No writable site-packages (e.g. in an app, which has no virtualenv):
  # fall back to PYTHONPATH, which works except with `python -I`.
  { printf 'PYTHONPATH = "%s"\n' "${code}${PYTHONPATH:+:${PYTHONPATH}}" >&3; } 2>/dev/null || true
else
  log "could not find the impact_forecasting_warning code"
fi

# 3. CLIMADA configuration: data and results in the writable folder.
mkdir -p "${HOME}/.config" "${data}/climada/data" "${data}/results"
cat > "${HOME}/.config/climada.conf" <<CONF
{
    "local_data": {
        "system": "${data}/climada/data",
        "demo": "${data}/climada/demo/data",
        "save_dir": "${data}/results"
    }
}
CONF

# 4. Population data (GPW v4) from the data connector, where CLIMADA expects it.
#    Data connectors are mounted in the work folder. Apps do not set
#    RENKU_MOUNT_DIR (it defaults to /workspace), so also look in ~/work.
gpw="${data}/climada/data/gpw-v4-population-count-rev11_2020_30_sec_tif"
connector=""
for d in "${work}" "${HOME}/work"; do
  if [[ -d "${d}/polybox-schmide" ]]; then connector="${d}/polybox-schmide"; break; fi
done
if [[ -z "${connector}" ]]; then
  log "data connector polybox-schmide is not mounted: population data unavailable"
elif [[ ! -e "${gpw}" ]]; then
  ln -s "${connector}" "${gpw}"
fi
exit 0
