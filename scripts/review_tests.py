#!/usr/bin/env python3
"""Run the real core suite and compile the app without SwiftPM's build service.

If SwiftPM build-service IPC is unavailable, use the installed Command Line
Tools and Swift Testing directly.
No toolchain installation, global configuration, or network access is needed.
"""
from pathlib import Path
import os
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
TOOLS = Path("/Library/Developer/CommandLineTools")
FRAMEWORKS = TOOLS / "Library/Developer/Frameworks"
LIBRARIES = TOOLS / "Library/Developer/usr/lib"
SWIFTC = TOOLS / "usr/bin/swiftc"
SDK = TOOLS / "SDKs/MacOSX.sdk"
RUNNER = """
import Foundation
import Testing
@main struct ReviewTestRunner {
    static func main() async {
        exit(await Testing.__swiftPMEntryPoint(passing: nil))
    }
}
"""

def run(command):
    subprocess.run([str(part) for part in command], check=True, timeout=240)

def main():
    core = sorted((ROOT / "Sources/CursorRingCore").glob("*.swift"))
    tests = sorted((ROOT / "Tests/CursorRingCoreTests").glob("*.swift"))
    app = sorted((ROOT / "Sources/CursorRing").glob("*.swift"))
    if not all((core, tests, app)):
        raise RuntimeError("Core sources, tests, and app sources are all required")
    if not (FRAMEWORKS / "Testing.framework").is_dir():
        raise RuntimeError("Swift 6 Command Line Tools with Swift Testing are required")
    with tempfile.TemporaryDirectory(prefix="cursor-ring-review-") as directory:
        work = Path(directory)
        runner = work / "Runner.swift"
        runner.write_text(RUNNER)
        common = [SWIFTC, "-sdk", SDK, "-swift-version", "5", "-module-cache-path", work / "cache"]
        binary = work / "core-tests"
        run([*common, "-parse-as-library", "-module-name", "CursorRingCore", "-D", "REVIEW_RUNNER",
             "-F", FRAMEWORKS, "-framework", "Testing", "-Xlinker", "-rpath", "-Xlinker", FRAMEWORKS,
             "-Xlinker", "-rpath", "-Xlinker", LIBRARIES,
             "-plugin-path", TOOLS / "usr/lib/swift/host/plugins/testing",
             "-o", binary, runner, *core, *tests])
        tested = subprocess.run([str(binary)], check=True, capture_output=True, text=True, timeout=240)
        output = tested.stdout + tested.stderr
        print(output, end="")
        summary = re.search(r"Test run with ([0-9]+) tests?\b.*passed", output)
        if summary is None or int(summary.group(1)) < 15:
            raise RuntimeError("The complete core suite must run at least 15 tests; an empty or partial run cannot approve this app")
        run([*common, "-emit-library", "-emit-module", "-module-name", "CursorRingCore",
             "-emit-module-path", work / "CursorRingCore.swiftmodule",
             "-o", work / "libCursorRingCore.dylib", *core])
        run([*common, "-I", work, "-L", work, "-lCursorRingCore", "-o", work / "CursorRing", *app])
        print("Core tests passed and the complete Mac app compiled.")

if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print(f"review_tests: {error}", file=sys.stderr)
        sys.exit(1)
