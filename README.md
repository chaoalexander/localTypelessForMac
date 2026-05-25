# Local Typeless for macOS

一个基于 macOS Dictation、Ollama、Hammerspoon 的本地版 Typeless 工作流。

它可以实现：

- 使用 macOS 自带听写进行语音输入
- 选中文本后自动调用本地 LLM 润色
- 自动替换原文本
- 支持个人错词本
- 支持半自动学习错词
- 完全本地运行，不依赖云服务
- 免费，无订阅，无 License

---

## 一、它解决什么问题？

Typeless、VoiceInk、Wispr Flow 这类工具很好用，但通常存在：

- 收费
- 订阅
- 云端依赖
- 不方便自定义 Prompt
- 不方便接入自己的本地模型

本项目的目标是用 Mac 上的免费工具实现一个本地替代方案。

最终效果：

```text
macOS Dictation 语音输入
↓
选中文本
↓
Cmd + Option + L
↓
本地 LLM 润色
↓
自动替换原文本
````

---

## 二、工作原理

整体架构：

```text
macOS Dictation(Mac自带系统级语义识别)
↓
Hammerspoon(自动化程序)
↓
Ollama / 本地 OpenAI-compatible API
↓
本地 LLM
↓
润色结果回填
```

各组件作用：

| 组件              | 作用                       |
| --------------- | ------------------------ |
| macOS Dictation | 负责语音转文字                  |
| Ollama          | 运行本地大语言模型                |
| Hammerspoon     | 负责监听快捷键、复制选中文本、调用模型、替换文本 |
| corrections.txt | 本地个人错词本                  |
| last_output.txt | 保存上一次 AI 输出，用于错词学习       |

---

## 三、功能说明

### 1. 文本润色

选中一段文本后：

```text
Cmd + Option + L
```

脚本会自动：

```text
复制选中文本
↓
调用本地 LLM
↓
删除口语词
↓
修复语病
↓
补充标点
↓
自动替换原文本
```

---

### 2. 错词学习

当 AI 润色结果中出现错词时，你可以手动修正，然后让系统学习。

流程：

```text
AI 润色并回填
↓
你手动修改错词
↓
选中修正后的完整句子
↓
按 Cmd + Option + K
↓
系统对比“上次 AI 输出”和“你修正后的文本”
↓
自动提取错词对
↓
写入 corrections.txt
```

例如：

AI 输出：

```text
当前要做个实验：将该实验室在 Hope 上的内容下载到本地，通过 Cloud 进行分析，修改后重新上线。
```

你修正为：

```text
当前要做个实验：将该实验室在 github 上的内容下载到本地，通过 claude code 进行分析，修改后重新上线。
```

系统会学习：

```text
Hope => github
Cloud => claude code
```

以后模型会优先参考错词本进行修正。

---

## 四、安装前准备

你需要：

* macOS
* 终端
* Homebrew
* Ollama
* Hammerspoon

安装脚本会尽量自动安装缺失组件。

但以下两个权限必须手动开启，脚本无法自动替你授权：

1. macOS Dictation
2. Hammerspoon 辅助功能权限

这是 macOS 的安全限制。

---

## 五、一键安装

保存安装脚本为：

```bash
install-local-typeless.sh
```

赋予执行权限：

```bash
chmod +x install-local-typeless.sh
```

运行：

```bash
./install-local-typeless.sh
```

安装过程中会提示你输入模型名，默认是：

```text
qwen2.5:7b
```

如果你想用其他模型，例如：

```text
qwen2.5:14b
llama3.1:8b
gemma3:12b
```

可以在安装时输入对应名称。

---

## 六、安装脚本会做什么？

脚本会自动完成：

```text
检查 Homebrew
安装 Ollama
安装 Hammerspoon
启动 Ollama
下载模型
创建 ~/.hammerspoon/local-typeless/
创建 corrections.txt
创建 last_output.txt
备份旧的 ~/.hammerspoon/init.lua
生成新的 ~/.hammerspoon/init.lua
打开 Hammerspoon
```

如果你原来已经有 Hammerspoon 配置，脚本会备份为：

```text
~/.hammerspoon/init.lua.backup.时间戳
```

---

## 七、手动开启 macOS Dictation

打开：

```text
系统设置
→ 键盘
→ 听写
```

开启听写。

建议设置快捷键为：

```text
按 Fn 两次
```

使用时：

```text
双击 Fn 开始语音输入
```

---

## 八、授权 Hammerspoon

打开：

```text
系统设置
→ 隐私与安全性
→ 辅助功能
```

开启：

```text
Hammerspoon
```

如果没有看到 Hammerspoon，可以手动添加：

```text
/Applications/Hammerspoon.app
```

然后点击菜单栏中的 Hammerspoon 图标：

```text
Reload Config
```

如果配置成功，会看到：

```text
Local Typeless Loaded
```

---

## 九、使用方式

### 语音输入并润色

1. 在任意输入框中双击 Fn
2. 使用 macOS Dictation 说话
3. 选中生成的文本
4. Cmd + Option + L
5. 等待 AI 润色并自动替换

---

### 学习错词

1. AI 润色后，如果发现错词，手动改正
2. 选中修正后的完整句子
3. 按：

```text
Cmd + Option + K
```

系统会自动提取错词并写入：

```text
~/.hammerspoon/local-typeless/corrections.txt
```

---

## 十、文件说明

安装后会生成：

```text
~/.hammerspoon/init.lua
~/.hammerspoon/local-typeless/corrections.txt
~/.hammerspoon/local-typeless/last_output.txt
```

说明：

| 文件              | 作用               |
| --------------- | ---------------- |
| init.lua        | Hammerspoon 主脚本  |
| corrections.txt | 个人错词本            |
| last_output.txt | 上一次 AI 输出，用于错词学习 |

---

## 十一、手动编辑错词本

你可以直接编辑：

```bash
nano ~/.hammerspoon/local-typeless/corrections.txt
```

格式：

```text
错误词 => 正确词
```

例如：

```text
哈默斯普恩 => Hammerspoon
扣得克斯 => Codex
克劳德 code => Claude Code
Q文 => Qwen
拉马点CPP => llama.cpp
```

保存后不需要重启，每次润色都会重新读取错词本。

---

## 十二、常见问题

### 1. 显示“没有选中文本”

原因通常是当前 App 没有把选中内容复制到剪贴板。

尤其是：

* Terminal
* iTerm
* Claude Code
* 某些 Electron App

解决：

先手动按：

```text
Cmd + C
```

确认能复制，再使用润色功能。

---

### 2. 在 Claude Code / Terminal 中不是替换，而是追加

这是终端类应用的限制。

终端里的鼠标选中通常只是“视觉选中”，不是普通文本框中的可编辑选区。

因此自动粘贴时可能会追加到光标位置，而不是替换原文。

建议在终端类应用中使用剪贴板模式：

```text
选中文本
Cmd + C
润色
Cmd + V
```

---

### 3. 模型输出太啰嗦

可以在 `~/.hammerspoon/init.lua` 中修改 Prompt。

核心原则：

```text
只输出最终文本
不要解释
不要标题
不要多个版本
不要扩写
保留原意
```

---

### 4. 错词学习结果不准确

错词学习依赖本地 LLM 对比：

```text
上一次 AI 输出
用户修正后文本
```

如果模型能力较弱，可能会误提取。

建议使用中文和指令理解能力较好的模型，例如：

```text
qwen2.5:7b
qwen2.5:14b
qwen3
```

---

## 十三、卸载

删除本项目文件：

```bash
rm -rf ~/.hammerspoon/local-typeless
```

如果要恢复旧 Hammerspoon 配置：

```bash
cp ~/.hammerspoon/init.lua.backup.时间戳 ~/.hammerspoon/init.lua
```

然后：

```text
Hammerspoon → Reload Config
```

---

## 十四、当前限制

本项目不是完整输入法，也不是系统级 IME。

当前限制：

* 不是真正实时语音流式输入
* 依赖 macOS Dictation 的识别质量
* 依赖当前 App 是否支持复制/粘贴
* Terminal / Claude Code 等 TUI 应用替换不稳定
* 错词学习是半自动，不是完全后台监听

---

## 十五、后续可扩展方向

可以继续扩展：

* 接入 whisper.cpp / faster-whisper 替代 macOS Dictation
* 增加剪贴板模式
* 增加多种 Prompt 模式
* 增加菜单栏开关
* 增加 UI 配置界面
* 增加自动错词确认弹窗
* 打包成真正的 macOS 菜单栏 App

---

## 十六、适合谁？

适合：

* 想要 Typeless / VoiceInk / Wispr Flow 的本地免费替代方案
* 使用 Ollama / llama.cpp 的用户
* 经常用语音写 Prompt 的用户
* 使用 Codex / Claude Code / Cursor 的开发者
* 希望完全掌控 Prompt 和模型的人

---

## License

MIT
