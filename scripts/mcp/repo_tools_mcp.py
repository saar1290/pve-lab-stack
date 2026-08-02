#!/usr/bin/env python3
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional


def write_message(payload: Dict[str, Any]) -> None:
    body = json.dumps(payload, separators=(",", ":")).encode("utf-8")
    header = f"Content-Length: {len(body)}\r\n\r\n".encode("ascii")
    sys.stdout.buffer.write(header)
    sys.stdout.buffer.write(body)
    sys.stdout.buffer.flush()


def read_message() -> Optional[Dict[str, Any]]:
    content_length = None

    while True:
        line = sys.stdin.buffer.readline()
        if not line:
            return None
        if line in (b"\r\n", b"\n"):
            break

        try:
            header = line.decode("ascii").strip()
        except UnicodeDecodeError:
            continue

        if header.lower().startswith("content-length:"):
            _, value = header.split(":", 1)
            content_length = int(value.strip())

    if content_length is None:
        return None

    body = sys.stdin.buffer.read(content_length)
    if not body:
        return None

    return json.loads(body.decode("utf-8"))


def safe_cwd(repo_root: Path, requested: Optional[str]) -> Path:
    if not requested:
        return repo_root

    candidate = Path(requested)
    if not candidate.is_absolute():
        candidate = repo_root / candidate

    resolved = candidate.resolve()
    root_resolved = repo_root.resolve()

    if not str(resolved).startswith(str(root_resolved)):
        raise ValueError("cwd must stay inside repository root")
    if not resolved.exists() or not resolved.is_dir():
        raise ValueError("cwd does not exist or is not a directory")

    return resolved


def run_process(command: List[str], cwd: Path, timeout_seconds: int, stdin_text: Optional[str] = None) -> Dict[str, Any]:
    try:
        proc = subprocess.run(
            command,
            cwd=str(cwd),
            input=stdin_text,
            capture_output=True,
            text=True,
            timeout=timeout_seconds,
            check=False,
        )
        return {
            "ok": proc.returncode == 0,
            "exitCode": proc.returncode,
            "stdout": proc.stdout,
            "stderr": proc.stderr,
            "command": command,
            "cwd": str(cwd),
        }
    except FileNotFoundError as exc:
        return {
            "ok": False,
            "exitCode": 127,
            "stdout": "",
            "stderr": str(exc),
            "command": command,
            "cwd": str(cwd),
        }
    except subprocess.TimeoutExpired as exc:
        return {
            "ok": False,
            "exitCode": 124,
            "stdout": exc.stdout or "",
            "stderr": (exc.stderr or "") + f"\nTimed out after {timeout_seconds}s",
            "command": command,
            "cwd": str(cwd),
        }


def markdown_check(repo_root: Path, path_value: str, max_line_length: int) -> Dict[str, Any]:
    file_path = Path(path_value)
    if not file_path.is_absolute():
        file_path = repo_root / file_path

    file_path = file_path.resolve()
    root_resolved = repo_root.resolve()
    if not str(file_path).startswith(str(root_resolved)):
        raise ValueError("path must stay inside repository root")
    if not file_path.exists() or not file_path.is_file():
        raise ValueError("markdown file does not exist")

    lines = file_path.read_text(encoding="utf-8", errors="replace").splitlines()

    findings: List[str] = []
    last_heading_level = 0

    for i, line in enumerate(lines, start=1):
        if line.endswith(" "):
            findings.append(f"L{i}: trailing whitespace")
        if "\t" in line:
            findings.append(f"L{i}: tab character found")
        if len(line) > max_line_length:
            findings.append(f"L{i}: line length {len(line)} exceeds {max_line_length}")

        stripped = line.lstrip()
        if stripped.startswith("#"):
            level = len(stripped) - len(stripped.lstrip("#"))
            if level > 0 and len(stripped) > level and stripped[level] == " ":
                if last_heading_level and level > last_heading_level + 1:
                    findings.append(
                        f"L{i}: heading level jumps from H{last_heading_level} to H{level}"
                    )
                last_heading_level = level

    return {
        "ok": len(findings) == 0,
        "file": str(file_path),
        "findings": findings,
        "summary": "No issues found" if not findings else f"{len(findings)} issue(s) found",
    }


