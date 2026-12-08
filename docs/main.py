"""MkDocs-Macros definitions (see https://mkdocs-macros-plugin.readthedocs.io/)."""

from __future__ import annotations

from pathlib import Path


def define_env(env):
    """Register Jinja macros available as {{ macro_name(...) }} in Markdown."""

    @env.macro
    def cogstack_banner_logo() -> str:
        """Inline SVG for the tech-stack banner (avoids late <img> fetch vs emoji icons)."""
        docs_dir = Path(env.conf.docs_dir)
        path = docs_dir / "assets" / "brand-logo-dark.svg"
        svg = path.read_text(encoding="utf-8").strip()
        if svg.startswith("<?xml"):
            svg = svg.split("?>", 1)[-1].strip()
        return (
            f'<span class="tech-stack-banner__logo-svg" role="img" aria-label="CogStack">{svg}</span>'
        )
