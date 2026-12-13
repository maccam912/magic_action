"""Check both games and export a versioned release for each revision in a push."""

import json
import os
import re
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path


def run(args, cwd):
    subprocess.run(args, cwd=cwd, check=True)


def godot(args, cwd, *, binary=None):
    env = os.environ.copy()
    for key in tuple(env):
        if key.startswith("GODOT_ANDROID_KEYSTORE_"):
            del env[key]
    result = subprocess.run(
        [binary or env.get("GODOT_BIN", "godot"), "--headless", *args],
        cwd=cwd,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        timeout=300,
        check=False,
    )
    print(result.stdout, end="", flush=True)
    if result.returncode or re.search(
        r"^(?:SCRIPT |SHADER )?ERROR:|^FATAL:", result.stdout, re.MULTILINE
    ):
        raise RuntimeError(f"Godot failed: {args}")


def check_project(checkout):
    run(["node", "docs/where-winter-goes/check-crossing.mjs"], checkout)
    godot(["--editor", "--import"], checkout)
    godot(["--quit-after", "10"], checkout)
    for test in sorted((checkout / "tests").rglob("*_test.gd")):
        godot(["--script", str(test.relative_to(checkout))], checkout)


def stamp_version(checkout, code):
    version = f"0.1.{code}"
    project = checkout / "project.godot"
    project_settings, count = re.subn(
        r'^config/version="[^"]+"$',
        f'config/version="{version}"',
        project.read_text(),
        flags=re.MULTILINE,
    )
    if count != 1:
        raise ValueError("Expected one config/version in project.godot")
    project.write_text(project_settings)

    presets = checkout / "export_presets.cfg"
    settings = presets.read_text()
    for pattern, replacement in (
        (r"^(version/code)=\d+$", str(code)),
        (r'^(version/name)="[^"]+"$', f'"{version}"'),
        (r'^(application/short_version)="[^"]+"$', f'"{version}"'),
        (r'^(application/version)="[^"]+"$', f'"{version}"'),
    ):
        settings, count = re.subn(
            pattern, rf"\g<1>={replacement}", settings, flags=re.MULTILINE
        )
        if count != 1:
            raise ValueError(f"Expected one export version setting matching {pattern}")
    # CI signs with apksigner in a separate step once the editor and tests exit.
    # Developer exports keep the signed setting in the original project.
    if "package/signed=true" not in settings:
        raise ValueError("Expected the Android signing option")
    presets.write_text(settings.replace("package/signed=true", "package/signed=false"))
    return version


def check_apk(apk, package_id, code, version):
    android_tools = Path(os.environ["ANDROID_HOME"]) / "build-tools" / "36.1.0"
    # Legacy aapt rejects the Vulkan feature flags in Mobile renderer APKs.
    badging = subprocess.check_output(
        [android_tools / "aapt2", "dump", "badging", apk], text=True
    )
    package = re.search(
        r"^package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'",
        badging,
        re.MULTILINE,
    )
    if not package or package.groups() != (package_id, str(code), version):
        raise RuntimeError(f"Unexpected Android package ID or version in {apk.name}")

    if "application-debuggable" in badging:
        raise RuntimeError(f"Release APK is debuggable: {apk.name}")


def package_winter(checkout, destination, code, version):
    study = checkout / "docs/where-winter-goes/the-last-ferry.html"
    apk = destination / "Where-Winter-Goes-Android.apk"
    run(["bash", "tools/winter-android/build.sh", str(code), version, apk], checkout)
    check_apk(apk, "com.maccam912.wherewintergoes", code, version)
    html = study.read_bytes()
    with zipfile.ZipFile(apk) as archive:
        if archive.read("assets/the-last-ferry.html") != html:
            raise RuntimeError("The Android and browser studies differ")
    (destination / "Where-Winter-Goes.html").write_bytes(html)


