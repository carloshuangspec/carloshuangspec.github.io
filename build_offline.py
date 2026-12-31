"""Bundle only public app assets into a single offline HTML file. Python 3.9+."""
from base64 import b64encode
from hashlib import sha256
from pathlib import Path
import json
import re
import sys

ROOT = Path(__file__).resolve().parent


def data_url(name, mime):
    data = b64encode((ROOT / name).read_bytes()).decode()
    return f"data:{mime};base64,{data}"


def bundle():
    html = (ROOT / "index.html").read_text(encoding="utf-8")
    html = re.sub(r'<link rel="(manifest|icon|apple-touch-icon)"[^>]+>', "", html)
    for name in ["site.css", "app.css"]:
        css = (ROOT / name).read_text(encoding="utf-8").replace('url("burst.webp")', 'none')
        html = html.replace(f'<link rel="stylesheet" href="{name}">', f"<style>{css}</style>")
    html = html.replace('href="send_brief.py" download',
                        'href="' + data_url("send_brief.py", "text/plain") + '" download="send_brief.py"')
    hashes = []
    for name in ["samples.js", "site.js", "studio.js", "app.js", "tools.js"]:
        code = (ROOT / name).read_text(encoding="utf-8")
        if name == "studio.js":
            images = {key: data_url("pilot-" + key + ".webp", "image/webp") for key in ("a", "b")}
            code = "const sheetsByPilot = " + json.dumps(images) + ";\n" + code
            code = code.replace("'pilot-' + pilot + '.webp'", "sheetsByPilot[pilot]")
            code = code.replace("""'url("pilot-' + pilot + '.webp")'""", """'url("' + sheetsByPilot[pilot] + '")'""")
            assert ".webp" not in code
        if name == "app.js":
            code = code.replace("'burst.webp'", json.dumps(data_url("burst.webp", "image/webp")))
        assert "</script" not in code.lower()
        hashes.append("'sha256-" + b64encode(sha256(code.encode()).digest()).decode() + "'")
        html = html.replace(f'<script src="{name}"></script>', f"<script>{code}</script>")
    html = html.replace("script-src 'self'", "script-src " + " ".join(hashes))
    return html.replace("img-src 'self' blob:", "img-src data: blob:")


if __name__ == "__main__":
    output = Path(sys.argv[1] if len(sys.argv) > 1 else "Framepick.html")
    document = bundle()
    with output.open("x", encoding="utf-8", newline="\n") as file:
        file.write(document)
