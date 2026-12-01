"""Smoke-test the sibling source-controlled CSI MCP from this workspace."""
import asyncio
import os
from pathlib import Path

from mcp import Client, StdioServerParameters


REPOSITORY = Path(__file__).resolve().parents[2] / "csi-fem-assistant"
PYTHON = REPOSITORY / ".venv" / "Scripts" / "python.exe"


async def verify():
    if not PYTHON.is_file():
        raise FileNotFoundError(PYTHON)
    parameters = StdioServerParameters(
        command=str(PYTHON),
        args=["-m", "csi_fem_assistant.mcp_server"],
        env={**os.environ, "PYTHONPATH": str(REPOSITORY)},
    )
    async with Client(parameters) as client:
        tools = {tool.name for tool in (await client.list_tools()).tools}
        if "csi_get_system_status" not in tools or "csi_list_sessions" not in tools:
            raise RuntimeError("Required CSI MCP tools were not registered")
        response = await client.call_tool("csi_get_system_status", {})
        status = response.structured_content
        if status.get("mcp_server_version") != "0.14.0":
            raise RuntimeError(f"Unexpected CSI MCP status: {status!r}; error={response.is_error}")
        print(f"CSI_MCP=PASS version={status['mcp_server_version']} tools={len(tools)}")


if __name__ == "__main__":
    asyncio.run(verify())