def make_release(checkout, destination, code):
    version = stamp_version(checkout, code)
    check_project(checkout)
    destination.mkdir()
    package_winter(checkout, destination, code, version)
    apk = destination / "Vesperwake-Android.apk"
    mac = destination / "Vesperwake-macOS.zip"
    linux = destination / "Vesperwake.x86_64"
    windows = destination / "Vesperwake.exe"
    for preset, file in (
        ("Android", apk),
        ("Linux", linux),
        ("Windows", windows),
        ("macOS", mac),
    ):
        godot(["--export-release", preset, file], checkout)
        if not file.is_file() or file.stat().st_size == 0:
            raise RuntimeError(f"Missing or empty {preset} export")
    check_apk(apk, "com.maccam912.vesperwake", code, version)

    linux.chmod(0o755)
    if sys.platform == "linux":
        godot(["--quit-after", "10"], destination, binary=linux)
    with zipfile.ZipFile(mac) as archive:
        if archive.testzip() or not any(
            ".app/Contents/MacOS/" in name and not name.endswith("/")
            for name in archive.namelist()
        ):
            raise RuntimeError("Invalid macOS app archive")
    with zipfile.ZipFile(
        destination / "Vesperwake-Windows-x64.zip", "w", zipfile.ZIP_DEFLATED
    ) as archive:
        archive.write(windows, windows.name)
    with tarfile.open(destination / "Vesperwake-Linux-x64.tar.gz", "w:gz") as archive:
        archive.add(linux, arcname=linux.name)
    linux.unlink()
    windows.unlink()


def pushed_revisions(workspace):
    head = os.environ["GITHUB_SHA"]
    if os.environ["GITHUB_EVENT_NAME"] != "push":
        return [head]
    event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
    before = event["before"]
    # A newly created branch can share years of history with another branch.
    # Only build commits unique to this branch on its first push.
    ref = os.environ["GITHUB_REF_NAME"]
    other_refs = subprocess.check_output(
        ["git", "for-each-ref", "--format=%(refname)", "refs/remotes/origin"],
        cwd=workspace,
        text=True,
    ).splitlines()
    ignored = {"refs/remotes/origin/HEAD", f"refs/remotes/origin/{ref}"}
    revisions = [
        head,
        "--not",
        "--tags=v*",
        *(r for r in other_refs if r not in ignored),
    ]
    if before != "0" * 40:
        if subprocess.run(
            ["git", "cat-file", "-e", before],
            cwd=workspace,
            capture_output=True,
            check=False,
        ).returncode:
            run(["git", "fetch", "--no-tags", "origin", before], workspace)
        revisions = [f"{before}..{head}"]
    return subprocess.check_output(
        ["git", "rev-list", "--topo-order", "--reverse", *revisions],
        cwd=workspace,
        text=True,
    ).splitlines() or [head]


def release_push(workspace):
    revisions = pushed_revisions(workspace)
    # Reserve 1,000 version codes per run. A rerun retains the same run number.
    base = int(os.environ["GITHUB_RUN_NUMBER"]) * 1000
    if len(revisions) > 1000 or not 0 < base <= 2_100_000_000 - len(revisions):
        raise ValueError("Push exceeded the release version numbering range")

    releases = workspace / "build" / "releases"
    releases.mkdir(parents=True, exist_ok=True)
    failed = False
    for position, sha in enumerate(revisions, start=1):
        code = base + position
        print(f"::group::Export v0.1.{code} ({sha})", flush=True)
        with tempfile.TemporaryDirectory(dir=os.environ["RUNNER_TEMP"]) as temp:
            checkout = Path(temp) / "checkout"
            package = Path(temp) / "package"
            try:
                subprocess.run(
                    ["git", "worktree", "add", "--detach", checkout, sha],
                    cwd=workspace,
                    env={**os.environ, "GIT_LFS_SKIP_SMUDGE": "1"},
                    check=True,
                )
                run(["git", "lfs", "pull", "origin"], checkout)
                run(["git", "lfs", "fsck"], checkout)
                make_release(checkout, package, code)
                package.rename(releases / f"{code}-{sha}")
            except (
                OSError,
                RuntimeError,
                ValueError,
                subprocess.SubprocessError,
            ) as error:
                print(f"::error::Export failed for {sha}: {error}", flush=True)
                failed = True
            finally:
                if checkout.exists():
                    run(["git", "worktree", "remove", "--force", checkout], workspace)
                print("::endgroup::", flush=True)
    return int(failed)


if __name__ == "__main__":
    if sys.argv[1:] == ["check"]:
        check_project(Path.cwd())
    elif sys.argv[1:] == ["release"]:
        sys.exit(release_push(Path.cwd()))
    else:
        sys.exit("Usage: build.py {check,release}")
