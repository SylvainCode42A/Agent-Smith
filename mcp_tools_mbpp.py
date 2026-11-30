"""MCP server exposing the MBPP tools.

Run with:  python mcp_tools_mbpp.py          (stdio transport)
            python mcp_tools_mbpp.py --http   (streamable HTTP on :8000/mcp)
"""
import json
import subprocess
import sys
import tempfile
import os

from mcp.server.fastmcp import FastMCP

TIMEOUT_S = 10
MAX_OUTPUT_CHARS = 4000

mcp = FastMCP("mbpp-tools")

# Script executed by the child process.
# It reads {"code": ..., "tests": [...]} as JSON on stdin.
RUNNER = r'''
import json
import sys

payload = json.loads(sys.stdin.read())
namespace = {}

try:
    exec(payload["code"], namespace)
except BaseException as error:
    print(f"ERROR in solution: {type(error).__name__}: {error}")
    sys.exit(1)

failed = 0
for test in payload["tests"]:
    try:
        exec(test, namespace)
        print(f"PASS: {test}")
    except AssertionError:
        failed += 1
        print(f"FAIL: {test}")
    except BaseException as error:
        failed += 1
        print(f"FAIL: {test} -> {type(error).__name__}: {error}")

sys.exit(0 if failed == 0 else 1)
'''


def _truncate(text: str) -> str:
    """Cut text to MAX_OUTPUT_CHARS and say so explicitly."""
    if len(text) <= MAX_OUTPUT_CHARS:
        return text
    omitted = len(text) - MAX_OUTPUT_CHARS
    return (text[:MAX_OUTPUT_CHARS]
            + f"\n[output truncated: {omitted} chars omitted]")


@mcp.tool()
def run_tests(code: str, test_list: list[str]) -> str:
    """Run a candidate solution against assert statements.

    Args:
        code: Python source defining the solution (e.g. a function).
        test_list: assert statements, e.g. ["assert add(1, 2) == 3"].

    Returns:
        A JSON string {"success": bool, "output": str}. "output" has one
        PASS/FAIL line per assert.
    """
    payload = json.dumps({"code": code, "tests": test_list})
    with tempfile.TemporaryDirectory() as tmp_dir:
        try:
            proc = subprocess.run(
                [sys.executable, "-I", "-c", RUNNER],
                input=payload,
                capture_output=True,
                text=True,
                timeout=TIMEOUT_S,
                cwd=tmp_dir,
            )
        except subprocess.TimeoutExpired:
            return json.dumps({"success": False,
                               "output": f"Timeout after {TIMEOUT_S}s"})
    output = _truncate(proc.stdout + proc.stderr)
    return json.dumps({"success": proc.returncode == 0, "output": output})


@mcp.resource("mbpp://guide")
def guide() -> str:
    """How to solve an MBPP task with these tools."""
    return ("1. Write the function.\n"
            "2. Check it with run_tests(code, test_list).\n"
            "3. Fix it until success is true.\n"
            "4. Call final_answer(code).")


@mcp.prompt()
def solve_task(task: str) -> str:
    """Instruction to solve one MBPP task."""
    return (f"Solve this task in Python: {task}\n"
            "Test your function with run_tests before final_answer.")


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="MBPP MCP server")
    parser.add_argument("--http", action="store_true",
                        help="serve over streamable HTTP instead of stdio")
    parser.add_argument("--port", type=int, default=8000)
    args = parser.parse_args()

    if args.http:
        mcp.settings.port = args.port
        mcp.run(transport="streamable-http")    # → http://127.0.0.1:8000/mcp
    else:
        try:
            mcp.run()
        except Exception:
            os._exit(0)
