#!/usr/bin/env python3
"""Build Helm dependencies from deployment/charts, optionally for selected charts.

Helm does not update nested file:// sources when packaging a parent chart.
Build each local dependency first so its own subcharts are included.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from graphlib import CycleError, TopologicalSorter
from pathlib import Path
from tempfile import TemporaryDirectory

import yaml

FILE_URI_PREFIX = "file://"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "charts",
        nargs="*",
        help=(
            "Optional chart directory names under the current working directory. "
            "When omitted, every Chart.yaml under cwd is considered "
            "(excluding vendored copies under charts/)."
        ),
    )
    return parser.parse_args()


def discover_chart_dirs(roots: list[Path]) -> set[Path]:
    """Return absolute chart directories under the given roots."""
    found: set[Path] = set()
    for root in roots:
        root = root.resolve()
        if not root.is_dir():
            raise FileNotFoundError(f"Chart path does not exist: {root}")
        for chart_yaml in root.rglob("Chart.yaml"):
            # Skip charts Helm already vendored under a parent chart.
            if "charts" in chart_yaml.relative_to(root).parts:
                continue
            found.add(chart_yaml.parent.resolve())
    return found


def chart_dependencies(chart_dir: Path) -> list[dict]:
    chart_yaml = chart_dir / "Chart.yaml"
    with chart_yaml.open(encoding="utf-8") as fh:
        data = yaml.safe_load(fh) or {}
    if not isinstance(data, dict):
        raise yaml.YAMLError(f"Unexpected Chart.yaml contents in {chart_yaml}")
    return data.get("dependencies") or []


def file_dependency_dirs(chart_dir: Path, dependencies: list[dict]) -> set[Path]:
    """Resolve local file:// dependency chart directories for one chart."""
    resolved: set[Path] = set()
    for dep in dependencies:
        if not isinstance(dep, dict):
            continue
        repo = dep.get("repository") or ""
        if not isinstance(repo, str) or not repo.startswith(FILE_URI_PREFIX):
            continue
        rel = repo.removeprefix(FILE_URI_PREFIX)
        dep_dir = (chart_dir / rel).resolve()
        if not (dep_dir / "Chart.yaml").is_file():
            raise FileNotFoundError(
                f"{chart_dir.name} declares {repo} but {dep_dir}/Chart.yaml is missing"
            )
        resolved.add(dep_dir)
    return resolved


def dependency_graph(
    roots: list[Path],
) -> tuple[dict[Path, set[Path]], dict[Path, list[dict]]]:
    """Read each chart once, including local dependencies outside the selected roots."""
    pending = discover_chart_dirs(roots)
    graph: dict[Path, set[Path]] = {}
    dependencies: dict[Path, list[dict]] = {}
    while pending:
        chart = pending.pop()
        dependencies[chart] = chart_dependencies(chart)
        graph[chart] = file_dependency_dirs(chart, dependencies[chart])
        pending.update(graph[chart] - graph.keys())
    return graph, dependencies


def topological_sort(graph: dict[Path, set[Path]]) -> list[Path]:
    """Build dependencies before their parents, preserving stable order for ties."""
    charts = sorted(graph, key=str)
    sorter: TopologicalSorter[Path] = TopologicalSorter()
    # Register every chart first so a reference cannot change its position.
    for chart in charts:
        sorter.add(chart)
    for chart in charts:
        sorter.add(chart, *graph[chart])
    try:
        return list(sorter.static_order())
    except CycleError as exc:
        cycle = " -> ".join(map(str, exc.args[1]))
        raise ValueError(
            f"Cycle detected in file:// chart dependencies: {cycle}"
        ) from exc


def build_dependencies(chart_dir: Path, dependencies: list[dict]) -> None:
    """Use Chart.lock when present. Helm resolves versions when no lock exists."""
    print(f"Building dependencies for {chart_dir}")
    command = ["helm", "dependency", "build", str(chart_dir)]

    # Helm 3 requires registered HTTP repositories for locked builds. Give it
    # just this chart's repositories without changing the user's Helm settings.
    urls = {dep.get("repository") or "" for dep in dependencies}
    repositories = [
        {"name": f"repo-{i}", "url": url}
        for i, url in enumerate(sorted(urls))
        if url.startswith(("https://", "http://"))
    ]
    if not repositories or not (chart_dir / "Chart.lock").is_file():
        subprocess.run(command, check=True)
        return

    with TemporaryDirectory() as tmp:
        config = Path(tmp) / "repositories.yaml"
        config.write_text(
            yaml.safe_dump({"repositories": repositories}), encoding="utf-8"
        )
        command.extend(["--repository-config", str(config), "--repository-cache", tmp])
        subprocess.run(command, check=True)


def main() -> int:
    args = parse_args()
    cwd = Path.cwd()

    roots = [cwd / name for name in args.charts] or [cwd]
    graph, dependencies = dependency_graph(roots)
    ordered = topological_sort(graph)

    print("Dependency build order:")
    for chart_dir in ordered:
        rel = chart_dir.relative_to(cwd) if chart_dir.is_relative_to(cwd) else chart_dir
        marker = "" if dependencies[chart_dir] else " (no dependencies, skip)"
        print(f"  - {rel}{marker}")

    for chart_dir in ordered:
        if dependencies[chart_dir]:
            build_dependencies(chart_dir, dependencies[chart_dir])

    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (
        FileNotFoundError,
        ValueError,
        yaml.YAMLError,
        subprocess.CalledProcessError,
    ) as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(1) from exc
