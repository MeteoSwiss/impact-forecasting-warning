#!/usr/bin/env bash
# No longer needed in images built from this branch: Renku runs
# init.d/10-renku-session.sh at every session start. Kept so that existing
# instructions still work; running it again is harmless.
bash "$(dirname "${BASH_SOURCE[0]}")/../init.d/10-renku-session.sh"
echo "all set up. you're ready to go"
echo "try: python -I -m impact_forecasting_warning.pipelines.wind_impact_forecast --n-days 1"
