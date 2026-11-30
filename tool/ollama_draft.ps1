# Sends a prompt file to the local Ollama server and writes the reply to a file.
# Used for low-stakes drafting (docs prose, store text). Output is always reviewed.
# Usage: powershell -File tool/ollama_draft.ps1 -PromptFile p.txt -OutFile out.md [-Model qwen2.5-coder:14b]
param(
  [Parameter(Mandatory)] [string]$PromptFile,
  [Parameter(Mandatory)] [string]$OutFile,
  [string]$Model = 'qwen2.5-coder:14b'
)
$prompt = [IO.File]::ReadAllText((Resolve-Path $PromptFile), [Text.Encoding]::UTF8)
$ErrorActionPreference = 'Stop'
$body = @{ model = $Model; prompt = $prompt; stream = $false; options = @{ temperature = 0.2 } } | ConvertTo-Json -Depth 4
$res = Invoke-RestMethod -Uri http://127.0.0.1:11434/api/generate -Method Post -Body ([Text.Encoding]::UTF8.GetBytes($body)) -ContentType 'application/json' -TimeoutSec 900
$res.response | Out-File -Encoding utf8 $OutFile
"wrote $OutFile ($($res.eval_count) tokens, $([math]::Round($res.total_duration/1e9,1)) s)"
