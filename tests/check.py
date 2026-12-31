
"""Verify plugin dependencies, Openplanet API compatibility and SQLite persistence."""

import json
import re
import sqlite3
import tempfile
import tomllib
import zipfile

from pathlib import Path


PLUGIN_DIRECTORY = Path(__file__).resolve().parents[1] / "plugin"
OPENPLANET_DIRECTORY = Path.home() / "OpenplanetNext"


def load_manifest():
    manifest_path = PLUGIN_DIRECTORY / "info.toml"

    return tomllib.loads(manifest_path.read_text(encoding="utf-8"))


def load_source_code():
    source_files = PLUGIN_DIRECTORY.glob("*.as")

    return "\n".join(
        source_file.read_text(encoding="utf-8")
        for source_file in source_files
    )


def verify_dependencies(manifest, source_code):
    dependencies = manifest["script"]["dependencies"]

    assert dependencies == ["GrindingStats"], "Unexpected plugin dependencies"

    dependency_path = (
        OPENPLANET_DIRECTORY / "Plugins" / "GrindingStats.op"
    )

    with zipfile.ZipFile(dependency_path) as archive:
        exports = archive.read("src/Export/Export.as").decode("utf-8")

    used_functions = set(
        re.findall(r"GrindingStats::(\w+)\(", source_code)
    )

    for function_name in used_functions:
        expected_export = (
            f'import uint64 {function_name}() from "GrindingStats"'
        )

        assert expected_export in exports, (
            f"Missing Grinding Stats export: {function_name}"
        )


def verify_openplanet_api(source_code):
    api_path = OPENPLANET_DIRECTORY / "OpenplanetCore.json"

    api = json.loads(api_path.read_text(encoding="utf-8"))

    available_functions = {
        (function.get("ns"), function["name"])
        for function in api["functions"]
    }

    used_functions = re.findall(
        r"\b(UI|Text|Time|IO)::(\w+)\(",
        source_code
    )

    for namespace, function_name in used_functions:
        assert (namespace, function_name) in available_functions, (
            f"Unknown Openplanet function: {namespace}::{function_name}"
        )

    return api["op"]


def extract_sql_queries(source_code):
    query_pattern = (
        r'db\.(?:Execute|Prepare)\(\s*'
        r'((?:"[^"\n]*"\s*\+\s*)*"[^"\n]*")\s*\)'
    )

    query_matches = re.findall(query_pattern, source_code)

    queries = []

    for query_match in query_matches:
        query_parts = re.findall(r'"([^"\n]*)"', query_match)

        complete_query = "".join(query_parts)

        queries.append(complete_query)

    return queries


def find_query(queries, prefix):
    for sql_query in queries:
        if sql_query.startswith(prefix):
            return sql_query

    raise ValueError(f"SQL query not found: {prefix}")


def initialize_database(database, queries):
    database.execute(find_query(queries, "BEGIN"))
    database.execute(find_query(queries, "CREATE TABLE"))
    database.execute("PRAGMA user_version=1")

    database.commit()


def insert_test_respawns(database, queries, parameters):
    insert_query = find_query(queries, "INSERT")
    update_query = find_query(queries, "UPDATE")

    database.execute(insert_query, parameters)
    database.execute(update_query, parameters)

    database.execute(insert_query, parameters | {"m": 1})
    database.execute(insert_query, parameters | {"cp": 1})
    database.execute(insert_query, parameters | {"uid": "mapB"})

    database.commit()


def migrate_database(database, queries):
    database.execute(find_query(queries, "BEGIN"))
    database.execute(find_query(queries, "CREATE TABLE restarts"))
    database.execute(find_query(queries, "PRAGMA user_version=2"))

    database.commit()


def insert_test_restarts(database, queries, parameters):
    insert_query = find_query(queries, "INSERT INTO restarts")

    for checkpoint in (0, 0, 3):
        restart_parameters = parameters | {"cp": checkpoint}

        database.execute(insert_query, restart_parameters)

    database.commit()


def verify_database_integrity(database, queries):
    integrity = database.execute("PRAGMA integrity_check").fetchone()

    assert integrity == ("ok",), "Database integrity check failed"

    version = database.execute(
        find_query(queries, "PRAGMA user_version")
    ).fetchone()

    assert version == (2,), "Unexpected database version"


def verify_restart_statistics(database, queries, parameters):
    restart_query = find_query(
        queries,
        "SELECT cp,n FROM restarts"
    )

    restart_statistics = sorted(
        database.execute(restart_query, parameters)
    )

    expected_statistics = [(0, 2), (3, 1)]

    assert restart_statistics == expected_statistics, (
        "Unexpected restart statistics"
    )


def verify_respawn_statistics(database, queries, parameters):
    respawn_query = find_query(queries, "SELECT cp")

    respawn_statistics = sorted(
        database.execute(respawn_query, parameters)
    )

    expected_statistics = [(0, 2, 2), (1, 1, 0)]

    assert respawn_statistics == expected_statistics, (
        "Unexpected respawn statistics"
    )


def verify_map_isolation(database, queries):
    respawn_query = find_query(queries, "SELECT cp")

    other_map_statistics = list(
        database.execute(respawn_query, {"uid": "mapB"})
    )

    assert other_map_statistics == [(0, 1, 0)], (
        "Map isolation failed"
    )


def verify_sqlite(source_code):
    queries = extract_sql_queries(source_code)

    parameters = {
        "uid": "map'A",
        "cp": 0,
        "n": 1,
        "m": 0
    }

    with tempfile.TemporaryDirectory() as temporary_directory:
        database_path = Path(temporary_directory) / "test.sqlite"

        database = sqlite3.connect(database_path)

        try:
            initialize_database(database, queries)

            insert_test_respawns(database, queries, parameters)

            migrate_database(database, queries)

            insert_test_restarts(database, queries, parameters)

            # Simulate an interrupted transaction.
            # Closing without committing must discard this insertion.
            database.execute(
                find_query(queries, "INSERT"),
                parameters
            )

        finally:
            database.close()

        # Reopen the database to verify persisted statistics.
        database = sqlite3.connect(database_path)

        try:
            verify_database_integrity(database, queries)
            verify_restart_statistics(database, queries, parameters)
            verify_respawn_statistics(database, queries, parameters)
            verify_map_isolation(database, queries)

        finally:
            database.close()


def main():
    manifest = load_manifest()
    source_code = load_source_code()

    verify_dependencies(manifest, source_code)

    openplanet_version = verify_openplanet_api(source_code)

    verify_sqlite(source_code)

    print(
        f"OK: installed exports, Openplanet {openplanet_version}, "
        "SQLite persistence and isolation"
    )


if __name__ == "__main__":
    main()
