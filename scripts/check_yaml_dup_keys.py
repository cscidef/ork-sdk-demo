#!/usr/bin/env python3
"""YAML 重复键检查（依赖零：不需要 PyYAML）。

为什么需要：YAML 规范里同一映射内重复键是**非法**的，但多数解析器（含我们
曾经用过的实现）会静默"取第一个"或"取最后一个"。0.2.3 的 demo 工作区就踩过：
`server-tls-test/config/network.yaml` 的 TLS 四个键各写了两遍——真值在前、
模板空值在后。配置"看起来有值"，一旦换解析器 / 脚本规范化重排 / 有人按注释
清理，就会变成空串 → bootstrap TLS fail closed，Host 起不来，而报错只指向
"缺少证书路径"，很难联想到重复键。

用法：
    python3 scripts/check_yaml_dup_keys.py server/config/*.yaml
    python3 scripts/check_yaml_dup_keys.py --quiet server-tls-test/config/*.yaml

退出码：0 = 无重复；1 = 有重复（打印 path:line 对照）；2 = 文件读不了。
"""
from __future__ import annotations

import sys


def scan(path: str) -> list[str]:
    """返回该文件里的重复键描述；无重复返回空列表。"""
    # 作用域栈：每层是 (缩进, 路径前缀)
    stack: list[tuple[int, str]] = []
    seen: dict[str, int] = {}
    dupes: list[str] = []

    with open(path, encoding="utf-8") as fh:
        for lineno, raw in enumerate(fh, 1):
            line = raw.rstrip("\n")
            stripped = line.strip()
            if not stripped or stripped.startswith("#") or stripped in ("---", "..."):
                continue
            indent = len(line) - len(line.lstrip(" "))

            # 列表项（- xxx）：不参与"映射键"判定，但它会结束同缩进的键作用域
            if stripped.startswith("- "):
                while stack and stack[-1][0] >= indent:
                    stack.pop()
                continue

            if ":" not in stripped:
                continue
            key, _, value = stripped.partition(":")
            key = key.strip()
            if not key:
                continue

            while stack and stack[-1][0] > indent:
                stack.pop()
            if stack and stack[-1][0] == indent:
                prefix = stack[-1][1]
            else:
                prefix = ".".join(p[1] for p in stack)

            full = f"{prefix}.{key}" if prefix else key
            if full in seen:
                dupes.append(f"{path}:{lineno}: 重复键 {full}（首次出现在第 {seen[full]} 行）")
            else:
                seen[full] = lineno

            # 值为空 → 该键开启一个新映射作用域
            if not value.strip():
                stack.append((indent, full))

    return dupes


def main(argv: list[str]) -> int:
    quiet = "--quiet" in argv
    files = [a for a in argv[1:] if not a.startswith("-")]
    if not files:
        print("用法: check_yaml_dup_keys.py [--quiet] <file.yaml> [...]", file=sys.stderr)
        return 2

    total = 0
    for path in files:
        try:
            dupes = scan(path)
        except OSError as exc:
            print(f"{path}: 读不了：{exc}", file=sys.stderr)
            return 2
        for d in dupes:
            print(d, file=sys.stderr)
        total += len(dupes)
        if not quiet and not dupes:
            print(f"[ok] {path} 无重复键")

    if total:
        print(f"\n发现 {total} 处重复键：YAML 解析结果依赖实现（取第一个/最后一个），必须删掉其中一份。",
              file=sys.stderr)
        return 1
    if not quiet:
        print("[ok] 全部配置文件无重复键")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
