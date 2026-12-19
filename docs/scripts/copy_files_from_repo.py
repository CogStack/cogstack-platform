"""Copy Helm chart READMEs and JupyterHub tutorials into the MkDocs build."""

from pathlib import Path

import mkdocs_gen_files  # type: ignore[import-not-found]

REPO_ROOT = Path(__file__).resolve().parents[2]
CHARTS = REPO_ROOT / "deployment" / "charts"
NOTEBOOKS = {
    "medcat-service-tutorial.ipynb": "platform/cogstack-ai",
    "medcat-opensearch-e2e.ipynb": "cogstack-ce/tutorial",
    "ocr-service-tutorial.ipynb": "data-engineering",
}


def copy_file(source: Path, destination: str) -> None:
    """Preserve the original file contents in the MkDocs virtual filesystem."""
    with mkdocs_gen_files.open(destination, "wb") as output:
        output.write(source.read_bytes())


def main() -> None:
    for readme in sorted(CHARTS.glob("*/README.md")):
        if not readme.is_file():
            continue
        destination = f"platform/deployment/helm/charts/{readme.parent.name}.md"
        copy_file(readme, destination)
        mkdocs_gen_files.set_edit_path(destination, readme.relative_to(REPO_ROOT))

    examples = CHARTS / "jupyter-hub" / "examples"
    for filename, directory in NOTEBOOKS.items():
        copy_file(examples / filename, f"{directory}/{filename}")


main()
