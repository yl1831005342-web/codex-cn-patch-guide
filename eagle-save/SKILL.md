---
name: eagle-save
description: >
  从网页批量提取图片并保存到 Eagle（本地素材管理工具）。
  触发场景：保存网页图片到 Eagle、批量收藏素材、抓取电商/社交平台图片、网页截图归档。
---

# Eagle Save — 网页图片批量存入 Eagle

通过 Eagle 本地 API 直接将网页图片保存到 Eagle 素材库，无需先下载再导入。

## 前置条件

### 1. Eagle 必须运行

Eagle 需在后台运行，偏好设置 → 开发者选项中启用 API（默认端口 41595）。

### 2. 获取 API Token

Eagle → 偏好设置 → 开发者选项 → 复制 API Token。

Token 通过环境变量 `EAGLE_API_TOKEN` 配置，未设置时会提示用户：

```bash
# 团队统一配置方式（写入 ~/.zshrc 或项目 .env）
export EAGLE_API_TOKEN="your-token-here"
```

如果既无环境变量也无对话中提供，**先让用户提供 token**，不要继续执行。

### 3. Chrome AppleScript 支持（macOS 提取 JS 方案）

如果要从前端页面提取图片，需 Chrome 开启 Apple 事件的 JavaScript 执行权限：

Chrome 菜单 → 查看 → 开发者 → 勾选 **"允许 Apple 事件中的 JavaScript"**

> 此方案仅 macOS 可用。Windows/Linux 场景下，改用浏览器 CDP (agent-browser) 提取图片 URL。

## API 端点

| 操作 | 方法 | URL |
|------|------|-----|
| 由 URL 添加图片 | POST | `http://localhost:41595/api/item/addFromURL` |
| 由本地路径添加 | POST | `http://localhost:41595/api/item/addFromPath` |
| 获取文件夹列表 | GET | `http://localhost:41595/api/folder/list` |
| 搜索 | GET | `http://localhost:41595/api/item/list?keyword=xxx` |

Token 通过 query string 传递：`?token=${EAGLE_API_TOKEN}`

## 核心流程

### 方案 A：URL 直传（推荐，无需下载）

图片有直链时，直接让 Eagle 服务器自己下载：

```bash
curl -s -X POST "http://localhost:41595/api/item/addFromURL?token=${EAGLE_API_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "url": "https://example.com/image.jpg",
    "name": "可选文件名",
    "website": "来源页面URL",
    "tags": ["标签1", "标签2"],
    "annotation": "备注",
    "folderId": "目标文件夹ID（可选）"
  }'
```

返回示例：`{"status":"success","data":{"id":"...","name":"..."}}`

### 方案 B：先下载再导入

图片需要登录态或 Referer 时，先 curl 下载到本地，再导入 Eagle：

```bash
# 1. 下载（带 Referer 绕过防盗链）
curl -s -o /tmp/eagle_import.jpg \
  -H "Referer: https://source-page.com" \
  "https://example.com/protected-image.jpg"

# 2. 导入 Eagle
curl -s -X POST "http://localhost:41595/api/item/addFromPath?token=${EAGLE_API_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "path": "/tmp/eagle_import.jpg",
    "name": "文件名",
    "website": "来源页面",
    "tags": ["标签"]
  }'
```

## 从网页提取图片

### macOS + Chrome AppleScript

在 Chrome 当前 tab 中执行 JS 提取图片 URL，返回 JSON 数组：

```bash
# 提取所有可见图片
osascript -l JavaScript -e '
  const chrome = Application("Google Chrome");
  const tab = chrome.windows[0].activeTab();
  const result = tab.execute({javascript: "JSON.stringify(
    Array.from(document.querySelectorAll(\"img\")).map(img => ({
      src: img.src || img.dataset.src,
      alt: img.alt || \"\",
      width: img.naturalWidth,
      height: img.naturalHeight
    })).filter(i => i.src && i.src.startsWith(\"http\"))
  )"});
  result
'
```

