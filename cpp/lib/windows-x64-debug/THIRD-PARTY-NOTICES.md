# THIRD-PARTY NOTICES — Ork 完整静态 SDK（Windows x86_64）

本包把以下第三方静态库合并进单一的 lib/ork_static.lib。版本号在打包时从实际使用的
归档路径或头文件宏读取（非手工填写）；无法测到时如实标注。

## 一、合并进 ork_static.lib 的归档

| 组件 | 版本（实测） | 许可 | 合并成员数 |
| --- | --- | --- | --- |
| fmt | 12.0.0 | MIT | 2 |
| kcp | 快照未声明版本 | MIT | 1 |
| libsodium | 1.0.22 | ISC | 142 |
| openssl_ssl | 归档未声明版本 | Apache-2.0 | 97 |
| openssl_crypto | 归档未声明版本 | Apache-2.0 | 1012 |

## 二、以头文件形式编入 Ork 目标文件的依赖（本包无独立归档）

| 组件 | 版本（实测） | 许可 |
| --- | --- | --- |
| asio | 1.36.0 | BSL-1.0 |
| spdlog | 1.15.3 | MIT |
| concurrentqueue | 快照未声明版本 | BSD-2-Clause |

## 三、随包附带的许可全文

### libsodium（ISC）

来源文件：C:\vcpkg\installed\x64-windows-static-md\share\libsodium\copyright

```
/*
 * ISC License
 *
 * Copyright (c) 2013-2026
 * Frank Denis <j at pureftpd dot org>
 *
 * Permission to use, copy, modify, and/or distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
 * ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
 * OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
 */
```

## 四、未随包附带的许可全文

以下组件的许可全文未随本次交付包提供：仓库快照与 vcpkg share 目录内都没有对应的
LICENSE / COPYING / copyright 文件。再分发前必须从上游获取并随附：

`fmt`、`kcp`、`openssl_ssl`、`openssl_crypto`、`asio`、`spdlog`、`concurrentqueue`

本文件的表格只陈述组件名 / 版本 / 许可标识，不代替许可全文。

---
本文件由 scripts/package/windows/pack_static.ps1 依据构建输入自动生成，
来源：feat/ork-0.2.4-config-mapping@7c227b7d2c02495c1b478d1a5734c902c05445a5（dirty=true）。
