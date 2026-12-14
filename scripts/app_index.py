"""Write the index page of the Renku app (see scripts/run-app.sh).

Usage: python app_index.py OUTPUT_DIR running|done|failed [EXIT_CODE]

Lists the plots in OUTPUT_DIR/results/plots and the CSV files in
OUTPUT_DIR/results/output_data, as written by the wind impact forecast pipeline.
"""

import html
import sys
from datetime import datetime, timezone
from pathlib import Path

IMAGES = {".jpeg", ".jpg", ".png", ".svg"}


def main() -> None:
    out = Path(sys.argv[1])
    state = sys.argv[2]
    code = sys.argv[3] if len(sys.argv) > 3 else ""
    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")

    plots = sorted((out / "results" / "plots").glob("*"))
    tables = sorted((out / "results" / "output_data").glob("*.csv"))

    parts = []
    if state == "running":
        parts.append(
            "<p>Computing the latest forecast. This takes a few minutes; "
            "the page reloads by itself.</p>"
        )
    elif state == "failed":
        parts.append(
            f"<p><strong>The forecast failed</strong> (exit code {html.escape(code)}) "
            f"at {now}. See the <a href='pipeline.log'>pipeline log</a>.</p>"
        )
    else:
        parts.append(
            f"<p>Forecast computed at {now}. "
            "<a href='pipeline.log'>Pipeline log</a>.</p>"
        )

    if tables:
        parts.append("<h2>Data</h2><ul>")
        for f in tables:
            rel = f.relative_to(out).as_posix()
            parts.append(f"<li><a href='{html.escape(rel)}'>{html.escape(f.name)}</a></li>")
        parts.append("</ul>")

    images = [f for f in plots if f.suffix.lower() in IMAGES]
    if images:
        parts.append("<h2>Plots</h2>")
        for f in images:
            rel = html.escape(f.relative_to(out).as_posix())
            parts.append(
                f"<figure><a href='{rel}'><img src='{rel}' alt='{html.escape(f.name)}'></a>"
                f"<figcaption>{html.escape(f.name)}</figcaption></figure>"
            )

    refresh = "<meta http-equiv='refresh' content='20'>" if state == "running" else ""
    page = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
{refresh}
<title>Wind impact forecast, Switzerland</title>
<style>
body {{ font-family: system-ui, sans-serif; max-width: 70rem; margin: 2rem auto; padding: 0 1rem; }}
img {{ max-width: 100%; border: 1px solid #ddd; }}
figure {{ margin: 0 0 2rem; }}
figcaption {{ font-size: 0.85rem; color: #555; }}
</style>
</head>
<body>
<h1>Wind impact forecast, Switzerland</h1>
{''.join(parts)}
</body>
</html>
"""
    tmp = out / "index.html.tmp"
    tmp.write_text(page, encoding="utf-8")
    tmp.replace(out / "index.html")


if __name__ == "__main__":
    main()
