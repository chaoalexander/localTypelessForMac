#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Local Typeless"
HS_DIR="$HOME/.hammerspoon"
LT_DIR="$HS_DIR/local-typeless"
INIT_FILE="$HS_DIR/init.lua"
BACKUP_FILE="$HS_DIR/init.lua.backup.$(date +%Y%m%d%H%M%S)"

DEFAULT_MODEL="qwen2.5:7b"
DEFAULT_SERVER_URL="http://127.0.0.1:11434/v1/chat/completions"

echo "==> 安装 $APP_NAME"

if ! command -v brew >/dev/null 2>&1; then
  echo "未检测到 Homebrew，正在安装..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

echo "==> 安装 Ollama"
if ! command -v ollama >/dev/null 2>&1; then
  brew install --cask ollama
else
  echo "Ollama 已安装"
fi

echo "==> 安装 Hammerspoon"
if [ ! -d "/Applications/Hammerspoon.app" ]; then
  brew install --cask hammerspoon
else
  echo "Hammerspoon 已安装"
fi

echo ""
read -r -p "请输入 Ollama 模型名 [$DEFAULT_MODEL]: " MODEL_NAME
MODEL_NAME="${MODEL_NAME:-$DEFAULT_MODEL}"

echo "==> 启动 Ollama"
open -a Ollama || true
sleep 3

echo "==> 拉取模型：$MODEL_NAME"
ollama pull "$MODEL_NAME"

mkdir -p "$LT_DIR"

touch "$LT_DIR/corrections.txt"
touch "$LT_DIR/last_output.txt"

if [ -f "$INIT_FILE" ]; then
  echo "==> 备份旧 Hammerspoon 配置：$BACKUP_FILE"
  cp "$INIT_FILE" "$BACKUP_FILE"
fi

cat > "$INIT_FILE" <<EOF
local SERVER_URL = "$DEFAULT_SERVER_URL"
local MODEL_NAME = "$MODEL_NAME"

local HOME = os.getenv("HOME")
local CORRECTIONS_PATH = HOME .. "/.hammerspoon/local-typeless/corrections.txt"
local LAST_OUTPUT_PATH = HOME .. "/.hammerspoon/local-typeless/last_output.txt"

local isProcessing = false

local function readFile(path)
    local file = io.open(path, "r")
    if not file then return "" end
    local content = file:read("*a")
    file:close()
    return content or ""
end

local function writeFile(path, content)
    local file = io.open(path, "w")
    if file then file:write(content) file:close() end
end

local function appendFile(path, content)
    local file = io.open(path, "a")
    if file then file:write(content) file:close() end
end

local function polishSelectedText()
    if isProcessing then hs.alert.show("正在处理中...") return end
    isProcessing = true

    local oldClipboard = hs.pasteboard.getContents()

    hs.eventtap.keyStroke({"cmd"}, "c")
    hs.timer.usleep(180000)

    local text = hs.pasteboard.getContents()
    if not text or text == "" then
        hs.alert.show("没有选中文本")
        isProcessing = false
        return
    end

    hs.alert.show("AI处理中...")

    local corrections = readFile(CORRECTIONS_PATH)

    local payload = hs.json.encode({
        model = MODEL_NAME,
        messages = {
            {
                role = "system",
                content = [[
你是一个语音输入文本整理器。只输出整理后的最终文本，不要解释，不要标题，不要多个版本，不要补充新信息。保留原意，删除口语词，修复语病，补标点。代码、命令、路径、变量名、模型名、英文术语不要翻译。如果个人纠错词典中存在匹配项，必须优先修正。
]]
            },
            {
                role = "user",
                content =
                    "个人纠错词典如下，格式为：错误词 => 正确词。\\n"
                    .. corrections
                    .. "\\n\\n整理下面这段语音输入文本：\\n\\n"
                    .. text
            }
        },
        temperature = 0.0,
        stream = false
    })

    hs.http.asyncPost(
        SERVER_URL,
        payload,
        {["Content-Type"] = "application/json"},
        function(status, body)
            if status ~= 200 then
                hs.alert.show("请求失败: " .. tostring(status))
                hs.pasteboard.setContents(oldClipboard)
                isProcessing = false
                return
            end

            local ok, response = pcall(hs.json.decode, body)
            if not ok or not response then
                hs.alert.show("JSON解析失败")
                hs.pasteboard.setContents(oldClipboard)
                isProcessing = false
                return
            end

            local result =
                response.choices and
                response.choices[1] and
                response.choices[1].message and
                response.choices[1].message.content

            if not result or result == "" then
                hs.alert.show("没有返回结果")
                hs.pasteboard.setContents(oldClipboard)
                isProcessing = false
                return
            end

            result = result:gsub("^%s+", ""):gsub("%s+$", "")
            writeFile(LAST_OUTPUT_PATH, result)

            hs.pasteboard.setContents(result)
            hs.timer.usleep(100000)
            hs.eventtap.keyStroke({"cmd"}, "v")

            hs.timer.doAfter(0.4, function()
                hs.pasteboard.setContents(oldClipboard)
                isProcessing = false
            end)

            hs.alert.show("润色完成")
        end
    )