def tool_defs(enabled: Dict[str, bool]) -> List[Dict[str, Any]]:
    tools: List[Dict[str, Any]] = []

    if enabled["bash"]:
        tools.append(
            {
                "name": "bash_exec",
                "description": "Run a bash command in the repository context.",
                "inputSchema": {
                    "type": "object",
                    "properties": {
                        "command": {"type": "string"},
                        "cwd": {"type": "string"},
                        "timeoutSeconds": {"type": "integer", "minimum": 1, "maximum": 1800, "default": 120},
                    },
                    "required": ["command"],
                },
            }
        )

    if enabled["powershell"]:
        tools.append(
            {
                "name": "powershell_exec",
                "description": "Run a PowerShell command in the repository context.",
                "inputSchema": {
                    "type": "object",
                    "properties": {
                        "command": {"type": "string"},
                        "cwd": {"type": "string"},
                        "timeoutSeconds": {"type": "integer", "minimum": 1, "maximum": 1800, "default": 120},
                    },
                    "required": ["command"],
                },
            }
        )

    if enabled["terraform"]:
        tools.append(
            {
                "name": "terraform_exec",
                "description": "Run a Terraform command with argument list.",
                "inputSchema": {
                    "type": "object",
                    "properties": {
                        "args": {
                            "type": "array",
                            "items": {"type": "string"},
                            "description": "Example: [\"plan\",\"-out=tfplan\"]",
                        },
                        "cwd": {"type": "string"},
                        "timeoutSeconds": {"type": "integer", "minimum": 1, "maximum": 3600, "default": 300},
                        "stdin": {"type": "string"},
                    },
                    "required": ["args"],
                },
            }
        )

    if enabled["markdown"]:
        tools.append(
            {
                "name": "markdown_check",
                "description": "Basic markdown quality checks for a file path.",
                "inputSchema": {
                    "type": "object",
                    "properties": {
                        "path": {"type": "string"},
                        "maxLineLength": {"type": "integer", "minimum": 40, "maximum": 500, "default": 120},
                    },
                    "required": ["path"],
                },
            }
        )

    return tools


def make_enabled(toolset: str) -> Dict[str, bool]:
    base = {"bash": False, "powershell": False, "terraform": False, "markdown": False}
    if toolset == "all":
        for key in base:
            base[key] = True
        return base

    base[toolset] = True
    return base


def result_payload(result: Dict[str, Any], is_error: bool = False) -> Dict[str, Any]:
    return {
        "content": [{"type": "text", "text": json.dumps(result, indent=2)}],
        "isError": is_error,
    }


def handle_call(repo_root: Path, enabled: Dict[str, bool], params: Dict[str, Any]) -> Dict[str, Any]:
    name = params.get("name")
    arguments = params.get("arguments", {})

    if name == "bash_exec" and enabled["bash"]:
        cwd = safe_cwd(repo_root, arguments.get("cwd"))
        timeout_seconds = int(arguments.get("timeoutSeconds", 120))
        result = run_process(["bash", "-lc", arguments["command"]], cwd, timeout_seconds)
        return result_payload(result, is_error=not result["ok"])

    if name == "powershell_exec" and enabled["powershell"]:
        cwd = safe_cwd(repo_root, arguments.get("cwd"))
        timeout_seconds = int(arguments.get("timeoutSeconds", 120))
        result = run_process(["pwsh", "-NoProfile", "-Command", arguments["command"]], cwd, timeout_seconds)
        return result_payload(result, is_error=not result["ok"])

    if name == "terraform_exec" and enabled["terraform"]:
        cwd = safe_cwd(repo_root, arguments.get("cwd"))
        timeout_seconds = int(arguments.get("timeoutSeconds", 300))
        args = arguments.get("args", [])
        if not isinstance(args, list):
            raise ValueError("args must be an array of strings")
        command = ["terraform"] + [str(x) for x in args]
        result = run_process(command, cwd, timeout_seconds, stdin_text=arguments.get("stdin"))
        return result_payload(result, is_error=not result["ok"])

    if name == "markdown_check" and enabled["markdown"]:
        max_len = int(arguments.get("maxLineLength", 120))
        result = markdown_check(repo_root, arguments["path"], max_len)
        return result_payload(result, is_error=not result["ok"])

    raise ValueError(f"Unknown or disabled tool: {name}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Repository MCP tools server")
    parser.add_argument(
        "--toolset",
        choices=["all", "bash", "powershell", "terraform", "markdown"],
        default="all",
    )
    parser.add_argument(
        "--repo-root",
        default=os.environ.get("MCP_REPO_ROOT", "."),
        help="Repository root path for tool execution",
    )
    args = parser.parse_args()

    repo_root = Path(args.repo_root).resolve()
    enabled = make_enabled(args.toolset)

    while True:
        msg = read_message()
        if msg is None:
            break

        method = msg.get("method")
        msg_id = msg.get("id")
        params = msg.get("params", {})

        if method == "initialize":
            response = {
                "jsonrpc": "2.0",
                "id": msg_id,
                "result": {
                    "protocolVersion": "2025-03-26",
                    "serverInfo": {"name": "repo-tools-mcp", "version": "1.0.0"},
                    "capabilities": {"tools": {}},
                },
            }
            write_message(response)
            continue

        if method == "notifications/initialized":
            continue

        if method == "tools/list":
            response = {
                "jsonrpc": "2.0",
                "id": msg_id,
                "result": {
                    "tools": tool_defs(enabled),
                },
            }
            write_message(response)
            continue

        if method == "tools/call":
            try:
                result = handle_call(repo_root, enabled, params)
                response = {"jsonrpc": "2.0", "id": msg_id, "result": result}
            except Exception as exc:
                response = {
                    "jsonrpc": "2.0",
                    "id": msg_id,
                    "result": result_payload({"error": str(exc)}, is_error=True),
                }
            write_message(response)
            continue

        if msg_id is not None:
            response = {
                "jsonrpc": "2.0",
                "id": msg_id,
                "error": {"code": -32601, "message": f"Method not found: {method}"},
            }
            write_message(response)


if __name__ == "__main__":
    main()
