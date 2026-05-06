# eagle-save — 网页图片批量保存到 Eagle

Claude Code skill，从网页提取图片并直接存入 Eagle 素材库，无需手动下载导入。

## 安装

```bash
# 方案 A：直接复制到 skills 目录（团队内部）
cp -r eagle-save ~/.claude/skills/

# 方案 B：通过 plugin 安装（如果有发布 marketplace）
claude plugins install eagle-save
```

## 前置配置

1. **Eagle** 已运行，偏好设置 → 开发者选项 → 启用 API
2. 设置 token 环境变量：

```bash
export EAGLE_API_TOKEN="你的token"
# 推荐写入 ~/.zshrc 持久化
echo 'export EAGLE_API_TOKEN="你的token"' >> ~/.zshrc
```

3. macOS 用户如需要用 AppleScript 提取网页图片：
   Chrome → 查看 → 开发者 → 勾选 "允许 Apple 事件中的 JavaScript"

## 使用方式

触发词：保存图片到 Eagle、批量收藏素材、抓取页面图片

Agent 会自动加载此 skill 并按照流程执行：打开页面 → 提取图片 URL → 调用 Eagle API 批量保存。

## 脚本工具

| 脚本 | 用途 |
|------|------|
| `scripts/batch-save.sh` | 批量调用 Eagle API 保存图片 URL |
| `scripts/extract-images.sh` | 从 Chrome 当前 tab 提取图片 URL（macOS） |

## 文件结构

```
eagle-save/
├── SKILL.md              # 核心 skill 文档
├── README.md             # 本文件
├── scripts/
│   ├── batch-save.sh     # 批量保存
│   └── extract-images.sh # 网页图片提取
└── references/
    └── site-patterns/    # 站点经验（按域名存储）
```

## 团队协作

- 每个人的 `EAGLE_API_TOKEN` 独立配置，不提交到仓库
- 站点经验放在 `references/site-patterns/{domain}.md`，可团队共享
- 发现新的有效提取模式请补充到对应站点的 pattern 文件
