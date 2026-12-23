#!/usr/bin/env python3
"""Writes docs/reference from the `///` comments of every public item.

Run it from the package root after changing a public item or its comment. With --check it changes
nothing, and fails if the reference is out of date or a guide has code that no test runs.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "reference"
PACKAGE = re.search(r'name: "([^"]+)"', (ROOT / "package.blood").read_text())[1]
KINDS = "fn|linear struct|struct|enum|trait|bundle|const|service|layer|type"


def signature(lines):
    """The declaration of a function, without its body."""
    text, depth, i = "\n".join(lines), 0, 0
    while i < len(text):
        c = text[i]
        if c == "{" and depth == 0:
            if not re.search(r"\b(from|needs|fails)\s*$", text[:i]):
                return text[:i].rstrip()
            i = text.index("}", i)
        elif c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        i += 1
    return text.split("\n")[0]


def block(lines):
    """A type as written, without its private fields."""
    kept, comments, hidden = [], [], False
    for line in lines:
        text = line.strip()
        if text.startswith("///"):
            comments.append(line)
        elif text.startswith("priv "):
            comments, hidden = [], True
        else:
            kept += comments + [line]
            comments = []
        if line.startswith("}") or (line == lines[0] and line.endswith("}")):
            break
    if hidden and len(kept) > 1:
        kept.insert(-1, "    // private fields")
    return re.sub(r"\[\[([\w.]+)\]\]", r"\1", "\n".join(kept)).replace("$$", "$")


def items(path):
    """Yields (kind, name, declaration, comment) for each public item of a file, then its header."""
    lines, comment = path.read_text().split("\n"), []
    for i, line in enumerate(lines):
        if line.startswith("///"):
            comment.append(line[3:].removeprefix(" "))
        elif line.startswith("namespace"):
            yield "file", path.stem, "", comment
            comment = []
        elif found := re.match(rf"pub ({KINDS}) ([\w.]+)", line):
            kind = found[1].split()[-1]
            start = i
            while start and lines[start - 1].startswith("@derive"):
                start -= 1
            if kind == "fn":
                code = signature(lines[i : i + 30])
            elif kind == "const":
                code = line
            else:
                code = "\n".join(lines[start:i] + [block(lines[i:])])
            yield kind, found[2], code, comment
            comment = []
        elif not line.startswith("@"):
            comment = []


def collect():
    """Sorts items onto pages: methods with their type, and small types with their file's main one."""
    pages, waiting, files = {}, [], {}
    for path in sorted(ROOT.glob("[!.]*.blood")):
        if path.name != "package.blood" and not path.stem.endswith("_tests"):
            files[path] = list(items(path))
    owners = [name.split(".")[0] for found in files.values() for _, name, *_ in found if "." in name]
    home = {}
    for found in files.values():
        types = [name for kind, name, *_ in found if kind != "file" and name in owners]
        main = max(types, key=owners.count, default=None)
        home.update({name: main for name in types})
        for item in found:
            kind, name = item[:2]
            if kind == "file":
                continue
            if "." in name:
                pages.setdefault(name.split(".")[0], []).append(item)
            else:
                waiting.append((item, main))
    for item, main in waiting:
        name = item[1]
        page = name if name in pages else main if main in pages else "Package"
        pages.setdefault(page, []).append(item)
    # A type with one or two methods doesn't fill a page.
    for name in [n for n, found in pages.items() if len(found) < 4 and n != "Package"]:
        other = home.get(name)
        pages.setdefault(other if other != name and other in pages else "Other types", []).extend(pages.pop(name))
    return pages


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def prose(comment, links):
    text = "\n".join(comment).strip().replace("$$", "$").replace("```blood", "```rust")

    def link(found):
        name = found[1]
        return f"[`{name}`]({links[name]})" if name in links else f"`{name}`"

    return re.sub(r"\[\[([\w.]+)\]\]", link, text)


def render():
    pages = collect()
    order = sorted(pages, key=lambda n: (n in ("Other types", "Package"), n))
    links = {name: f"{slug(page)}.html#{slug(name)}" for page in order for _, name, *_ in pages[page]}
    note = "<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->"
    out = {}
    for n, page in enumerate(order, 1):
        # The type itself, then its methods, then what they use.
        ranked = sorted(pages[page], key=lambda i: 0 if i[1] == page else 1 if i[1].startswith(page + ".") else 2)
        text = [f"---\ntitle: {page}\nparent: Reference\nnav_order: {n}\n---", note, "{% raw %}", f"# {page}"]
        for kind, name, code, comment in ranked:
            head = f'<a id="{slug(name)}"></a>' if name == page else f'<h2 id="{slug(name)}">{name}</h2>'
            text.append(f"{head}\n\n```rust\n{code}\n```")
            if comment:
                text.append(prose(comment, links))
        out[f"{slug(page)}.md"] = "\n\n".join(text + ["{% endraw %}"]) + "\n"
    rows = [f"| [{p}]({slug(p)}.html) | {', '.join(f'[`{i[1]}`]({links[i[1]]})' for i in pages[p])} |" for p in order]
    out["index.md"] = "\n\n".join([
        "---\ntitle: Reference\nnav_order: 90\nhas_children: true\nhas_toc: false\npermalink: /reference/\n---", note,
        f"# Reference\n\nEvery public item of `{PACKAGE}`, from the comments in its code.",
        "| Page | Items |\n|---|---|\n" + "\n".join(rows)]) + "\n"
    return out


def untested():
    """Functions and types shown in a guide that aren't in a test file word for word."""
    tests = "\n".join(p.read_text() for p in ROOT.glob("[!.]*_tests.blood")).replace("blood_mongo_shop", "shop")
    for path in sorted((ROOT / "docs").glob("*.md")):
        for code in re.findall(r"```rust\n(.*?)```", path.read_text(), re.S):
            for part in re.split(r"\n\n(?=\S)", code.strip()):
                if re.match(r"(@derive|fn |test )", part) and part not in tests:
                    yield f"{path.name}: {part.splitlines()[0]}"


def main():
    want = render()
    if "--check" in sys.argv:
        have = {p.name: p.read_text() for p in OUT.glob("*.md")}
        problems = [f"docs/reference/{n} is out of date: run .github/scripts/api_docs.py" for n in sorted(want.keys() | have.keys()) if want.get(n) != have.get(n)]
        problems += [f"no test has this code from docs/{line}" for line in untested()]
        print("\n".join(problems) or "docs are up to date")
        return 1 if problems else 0
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.md"):
        if old.name not in want:
            old.unlink()
    for name, text in want.items():
        (OUT / name).write_text(text)
    print(f"wrote {len(want)} pages")
    return 0


if __name__ == "__main__":
    sys.exit(main())