end

local function learnCorrectionsFromSelection()
    if isProcessing then hs.alert.show("正在处理中...") return end
    isProcessing = true

    local oldClipboard = hs.pasteboard.getContents()

    hs.eventtap.keyStroke({"cmd"}, "c")
    hs.timer.usleep(180000)

    local correctedText = hs.pasteboard.getContents()
    hs.pasteboard.setContents(oldClipboard)

    if not correctedText or correctedText == "" then
        hs.alert.show("没有选中修正后的文本")
        isProcessing = false
        return
    end

    local lastOutput = readFile(LAST_OUTPUT_PATH)

    if not lastOutput or lastOutput == "" then
        hs.alert.show("没有找到上次 AI 输出")
        isProcessing = false
        return
    end

    if correctedText == lastOutput then
        hs.alert.show("文本没有变化，无需学习")
        isProcessing = false
        return
    end

    hs.alert.show("正在提取错词...")

    local payload = hs.json.encode({
        model = MODEL_NAME,
        messages = {
            {
                role = "system",
                content = [[
你是错词提取器。对比 AI 原始输出和用户修正后文本，只提取词级别纠错对。每行格式：错误词 => 正确词。不要解释，不要标题，不要整句替换。只提取专有名词、产品名、命令、代码名、英文术语、明显识别错误。若错误词修正为多个词，要完整保留。
]]
            },
            {
                role = "user",
                content =
                    "AI 原始输出：\\n"
                    .. lastOutput
                    .. "\\n\\n用户修正后文本：\\n"
                    .. correctedText
                    .. "\\n\\n请提取纠错对："
            }
        },
        temperature = 0.0,
        stream = false
    })

    hs.http.asyncPost(
        SERVER_URL,
        payload,
        {["Content-Type"] = "application/json"},
        function(status, body)
            if status ~= 200 then
                hs.alert.show("提取失败: " .. tostring(status))
                isProcessing = false
                return
            end

            local ok, response = pcall(hs.json.decode, body)
            if not ok or not response then
                hs.alert.show("提取结果 JSON 解析失败")
                isProcessing = false
                return
            end

            local result =
                response.choices and
                response.choices[1] and
                response.choices[1].message and
                response.choices[1].message.content

            if not result or result == "" then
                hs.alert.show("没有提取到错词")
                isProcessing = false
                return
            end

            result = result:gsub("^%s+", ""):gsub("%s+$", "")
            appendFile(CORRECTIONS_PATH, result .. "\\n")
            hs.alert.show("已学习：\\n" .. result)
            isProcessing = false
        end
    )
end

hs.hotkey.bind({"cmd", "alt"}, "L", polishSelectedText)
hs.hotkey.bind({"cmd", "alt"}, "K", learnCorrectionsFromSelection)

hs.alert.show("Local Typeless Loaded")
EOF

echo "==> 打开 Hammerspoon"
open -a Hammerspoon || true

echo ""
echo "安装完成。"
echo ""
echo "还需要你手动完成 2 个 macOS 权限/设置："
echo ""
echo "1. 开启听写："
echo "   系统设置 → 键盘 → 听写 → 打开"
echo "   快捷键设置为：按 Fn 两次"
echo ""
echo "2. 授权 Hammerspoon："
echo "   系统设置 → 隐私与安全性 → 辅助功能 → 打开 Hammerspoon"
echo ""
echo "然后点击："
echo "   Hammerspoon 菜单栏图标 → Reload Config"
echo ""
echo "使用方式："
echo "   Cmd + Option + L：润色选中文本"
echo "   Cmd + Option + K：学习你修正后的错词"
echo ""
echo "错词本：$LT_DIR/corrections.txt"
echo "上次输出：$LT_DIR/last_output.txt"
