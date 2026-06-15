#!/bin/bash

# generate-def.sh - 为 DLL 生成 exports.def 文件
# 用法: ./generate-def.sh <dll文件路径> [原始dll后缀]
# 示例: ./generate-def.sh ./D3DX9_43.dll
#       ./generate-def.sh ./D3DX9_43.dll _original

set -e

# 检查参数
if [ $# -lt 1 ]; then
    echo "用法: $0 <dll文件路径> [原始dll后缀]"
    echo "示例: $0 ./D3DX9_43.dll"
    echo "      $0 ./D3DX9_43.dll _original"
    exit 1
fi

DLL_PATH="$1"
SUFFIX="${2:-_original}"

# 检查文件是否存在
if [ ! -f "$DLL_PATH" ]; then
    echo "错误: 文件 $DLL_PATH 不存在"
    exit 1
fi

# 检查 objdump 是否可用
if ! command -v objdump &> /dev/null; then
    echo "错误: 未找到 objdump 命令，请先安装 binutils"
    exit 1
fi

# 获取 DLL 文件名（不含扩展名）
DLL_FILENAME=$(basename "$DLL_PATH" .dll)

# 原始 DLL 名称
ORIGINAL_DLL="${DLL_FILENAME}${SUFFIX}"

# 输出文件路径
OUTPUT_FILE="src/exports.def"

# 确保 src 目录存在
mkdir -p src

echo "正在分析 $DLL_PATH ..."
echo "LIBRARY $DLL_FILENAME" > "$OUTPUT_FILE"
echo "EXPORTS" >> "$OUTPUT_FILE"

# 提取导出函数并生成 def 文件
objdump -p "$DLL_PATH" | grep -A 10000 "Export Table" | grep -E "^\s+[0-9]+" | while read -r line; do
    # 提取函数名（第三列）
    FUNC_NAME=$(echo "$line" | awk '{print $3}')
    if [ -n "$FUNC_NAME" ]; then
        echo "    $FUNC_NAME = $ORIGINAL_DLL.$FUNC_NAME" >> "$OUTPUT_FILE"
    fi
done

# 统计导出函数数量
EXPORT_COUNT=$(grep -c "=" "$OUTPUT_FILE")

# 更新 main.zig 中的原始 DLL 名称
MAIN_ZIG="src/main.zig"
if [ -f "$MAIN_ZIG" ]; then
    # 使用 sed 替换 LoadLibraryW 中的 DLL 名称
    # 匹配格式: LoadLibraryW(..."xxx.dll")
    sed -i '' 's/LoadLibraryW(std\.unicode\.utf8ToUtf16LeStringLiteral(".*\.dll"))/LoadLibraryW(std.unicode.utf8ToUtf16LeStringLiteral("'"$ORIGINAL_DLL"'.dll"))/' "$MAIN_ZIG" 2>/dev/null || \
    sed -i 's/LoadLibraryW(std\.unicode\.utf8ToUtf16LeStringLiteral(".*\.dll"))/LoadLibraryW(std.unicode.utf8ToUtf16LeStringLiteral("'"$ORIGINAL_DLL"'.dll"))/' "$MAIN_ZIG"
    echo "已更新 $MAIN_ZIG 中的 DLL 名称"
fi

echo "完成! 已生成 $OUTPUT_FILE"
echo "共导出 $EXPORT_COUNT 个函数"
echo "原始 DLL 名称: $ORIGINAL_DLL.dll"
