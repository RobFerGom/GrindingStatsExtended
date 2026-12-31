"""Verify the installed dependency contract and the production SQL on a temporary database."""
import json
import re
import sqlite3
import tempfile
import tomllib
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "plugin"
profile = Path.home() / "OpenplanetNext"
manifest = tomllib.loads((root / "info.toml").read_text())
assert manifest["script"]["dependencies"] == ["GrindingStats"]
source = "\n".join(f.read_text() for f in root.glob("*.as"))
with zipfile.ZipFile(profile / "Plugins/GrindingStats.op") as archive:
    exports = archive.read("src/Export/Export.as").decode()
    for name in set(re.findall(r"GrindingStats::(\w+)\(", source)):
        assert f'import uint64 {name}() from "GrindingStats"' in exports, name
api = json.loads((profile / "OpenplanetCore.json").read_text(encoding="utf-8"))
functions = {(f.get("ns"), f["name"]) for f in api["functions"]}
for ns, name in re.findall(r"\b(UI|Text|Time|IO)::(\w+)\(", source):
    assert (ns, name) in functions, (ns, name)

queries = re.findall(r'db\.(?:Execute|Prepare)\("([^"]+)"\)', source)


def query(prefix):
    return next(sql for sql in queries if sql.startswith(prefix))


with tempfile.TemporaryDirectory() as folder:
    path = Path(folder) / "test.sqlite"
    db = sqlite3.connect(path)
    db.execute(query("BEGIN"))
    db.execute(query("CREATE TABLE"))
    db.execute("PRAGMA user_version=1")
    db.commit()
    params = dict(uid="map'A", cp=0, n=1, m=0)
    db.execute(query("INSERT"), params)
    db.execute(query("UPDATE"), params)
    db.execute(query("INSERT"), params | {"m": 1})
    db.execute(query("INSERT"), params | {"cp": 1})
    db.execute(query("INSERT"), params | {"uid": "mapB"})
    db.commit()
    db.execute(query("BEGIN"))
    db.execute(query("CREATE TABLE restarts"))
    db.execute(query("PRAGMA user_version=2"))
    db.commit()
    for cp in (0, 0, 3):
        db.execute(query("INSERT INTO restarts"), params | {"cp": cp})
    db.commit()
    db.execute(query("INSERT"), params)  # Simulate an interrupted transaction.
    db.close()
    db = sqlite3.connect(path)
    assert db.execute("PRAGMA integrity_check").fetchone() == ("ok",)
    assert db.execute(query("PRAGMA user_version")).fetchone() == (2,)
    assert sorted(db.execute(query("SELECT cp,n FROM restarts"), params)) == [(0, 2), (3, 1)]
    assert sorted(db.execute(query("SELECT cp"), params)) == [(0, 2, 2), (1, 1, 0)]
    assert list(db.execute(query("SELECT cp"), {"uid": "mapB"})) == [(0, 1, 0)]
    db.close()
print(f"OK: installed exports, Openplanet {api['op']}, SQLite persistence and isolation")
