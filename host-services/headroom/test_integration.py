"""Run inside the derived image with its packaged supervisor and adapter. Uses a mock LLM; makes no model API calls."""
import asyncio
import json
import os
import re
import subprocess
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer

from mcp import ClientSession
from mcp.client.streamable_http import create_mcp_http_client, streamable_http_client


captured = []
# Content block lists the mock model returns for the next Messages requests, in order.
scripted_replies = []


def message_events(content, stop_reason):
    """Return the server-sent events with which Anthropic streams a message.

    content is the list of finished content blocks. stop_reason is the reason the
    closing message_delta event reports, such as "tool_use".
    """
    events = [{"type": "message_start", "message": {
        "id": "msg_test", "type": "message", "role": "assistant", "model": "claude", "content": [],
        "stop_reason": None, "usage": {"input_tokens": 1, "output_tokens": 1}}}]
    for index, block in enumerate(content):
        start, deltas = dict(block), []
        if block["type"] in ("tool_use", "server_tool_use"):
            start["input"] = {}
            deltas = [{"type": "input_json_delta", "partial_json": json.dumps(block["input"])}]
        elif block["type"] == "text":
            start["text"] = ""
            deltas = [{"type": "text_delta", "text": block["text"]}]
        elif block["type"] == "thinking":
            start.update(thinking="", signature="")
            deltas = [{"type": "thinking_delta", "thinking": block["thinking"]},
                      {"type": "signature_delta", "signature": block["signature"]}]
        events.append({"type": "content_block_start", "index": index, "content_block": start})
        events += [{"type": "content_block_delta", "index": index, "delta": delta} for delta in deltas]
        events.append({"type": "content_block_stop", "index": index})
    events += [{"type": "message_delta", "delta": {"stop_reason": stop_reason}, "usage": {"output_tokens": 1}},
               {"type": "message_stop"}]
    return "".join(f"event: {event['type']}\ndata: {json.dumps(event)}\n\n" for event in events).encode()


class Upstream(BaseHTTPRequestHandler):
    def do_POST(self):
        captured.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
        if self.path.endswith("/messages") and scripted_replies:
            content = scripted_replies.pop(0)
            stop_reason = "tool_use" if any(block["type"] == "tool_use" for block in content) else "end_turn"
            streaming = captured[-1].get("stream")
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream" if streaming else "application/json")
            self.end_headers()
            self.wfile.write(message_events(content, stop_reason) if streaming else json.dumps(
                {"id": "msg_test", "type": "message", "role": "assistant", "model": "claude", "content": content,
                 "stop_reason": stop_reason, "usage": {"input_tokens": 1, "output_tokens": 1}}).encode())
            return
        if self.path.endswith("/messages"):
            response = {"id": "msg_test", "type": "message", "role": "assistant", "model": "claude",
                        "content": [{"type": "text", "text": "ok"}], "stop_reason": "end_turn",
                        "usage": {"input_tokens": 1, "output_tokens": 1}}
        else:
            response = {"id": "resp_test", "object": "response", "status": "completed",
                        "output": [], "usage": {"input_tokens": 1, "output_tokens": 1,
                                                 "total_tokens": 2}}
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps(response).encode())

    def log_message(self, *_):
        pass


def assert_data_preserved(sent, original, label):
    """Assert an excluded tool's output kept all its data and has no retrieval marker.

    Headroom 0.46 still applies lossless folds to excluded tools, such as JSON
    whitespace minification, so equality is checked on parsed JSON when possible.
    """
    assert "<<ccr:" not in sent and "hash=" not in sent, label
    try:
        assert json.loads(sent) == json.loads(original), label
    except json.JSONDecodeError:
        assert sent == original, label


# Coder registers the bridge under MCP slug "mcp", so chatd advertises this name.
RETRIEVE_TOOL = "mcp__headroom__headroom_retrieve"


def post(body, path="/v1/responses", headers=None):
    request = urllib.request.Request(
        "http://127.0.0.1:18788" + path, data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json",
                 **(headers or {"Authorization": "Bearer test-only"})})
    with urllib.request.urlopen(request, timeout=30) as response:
        response.read()
    return captured[-1]