### 处理懒加载图片

很多网站的详情图用 `data-src` 懒加载，先滚动触发加载再提取：

```bash
# 1. 滚动到底部触发懒加载
osascript -l JavaScript -e '
  Application("Google Chrome").windows[0].activeTab().execute({
    javascript: "window.scrollTo(0, document.body.scrollHeight)"
  })
'

sleep 2  # 等待图片加载

# 2. 提取含 data-src 的图片
osascript -l JavaScript -e '
  const chrome = Application("Google Chrome");
  const tab = chrome.windows[0].activeTab();
  tab.execute({javascript: "JSON.stringify(
    Array.from(document.querySelectorAll(\"img[data-src], img[data-original], img[data-lazy]\")).map(img => ({
      src: img.dataset.src || img.dataset.original || img.dataset.lazy,
      alt: img.alt || \"\"
    })).filter(i => i.src && i.src.startsWith(\"http\"))
  )"})
'
```

### Windows/Linux 替代方案

用 agent-browser CDP 提取（无需 Chrome AppleScript 支持）：

```bash
# 1. 创建浏览器会话并导航
# 2. 滚动触发懒加载
# 3. evaluate 提取图片 URL
# 4. 关闭会话
```

## 批量保存脚本

一次性保存多张图片的批量调用模式：

```bash
#!/bin/bash
EAGLE_API="http://localhost:41595/api/item/addFromURL"
TOKEN="${EAGLE_API_TOKEN}"

# 图片 URL 数组（每行一个 JSON）
IMAGES=(
  '{"url":"https://example.com/1.jpg","name":"产品图1","tags":["电商","主图"]}'
  '{"url":"https://example.com/2.jpg","name":"产品图2","tags":["电商","详情"]}'
)

for img in "${IMAGES[@]}"; do
  curl -s -X POST "${EAGLE_API}?token=${TOKEN}" \
    -H "Content-Type: application/json" \
    -d "$img"
  sleep 0.3  # 避免请求过快
done
```

## 批量保存流程总结

完整流程（以电商产品页为例）：

1. **打开目标页面** — 用 AppleScript 在 Chrome 中导航到目标 URL
2. **滚动触发懒加载** — 逐步滚动页面，确保所有图片加载完成
3. **提取图片 URL** — 用 `document.querySelectorAll` 分别提取主图、SKU 图、详情图
4. **构造 Eagle API 请求** — 为每张图设置合适的文件名和标签
5. **批量调用 API** — 用 `addFromURL` 逐个保存，间隔 300ms 防限流

## 已知问题和注意事项

- **Chrome AppleScript `execute javascript` 不支持 async/await**：只能用同步 JS，不能写 `await fetch(...)` 等异步操作
- **agent-browser 无头 Chrome 与 osascript 冲突**：如果 agent-browser 启动了 Chrome 调试实例，会抢占 AppleScript 的 Application 对象。此时先 `kill` 无头 Chrome 再执行 osascript
- **图片防盗链**：部分 CDN 图片要求 Referer 头，URL 直传可能失败，改用方案 B 先下载再导入
- **请求频率**：Eagle API 没有文档说明的速率限制，但建议间隔 ≥ 200ms 避免压垮本地服务
- **文件名冲突**：Eagle 默认不处理重名，批量导入时给每张图设唯一 `name` 参数

## 站点经验

按域名存储的特定站点提取经验，见 `references/site-patterns/`。遇到新站点时记录已验证的提取模式。

站点经验文件格式：
```markdown
---
domain: example.com
aliases: [示例站]
updated: 2026-05-06
---

## 图片选择器
- 主图：`.main-image img`
- 详情：`.desc-area img[data-src]`

## 注意事项
- 需 Referer: https://example.com
- 滚动到 `.product-detail` 区域触发懒加载
```
