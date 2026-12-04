"""Build a local reading index while keeping the migrated source bytes intact."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "docs" / "design-v2"


def build() -> None:
    lines = [
        "# Regz V2 本地设计索引",
        "",
        "归档原文及其 README 来自设计提交 3a0bde4，派单来自 b85cd227。",
        "README 的重复项 CI-009、CI-011、CI-014、CI-016 在本索引中去重。",
        "两份不同文件均自称 CI-010。原文保留，按文件名一并列出。",
        "索引标题优先取自各文件的首行。",
        "",
    ]
    directories = (
        ("01_CREATIVE_INTENT", "负责人创意记录"),
        ("03_GAME_DESIGN", "外部设计提案"),
        ("04_DISPATCH", "正式开发派单"),
    )
    for directory, title in directories:
        lines += [f"## {title}", ""]
        for path in sorted((ROOT / directory).glob("*.md")):
            first = path.read_text(encoding="utf-8-sig").splitlines()[0].removeprefix("# ")
            if path.name.startswith("CI-010"):
                first += " · " + path.stem.removeprefix("CI-010-")
            lines.append(f"- [{first}]({directory}/{path.name})")
        lines.append("")
    (ROOT / "INDEX.md").write_text("\n".join(lines), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    build()
