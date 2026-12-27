"""Inspect the exact release archive without extracting its contents."""
import posixpath
import re
import sys
from xml.etree import ElementTree
from zipfile import ZipFile

PREFIX = "azure-enterprise-landing-zone/"
ROOTS = ("infra", "enterprise", "vending")


def inspect(archive):
    if archive.testzip() or len(archive.namelist()) != len(set(archive.namelist())):
        raise ValueError("Archive integrity failure")
    paths = set()
    for item in archive.infolist():
        name = item.filename
        if not name.startswith(PREFIX) or ".." in name.split("/") or name.startswith("/"):
            raise ValueError("Invalid path")
        if item.is_dir():
            continue
        path = name[len(PREFIX):]
        if not (path in {"LICENSE", ".gitignore", "docs/conscendo.png", "docs/architecture.svg",
                         ".github/workflows/infra.yml",
                         ".github/workflows/dependabot-auto-merge.yml",
                         ".github/dependabot.yml", ".editorconfig",
                         "migration/candidates.example.json"} or
                path.endswith((".md", ".tf", ".tftest.hcl", "/.terraform.lock.hcl")) or
                (path.startswith(("acceptance/", "migration/")) and path.endswith(".py"))):
            raise ValueError(f"Unexpected file {path}")
        if ".terraform/" in path or item.external_attr >> 28 == 10:
            raise ValueError("Provider cache or symbolic link")
        paths.add(path)
    required = {"README.md", "LICENSE", "NOTICE.md", "CHANGELOG.md", "acceptance/check.py",
                "migration/plan_gate.py", "migration/readiness.py"}
    for root in ROOTS:
        required.add(root + "/.terraform.lock.hcl")
        required.add(root + "/versions.tf")
    if required - paths:
        raise ValueError("Incomplete package")
    ElementTree.fromstring(archive.read(PREFIX + "docs/architecture.svg"))
    for path in paths:
        if path.endswith(".md"):
            body = archive.read(PREFIX + path).decode()
            for link in re.findall(r"\]\(([^)]+)\)", body):
                if link.startswith(("https://", "#")):
                    continue
                target = posixpath.normpath(posixpath.join(posixpath.dirname(path), link.split("#")[0]))
                if target not in paths and not any(p.startswith(target + "/") for p in paths):
                    raise ValueError(f"Broken link {link} in {path}")
    print(f"Verified {len(paths)} files and local Markdown targets")


if __name__ == "__main__":
    with ZipFile(sys.argv[1]) as source:
        inspect(source)