def payload(name, content, kind="function_call", stream=False):
    call = {"type": kind, "call_id": "call_test", "name": name}
    call["input" if kind == "custom_tool_call" else "arguments"] = "{}"
    return {"model": "gpt-4.1", "stream": stream,
            "input": [{"role": "user", "content": "Summarize the tool results"}, call,
                      {"type": kind + "_output", "call_id": "call_test", "output": content}],
            "tools": [{"type": "function", "name": RETRIEVE_TOOL,
                       "parameters": {"type": "object", "properties": {"hash": {"type": "string"}}}}]}


def anthropic_payload(name, content):
    """Return a Messages request shaped like Coder's fantasy client sends it."""
    return {"model": "claude-sonnet-4-5", "max_tokens": 100,
            "messages": [{"role": "user", "content": [{"type": "text", "text": "Summarize the tool results"}]},
                         {"role": "assistant", "content": [{"type": "tool_use", "id": "toolu_test", "name": name, "input": {}}]},
                         {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "toolu_test",
                                                       "content": [{"type": "text", "text": content}]}]}],
            "tools": [{"name": name, "input_schema": {"type": "object"}},
                      {"name": RETRIEVE_TOOL, "input_schema": {"type": "object", "properties": {"hash": {"type": "string"}}}}]}


def without_retrieve_tool(body):
    """Return body as Coder sends it while the Headroom MCP tool is deferred, so not declared."""
    return dict(body, tools=[tool for tool in body["tools"] if tool["name"] != RETRIEVE_TOOL])


def stream_blocks(body, headers):
    """Post a streaming Messages request and return the content blocks that start in the reply."""
    request = urllib.request.Request(
        "http://127.0.0.1:18788/v1/messages", data=json.dumps(dict(body, stream=True)).encode(),
        headers={"Content-Type": "application/json", **headers})
    with urllib.request.urlopen(request, timeout=30) as response:
        lines = response.read().decode().splitlines()
    events = [json.loads(line[5:]) for line in lines if line.startswith("data:")]
    return [event["content_block"] for event in events if event["type"] == "content_block_start"]


async def retrieve(hash_key):
    http_client = create_mcp_http_client(headers={"Authorization": "Bearer " + os.environ["HEADROOM_MCP_SECRET"]})
    async with http_client, streamable_http_client("http://127.0.0.1:8788/mcp", http_client=http_client) as (read, write, *_):
        async with ClientSession(read, write) as session:
            await session.initialize()
            tools = await session.list_tools()
            assert [tool.name for tool in tools.tools] == ["headroom__headroom_retrieve"]
            assert tools.tools[0].annotations.read_only_hint
            missing = await session.call_tool("headroom__headroom_retrieve", {"hash": "000000000000"})
            assert missing.is_error, missing
            rejected = await session.call_tool("headroom__headroom_retrieve", {})
            assert rejected.is_error, rejected
            queried = await session.call_tool("headroom__headroom_retrieve", {"hash": hash_key, "query": "Build"})
            assert not queried.is_error, queried
            result = await session.call_tool("headroom__headroom_retrieve", {"hash": hash_key})
            assert not result.is_error, result
            return json.loads(result.content[0].text)


