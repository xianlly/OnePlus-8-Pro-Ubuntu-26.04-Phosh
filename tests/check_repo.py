#!/usr/bin/env python3
"""Static consistency checks for the repository's locked reference data.

No network, no root, no device.  Exit status 0 means the metadata and the
byte-pinned Nura reference are internally consistent.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCK = ROOT / "config" / "inputs.lock.json"
COMPONENTS = ROOT / "config" / "components.lock.json"
REFERENCE = ROOT / "reference" / "nura"
MANIFEST = ROOT / "reference" / "nura-in-scope.sha256"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def check_reference(lock: dict) -> list[str]:
    errors: list[str] = []
    manifest = lock["reference"]["local_tree_manifest"]
    if manifest != str(MANIFEST.relative_to(ROOT)).replace("\\", "/"):
        errors.append(f"unexpected local_tree_manifest value: {manifest}")
    if not MANIFEST.is_file():
        return errors + ["reference manifest missing"]
    actual_hash = sha256_file(MANIFEST)
    expected_hash = lock["reference"]["local_tree_manifest_sha256"]
    if actual_hash != expected_hash:
        errors.append(f"reference manifest hash mismatch: {actual_hash} != {expected_hash}")

    entries = 0
    for lineno, raw in enumerate(MANIFEST.read_text(encoding="utf-8").splitlines(), 1):
        if not raw.strip():
            continue
        try:
            expected, rel = raw.split("  ", 1)
        except ValueError:
            errors.append(f"manifest line {lineno}: malformed")
            continue
        rel = rel[2:] if rel.startswith("./") else rel
        target = REFERENCE / rel
        if not target.is_file():
            errors.append(f"manifest file missing: reference/nura/{rel}")
            continue
        digest = sha256_file(target)
        if digest != expected:
            errors.append(f"reference hash mismatch: reference/nura/{rel}")
        entries += 1

    expected_entries = lock["reference"]["local_tree_manifest_entries"]
    if entries != expected_entries:
        errors.append(f"manifest entries: {entries} != {expected_entries}")
    if actual_hash != lock["reference"]["local_tree_manifest_sha256"]:
        pass  # already recorded above
    return errors


def list_reference_patches() -> list[str]:
    patch_dir = REFERENCE / "pmaports-patches"
    return sorted(p.name for p in patch_dir.glob("*.patch"))


def check_locks(lock: dict) -> list[str]:
    errors: list[str] = []
    selected = lock["pmaports"]["selected"]
    series = selected["nura_patch_series"]
    patches = list_reference_patches()
    if series["failed"] != 0:
        errors.append("selected Nura series is not clean")
    if len(patches) != series["applied"]:
        errors.append(f"reference pmaports patch count {len(patches)} != {series['applied']}")
    if patches and patches[-1] != series["last_patch"]:
        errors.append(f"last patch mismatch: {patches[-1]} != {series['last_patch']}")
    if selected["upstream_commit"] not in selected["id"]:
        errors.append("selected pmaports id does not contain its upstream commit")
    for candidate in lock["pmaports"]["rejected"]:
        if "upstream_commit" in candidate and candidate["upstream_commit"] not in candidate["id"]:
            errors.append(f"rejected pmaports id mismatch: {candidate['id']}")
    for base in lock["base_candidates"]:
        for key in ("id", "suite", "architecture"):
            if not base.get(key):
                errors.append(f"base candidate missing {key}: {base}")
    return errors


def check_components() -> list[str]:
    errors: list[str] = []
    if not COMPONENTS.is_file():
        return ["config/components.lock.json missing"]
    data = json.loads(COMPONENTS.read_text(encoding="utf-8"))
    manifest_name = data["derived_from"]["applied_manifest"]
    manifest_path = ROOT / manifest_name
    if not manifest_path.is_file():
        return [f"post-apply manifest missing: {manifest_name}"]
    digest = sha256_file(manifest_path)
    if digest != data["derived_from"]["applied_manifest_sha256"]:
        errors.append("post-apply manifest hash mismatch")
    lines = [ln for ln in manifest_path.read_text(encoding="utf-8").splitlines() if ln.strip()]
    if len(lines) != data["derived_from"]["applied_manifest_entries"]:
        errors.append("post-apply manifest entry count mismatch")
    known = {ln.split("  ", 1)[0] for ln in lines}
    for component in data["components"]:
        for key in ("id", "kind", "distro_action"):
            if not component.get(key):
                errors.append(f"component missing {key}: {component}")
        apkbuild_hash = component.get("apkbuild_sha256")
        if apkbuild_hash and apkbuild_hash not in known:
            errors.append(f"{component['id']}: APKBUILD hash not in post-apply manifest")
    if not any(c["id"] == "modemmanager" for c in data["components"]):
        errors.append("components.lock.json has no modemmanager entry")
    return errors


def check_local_inputs(lock: dict) -> tuple[list[str], list[str]]:
    """Verify archives that are present in the repository root (local mode)."""
    problems: list[str] = []
    checked: list[str] = []

    def candidates(node):
        if isinstance(node, dict):
            if "local_archive" in node and "local_archive_sha256" in node:
                yield node["local_archive"], node["local_archive_sha256"], False
            if "local_file" in node and "sha256" in node:
                yield node["local_file"], node["sha256"], True
            for value in node.values():
                yield from candidates(value)
        elif isinstance(node, list):
            for value in node:
                yield from candidates(value)

    for name, expected, is_negative in candidates(lock):
        path = ROOT / name
        if not path.is_file():
            # Optional: only the Windows authoring machine has the large inputs.
            continue
        digest = sha256_file(path)
        if is_negative:
            # The exact mismatching copy is recorded as unusable; absence of
            # the exact bad copy is fine.  Report but do not fail on it.
            checked.append(f"negative-reference {name}: {'matches recorded corrupt hash' if digest == expected else 'not the recorded copy'}")
            continue
        if digest != expected:
            problems.append(f"local input hash mismatch: {name}")
        else:
            checked.append(f"ok {name}")
    return problems, checked


def check_keyring(lock: dict) -> list[str]:
    errors: list[str] = []
    item = lock.get("ubuntu_archive_keyring")
    if not item:
        return errors
    path = ROOT / item["file"]
    if not path.is_file():
        return [f"Ubuntu archive keyring missing: {item['file']}"]
    if sha256_file(path) != item["sha256"]:
        errors.append("Ubuntu archive keyring hash mismatch")
    return errors


def check_base_decision(lock: dict) -> list[str]:
    path = ROOT / "config" / "base.lock.json"
    if not path.is_file():
        return ["config/base.lock.json missing"]
    data = json.loads(path.read_text(encoding="utf-8"))
    known = {b["id"] for b in lock.get("base_candidates", [])}
    errors: list[str] = []
    if data.get("selected_candidate") not in known:
        errors.append("base.lock selected candidate is not a P1 candidate")
    fallback = data.get("fallback", {}).get("candidate")
    if fallback not in known:
        errors.append("base.lock fallback candidate is not a P1 candidate")
    for ev in data.get("evidence", []):
        if not (ROOT / ev).is_file():
            errors.append(f"base.lock evidence missing: {ev}")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--local-inputs", action="store_true", help="also hash large archives in the repo root")
    args = parser.parse_args()

    lock = json.loads(LOCK.read_text(encoding="utf-8"))
    errors = (
        check_reference(lock)
        + check_locks(lock)
        + check_components()
        + check_keyring(lock)
        + check_base_decision(lock)
    )
    print(f"reference files checked: {lock['reference']['local_tree_manifest_entries']}")
    print(f"reference manifest sha256: {lock['reference']['local_tree_manifest_sha256']}")
    print(f"pmaports patches: {len(list_reference_patches())} (last: {list_reference_patches()[-1]})")
    print(f"base candidates: {', '.join(b['id'] for b in lock['base_candidates'])}")
    if args.local_inputs:
        problems, checked = check_local_inputs(lock)
        errors += problems
        for line in checked:
            print(line)

    if errors:
        print(f"FAILED: {len(errors)} error(s)")
        for e in errors:
            print(" -", e)
        return 1
    print("OK: repository metadata and reference manifest are consistent")
    return 0


if __name__ == "__main__":
    sys.exit(main())
