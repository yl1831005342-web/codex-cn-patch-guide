#!/usr/bin/env bash
# eagle-extract-images.sh — macOS: 从 Chrome 当前 tab 提取图片 URL
#
# 用法:
#   eagle-extract-images.sh [--scroll] [--lazy-only]
#
# 选项:
#   --scroll     提取前先滚动页面触发懒加载
#   --lazy-only  仅提取懒加载图片 (data-src / data-original)

set -euo pipefail

SCROLL=false
LAZY_ONLY=false
SELECTOR="img"

while [ $# -gt 0 ]; do
  case "$1" in
    --scroll) SCROLL=true ;;
    --lazy-only) LAZY_ONLY=true ;;
    *) echo "未知选项: $1"; exit 1 ;;
  esac
  shift
done

if [ "$SCROLL" = true ]; then
  echo "滚动页面触发懒加载..." >&2
  osascript -l JavaScript -e '
    var chrome = Application("Google Chrome");
    chrome.windows[0].activeTab().execute({
      javascript: "window.scrollTo(0, document.body.scrollHeight)"
    });
  ' 2>/dev/null
  sleep 2
fi

if [ "$LAZY_ONLY" = true ]; then
  SELECTOR='img[data-src], img[data-original], img[data-lazy]'
fi

osascript -l JavaScript -e "
var chrome = Application('Google Chrome');
var result = chrome.windows[0].activeTab().execute({
  javascript: 'JSON.stringify(Array.from(document.querySelectorAll(\"${SELECTOR}\")).map(function(img) {' +
    'var src = img.dataset ? (img.dataset.src || img.dataset.original || img.dataset.lazy) : img.getAttribute(\"data-src\");' +
    'if (!src) src = img.src;' +
    'return { src: src, alt: img.alt || \"\", width: img.naturalWidth, height: img.naturalHeight };' +
    '}).filter(function(i) { return i.src && i.src.indexOf(\"http\") === 0; }))'
});
result
" 2>/dev/null
