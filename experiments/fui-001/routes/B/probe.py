"""Against a local official Penpot MCP bridge. Requires an empty, connected test file to succeed."""
import json
import urllib.request
from urllib.error import HTTPError

ENDPOINT = "http://127.0.0.1:4401/mcp"
headers = {"Content-Type":"application/json", "Accept":"application/json, text/event-stream"}
def request(method,params,number=None):
    msg={"jsonrpc":"2.0","method":method,"params":params}
    if number is not None:msg["id"]=number
    req=urllib.request.Request(ENDPOINT, json.dumps(msg).encode(),headers)
    with urllib.request.urlopen(req,timeout=20) as res:
        if res.headers.get("mcp-session-id"):headers["mcp-session-id"]=res.headers["mcp-session-id"]
        raw=res.read().decode()
        for line in raw.splitlines():
            if line.startswith("data:"):return json.loads(line[5:].strip())
        return json.loads(raw) if raw.strip() else {}
print("initialize",request("initialize",{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"local-fui-probe","version":"1.0"}},1)["result"]["serverInfo"])
request("notifications/initialized",{})
tools=request("tools/list",{},2)["result"]["tools"]
print("available tools", [t["name"] for t in tools])
print("execute input",next(t for t in tools if t["name"]=="execute_code")["inputSchema"])
# Create and edit one rectangle only if attached to the expressly named local scratch file.
code="""if (penpot.currentFile.name !== 'FUI-001 local scratch') throw Error('Open FUI-001 local scratch');
const bar = penpot.createRectangle(); bar.name='Actuator output'; bar.resize(100,16); bar.resize(62,16);
return {name:bar.name,width:bar.width,id:bar.id};"""
print(json.dumps(request("tools/call",{"name":"execute_code","arguments":{"code":code}},3),ensure_ascii=False,indent=2))