def main():
    mock = HTTPServer(("127.0.0.1", 18789), Upstream)
    threading.Thread(target=mock.serve_forever, daemon=True).start()
    env = dict(os.environ, OPENAI_TARGET_API_URL="http://127.0.0.1:18789",
               ANTHROPIC_TARGET_API_URL="http://127.0.0.1:18789")
    with open("/tmp/headroom-integration.log", "w") as log:
        proxy = subprocess.Popen([
            "python", "/opt/headroom/docker-entrypoint.py", "--host", "127.0.0.1", "--port", "18788",
            "--disable-kompress", "--no-rate-limit"],
            env=dict(env, HEADROOM_PROXY_URL="http://127.0.0.1:18788"), stdout=log, stderr=log)
        try:
            for _ in range(120):
                try:
                    urllib.request.urlopen("http://127.0.0.1:18788/readyz", timeout=1)
                    urllib.request.urlopen("http://127.0.0.1:8788/healthz", timeout=1)
                    break
                except OSError:
                    time.sleep(.25)
            else:
                raise AssertionError("Proxy failed to become ready")

            # Authentication is checked before JSON-RPC dispatch, including GET/DELETE.
            for token in (None, "Bearer wrong"):
                for method in ("GET", "POST", "DELETE", "OPTIONS"):
                    for operation in ("initialize", "tools/list", "tools/call"):
                        headers = {"Content-Type": "application/json"}
                        if token:
                            headers["Authorization"] = token
                        request = urllib.request.Request("http://127.0.0.1:8788/mcp",
                            data=json.dumps({"jsonrpc": "2.0", "id": 1, "method": operation}).encode(),
                            headers=headers, method=method)
                        try:
                            urllib.request.urlopen(request)
                            raise AssertionError("Unauthorized MCP request accepted")
                        except urllib.error.HTTPError as error:
                            assert error.code == 401, error
            for path in ("/v1/retrieve", "/v1/retrieve/stats", "/v1/retrieve/abc", "/v1/retrieve/tool_call"):
                for method in ("GET", "POST"):
                    request = urllib.request.Request("http://127.0.0.1:8788" + path, method=method)
                    try:
                        urllib.request.urlopen(request)
                        raise AssertionError("Retrieval deny backend accepted request")
                    except urllib.error.HTTPError as error:
                        assert error.code == 404, error
            print("PASS: absent/wrong bearer rejected for every MCP operation/method; REST deny backend", flush=True)

            report = json.dumps({"report": "Subagent evidence with file paths and findings. " * 200})
            exclusions = [name.strip() for name in os.environ["HEADROOM_EXCLUDE_TOOLS"].split(",")]
            for name in exclusions:
                for kind in ("function_call",):
                    body = payload(name, report, kind)
                    forwarded = post(body)
                    assert forwarded["input"][:-1] == body["input"][:-1], (name, kind)
                    assert_data_preserved(forwarded["input"][-1]["output"], report, (name, kind))
                    assert forwarded["tools"] == body["tools"], "Phantom tool injected"
            print(f"PASS: {len(exclusions)} excluded tools kept their data with no retrieval marker", flush=True)

            for size in (408, 16384):
                for stream in (False, True):
                    body = payload("wait_agent", (report * 3)[:size], stream=stream)
                    assert_data_preserved(post(body)["input"][-1]["output"], (report * 3)[:size], (size, stream))
            print("PASS: streaming and nonstreaming agent reports preserved", flush=True)

            original = json.dumps([{"id": i, "status": "ok", "details": "Build evidence. " * 50}
                                   for i in range(100)])
            body = payload("execute", original)
            forwarded = post(body)
            compressed = forwarded["input"][-1]["output"]
            assert len(compressed) < len(original), "Ordinary tool compression is disabled"
            assert forwarded["tools"] == body["tools"], "Phantom tool injected"
            hashes = re.findall(r"<<ccr:([a-f0-9]+)|hash=([a-f0-9]+)", compressed)
            assert hashes, "Expected a retrievable compression marker"
            hash_key = next(a or b for a, b in hashes)
            with urllib.request.urlopen("http://127.0.0.1:18788/v1/retrieve/" + hash_key, timeout=10) as response:
                direct = json.load(response)
                print("PASS: proxy HTTP retrieval", sorted(direct), flush=True)
            # A marker may refer to a nested field or the full original payload.
            recovered = asyncio.run(retrieve(hash_key))
            content = recovered.get("original_content", recovered.get("content"))
            assert content, recovered
            assert json.loads(content) == json.loads(original), "Retrieved original differs"
            body = payload(RETRIEVE_TOOL, json.dumps(recovered))
            assert_data_preserved(post(body)["input"][-1]["output"], json.dumps(recovered), "retrieve")
            print(f"PASS: ordinary output compressed {len(original)} -> {len(compressed)} bytes; "
                  "MCP recovered proxy content and its result stayed intact", flush=True)

            # Coder's Anthropic client always sends tool_result content as a list of
            # text blocks; 0.27.0 skipped that shape, so Claude got no compression.
            anthropic_headers = {"x-api-key": "test-only", "anthropic-version": "2023-06-01"}
            for name, should_compress in (("execute", True), ("read_memory", False)):
                body = anthropic_payload(name, original)
                forwarded = post(body, "/v1/messages", anthropic_headers)
                sent = forwarded["messages"][-1]["content"][0]["content"]
                sent_text = sent if isinstance(sent, str) else "".join(b.get("text", "") for b in sent)
                if should_compress:
                    assert "<<ccr:" in sent_text and len(sent_text) < len(original), (name, len(sent_text))
                else:
                    assert_data_preserved(sent_text, original, name)
                assert sorted(t["name"] for t in forwarded["tools"]) == sorted(t["name"] for t in body["tools"]), \
                    "Phantom tool injected on the Anthropic route"
            print("PASS: Anthropic list-form tool results compressed, read_memory excluded, no phantom tool", flush=True)

            # Coder hides MCP tools until the agent searches for them, so a request can
            # hold markers without declaring the retrieval tool. Headroom must still
            # compress, and must not declare a tool that Coder does not know.
            body = without_retrieve_tool(payload("execute", original))
            forwarded = post(body)
            assert re.search(r"<<ccr:|hash=", forwarded["input"][-1]["output"]), "Responses output not compressed"
            assert forwarded.get("tools", []) == body["tools"], "Phantom tool injected on the Responses route"
            body = without_retrieve_tool(anthropic_payload("execute", original))
            forwarded = post(body, "/v1/messages", anthropic_headers)
            sent_text = json.dumps(forwarded["messages"][-1]["content"])
            marker = re.search(r"<<ccr:([a-f0-9]+)", sent_text)
            assert marker, "Anthropic output not compressed"
            assert [tool["name"] for tool in forwarded["tools"]] == ["execute"], \
                "Phantom tool injected on the Anthropic route"
            print("PASS: output still compressed, and no tool added, while Coder defers the Headroom MCP tool", flush=True)

            # Claude can search the web and retrieve in one reply. If Headroom answers the
            # retrieval itself, it returns only the continuation: a search result without
            # its search call. Coder then refuses to continue the chat.
            search_id = "srvtoolu_test"
            search_call = {"type": "server_tool_use", "id": search_id, "name": "web_search", "input": {"query": "node"}}
            search_result = {"type": "web_search_tool_result", "tool_use_id": search_id, "content": [
                {"type": "web_search_result", "url": "https://example.com", "title": "Node", "encrypted_content": "abc"}]}
            for tool_name in ("headroom_retrieve", RETRIEVE_TOOL):
                for request_body in (body, anthropic_payload("execute", original)):
                    first_reply = [
                        {"type": "thinking", "thinking": "Search and retrieve.", "signature": "signed"}, search_call,
                        {"type": "tool_use", "id": "toolu_retrieve", "name": tool_name, "input": {"hash": marker[1]}}]
                    scripted_replies[:] = [first_reply, [search_result, {"type": "text", "text": "Done."}]]
                    requests_before = len(captured)
                    blocks = stream_blocks(request_body, anthropic_headers)
                    assert [block["type"] for block in blocks] == [block["type"] for block in first_reply], \
                        (tool_name, blocks)
                    assert blocks[-1]["name"] == tool_name, blocks
                    assert len(captured) == requests_before + 1, "Headroom sent its own continuation request"
            scripted_replies.clear()
            print("PASS: a web search and a retrieval in one reply reach the client unchanged", flush=True)
        finally:
            proxy.terminate()
            proxy.wait(timeout=15)
            mock.shutdown()


if __name__ == "__main__":
    main()
