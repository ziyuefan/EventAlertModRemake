#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Build-BahamutBBCode.py
----------------------
將專案根目錄 README.md 轉換為適用於「巴哈姆特 (Bahamut) 哈啦區 / 小屋原始碼模式」的完整 BBCode 版本。

巴哈姆特 BBCode 解析器特性與避坑處理：
1. [table] 換行空行怪癖：巴哈解析器會把 [table]、[tr]、[td] 之間的換行字元轉成 <br> 並堆到表格上方。
   本轉換器將所有 [table][tr][td]...[/td][/tr][/table] 壓縮在同一行輸出，僅於儲存格內容內部保留換行，
   徹底避免表格上方出現一大片無意義空白。
2. SVG 徽章圖檔限制：巴哈的 [img] 僅可靠支援點陣圖檔（.jpg / .png / .gif），shields.io 動態 SVG 會破圖；
   因此頂部徽章列自動改以巴哈支援的 [url=...][bgcolor=...][color=#ffffff][b]...[/b][/color][/bgcolor][/url] 膠囊標籤呈現。
3. 圖床直接對接 GitHub Raw：將 README.md 中 30 張精選截圖直接轉為 [img=<GitHub Raw URL> width=...]，
   並依 3 欄展示 (width=225) 與 2 欄展示 (width=340) 自動縮放，適配巴哈文章版心 (~730px) 不破版。
4. 雙主題可讀性：標題文字採用高對比琥珀金/深海藍配色，表格表頭明確配深藍底 (#2b4c7e) + 純白字 (#ffffff)，
   表格資料格與內文維持跟隨巴哈頁面主題預設顏色（不寫死黑字或白底），確保深色/淺色模式都清楚可讀。
"""

import os
import re
import sys

BADGE_BG_COLORS = {
    "CurseForge-EventAlertMod-f16436": "#f16436",
    "MiliUI%20奇樂-EventAlertMod-00897b": "#00897b",
    "source-GitHub-181717": "#24292f",
    "docs-GitHub%20Pages-blueviolet": "#6f42c1",
    "release-Alpha%209.2-orange": "#d97706",
    "release-Alpha%209.1-orange": "#d97706",
    "release-Alpha%209.0-orange": "#d97706",
    "WoW-Retail%2012.1.7%20%7C%20Forever%201.60.1-blue": "#0969da",
    "WoW-Retail%2012.1.5%20%7C%20Forever%201.60.1-blue": "#0969da",
    "Interface-120007%20%7C%20120100%20%7C%20120105%20%7C%20120107%20%7C%2016001-brightgreen": "#1a7f37",
    "Interface-120007%20%7C%20120100%20%7C%20120105%20%7C%2016001-brightgreen": "#1a7f37",
}


def inline_md_to_bbcode(text):
    """Convert inline Markdown & HTML image/link spans into Bahamut BBCode."""
    if not text:
        return ""

    # Preserve HTML <img src="..." ...> first so URL converters don't break it
    img_placeholders = []

    def _stash_img(match):
        attrs = match.group(1)
        src_m = re.search(r'src="([^"]+)"', attrs)
        if not src_m:
            return ""
        url = src_m.group(1).strip()
        # Placeholder will get width injected at table cell level if inside a grid
        idx = len(img_placeholders)
        img_placeholders.append(url)
        return f"@@IMG_{idx}@@"

    text = re.sub(r"<img\s+([^>]*?)\s*/?>", _stash_img, text)

    # Protect inline code spans `...`
    code_placeholders = []

    def _stash_code(match):
        code_inner = match.group(1).replace(r"\|", "|")
        idx = len(code_placeholders)
        code_placeholders.append(f"[color=#d97706][b]{code_inner}[/b][/color]")
        return f"@@CODE_{idx}@@"

    text = re.sub(r"`([^`]+)`", _stash_code, text)

    # Markdown links [label](url) -> [url=url]label[/url]
    # Also handle bold inside link **[label](url)** cleanly
    text = re.sub(
        r"\[([^\]]+)\]\((https?://[^)\s]+)\)",
        lambda m: f"[url={m.group(2)}]{m.group(1)}[/url]",
        text,
    )

    # Bold **text** -> [b]text[/b]
    text = re.sub(r"\*\*(.+?)\*\*", r"[b]\1[/b]", text)

    # Unescape markdown pipes inside cells
    text = text.replace(r"\|", "|")

    # Restore code spans
    for idx, val in enumerate(code_placeholders):
        text = text.replace(f"@@CODE_{idx}@@", val)

    # Restore images (default standalone width=680 if outside table grid)
    for idx, url in enumerate(img_placeholders):
        text = text.replace(f"@@IMG_{idx}@@", f"[img={url}]")

    return text


def split_md_row(row_line):
    """Split a Markdown table row '| a | b |' respecting escaped '\\|' pipes."""
    stripped = row_line.strip()
    if stripped.startswith("|"):
        stripped = stripped[1:]
    if stripped.endswith("|") and not stripped.endswith(r"\|"):
        stripped = stripped[:-1]
    cells = re.split(r"(?<!\\)\|", stripped)
    return [c.strip() for c in cells]


def is_separator_row(cells):
    return all(bool(re.match(r"^:?-{2,}:?$", c.strip())) for c in cells if c != "") and len(cells) > 0


def render_table_bbcode(table_lines):
    """Render Markdown table lines into single-line Bahamut [table] BBCode."""
    rows = [split_md_row(line) for line in table_lines]
    if len(rows) >= 2 and is_separator_row(rows[1]):
        align_row = rows[1]
        header = rows[0]
        body = rows[2:]
    else:
        align_row = []
        header = rows[0]
        body = rows[1:]

    col_count = len(header)
    col_width = f"{int(100 // max(1, col_count))}%"
    is_image_showcase = any("<img " in line for line in table_lines)
    img_width = 225 if col_count >= 3 else 340

    def _align_attr(idx):
        if idx < len(align_row):
            marker = align_row[idx].strip()
            if marker.startswith(":") and marker.endswith(":"):
                return " align=center"
            if marker.endswith(":"):
                return " align=right"
        return ""

    tr_parts = []

    # Header row
    th_cells = []
    for idx, cell in enumerate(header):
        cell_bb = inline_md_to_bbcode(cell)
        align = _align_attr(idx) or " align=center"
        w_attr = f" width={col_width}" if is_image_showcase else ""
        th_cells.append(
            f"[td{w_attr}{align} bgcolor=#2b4c7e][color=#ffffff][b]{cell_bb}[/b][/color][/td]"
        )
    tr_parts.append(f"[tr]{''.join(th_cells)}[/tr]")

    # Body rows
    for row in body:
        # Pad mismatched rows safely
        while len(row) < col_count:
            row.append("")
        td_cells = []
        for idx in range(col_count):
            cell_raw = row[idx]
            cell_bb = inline_md_to_bbcode(cell_raw)
            if is_image_showcase:
                cell_bb = re.sub(
                    r"\[img=([^\]]+?)\]",
                    lambda m: f"[img={m.group(1)} width={img_width}]",
                    cell_bb,
                )
            align = _align_attr(idx)
            td_cells.append(f"[td{align}]{cell_bb}[/td]")
        tr_parts.append(f"[tr]{''.join(td_cells)}[/tr]")

    # Single-line output eliminates Bahamut's <br> inflation above tables
    return f"[table width=98% cellspacing=1 cellpadding=6 border=1]{''.join(tr_parts)}[/table]"


def convert_badges_line(badge_lines):
    """Convert markdown shields.io image badge lines into colored Bahamut pill links."""
    pills = []
    for line in badge_lines:
        m = re.match(r"^\[!\[([^\]]+)\]\(([^)]+)\)\]\(([^)]+)\)$", line.strip())
        if not m:
            continue
        label, img_url, target_url = m.groups()
        # Extract readable badge text from shields URL
        badge_slug = img_url.rsplit("/badge/", 1)[-1]
        bg = BADGE_BG_COLORS.get(badge_slug, "#2b4c7e")
        text_display = badge_slug
        # Strip trailing color segment from slug (e.g. 'release-Alpha%209.0-orange' -> 'release: Alpha 9.0')
        if "-" in badge_slug:
            parts = badge_slug.rsplit("-", 1)[0]
            if "-" in parts:
                key_part, val_part = parts.split("-", 1)
                text_display = f"{key_part}: {val_part}"
        text_display = (
            text_display.replace("%20", " ")
            .replace("%7C", "|")
            .replace("GitHub-181717", "source: GitHub")
        )
        pills.append(
            f"[url={target_url}][bgcolor={bg}][color=#ffffff][b]  {text_display}  [/b][/color][/bgcolor][/url]"
        )
    if not pills:
        return ""
    return "[div align=center]" + "  ".join(pills) + "[/div]"


def convert_readme_to_bbcode(md_text):
    lines = md_text.splitlines()
    out = []
    i = 0
    n = len(lines)

    while i < n:
        line = lines[i]
        stripped = line.strip()

        # 1. Badge block at top of README
        if stripped.startswith("[!["):
            badge_lines = []
            while i < n and lines[i].strip().startswith("[!["):
                badge_lines.append(lines[i].strip())
                i += 1
            out.append(convert_badges_line(badge_lines))
            continue

        # 2. Horizontal rule
        if stripped == "---":
            out.append("[hr]")
            i += 1
            continue

        # 3. <details> / <summary> collapsible section -> titled [quote] block
        if stripped.startswith("<details"):
            i += 1
            summary_title = ""
            if i < n and "<summary>" in lines[i]:
                sm = re.search(r"<summary>(.*?)</summary>", lines[i])
                if sm:
                    summary_title = re.sub(r"</?b>", "", sm.group(1)).strip()
                i += 1
            inner_lines = []
            while i < n and not lines[i].strip().startswith("</details>"):
                inner_lines.append(lines[i])
                i += 1
            if i < n and lines[i].strip().startswith("</details>"):
                i += 1
            if summary_title:
                out.append(f"[size=4][b][color=#f8b700]{summary_title}[/color][/b][/size]")
            inner_bb = convert_readme_to_bbcode("\n".join(inner_lines))
            out.append(f"[quote]\n{inner_bb.strip()}\n[/quote]")
            continue

        # 4. Blockquote block (> ...)
        if stripped.startswith(">"):
            q_lines = []
            while i < n and lines[i].strip().startswith(">"):
                content = lines[i].strip()[1:].strip()
                if content.startswith("- "):
                    content = "• " + content[2:]
                if content:
                    q_lines.append(inline_md_to_bbcode(content))
                else:
                    q_lines.append("")
                i += 1
            out.append("[quote]\n" + "\n".join(q_lines).strip() + "\n[/quote]")
            continue

        # 5. Markdown table block
        if stripped.startswith("|") and "|" in stripped[1:]:
            t_lines = []
            while i < n and lines[i].strip().startswith("|"):
                t_lines.append(lines[i])
                i += 1
            out.append(render_table_bbcode(t_lines))
            continue

        # 6. Headings (# / ## / ###)
        hm = re.match(r"^(#{1,3})\s+(.+)$", stripped)
        if hm:
            level = len(hm.group(1))
            title_bb = inline_md_to_bbcode(hm.group(2).strip())
            if level == 1:
                out.append(f"[div align=center][size=6][b][color=#f8b700]{title_bb}[/color][/b][/size][/div]")
            elif level == 2:
                out.append(f"[size=5][b][color=#f8b700]{title_bb}[/color][/b][/size]")
            else:
                out.append(f"[size=4][b][color=#0969da]{title_bb}[/color][/b][/size]")
            i += 1
            continue

        # 7. Bullet or numbered list items
        lm = re.match(r"^(\s*)- (.+)$", line)
        if lm:
            indent = len(lm.group(1))
            prefix = "　• " if indent >= 2 else "• "
            out.append(prefix + inline_md_to_bbcode(lm.group(2).strip()))
            i += 1
            continue

        nm = re.match(r"^(\s*)(\d+)\.\s+(.+)$", line)
        if nm:
            indent = len(nm.group(1))
            pad = "　" if indent >= 2 else ""
            out.append(f"{pad}[b]{nm.group(2)}.[/b] {inline_md_to_bbcode(nm.group(3).strip())}")
            i += 1
            continue

        # 8. Standalone pure <img ... /> hero line (outside tables)
        if re.match(r"^<img\s+[^>]*?src=\"([^\"]+)\"[^>]*?/?>$", stripped):
            src_m = re.search(r'src="([^"]+)"', stripped)
            if src_m:
                out.append(f"[div align=center][img={src_m.group(1).strip()} width=680][/div]")
                i += 1
                continue

        # 9. Regular text or blank line
        if stripped == "":
            out.append("")
        else:
            out.append(inline_md_to_bbcode(line))
        i += 1

    # Collapse 3+ consecutive blank lines down to max 1 blank line
    joined = "\n".join(out)
    joined = re.sub(r"\n{3,}", "\n\n", joined).strip() + "\n"
    return joined


def validate_bbcode(bbcode_text):
    tag_pairs = [
        ("[b]", "[/b]"),
        ("[color=", "[/color]"),
        ("[bgcolor=", "[/bgcolor]"),
        ("[size=", "[/size]"),
        ("[url=", "[/url]"),
        ("[table", "[/table]"),
        ("[tr]", "[/tr]"),
        ("[td", "[/td]"),
        ("[quote]", "[/quote]"),
        ("[div", "[/div]"),
    ]
    for open_tag, close_tag in tag_pairs:
        opens = bbcode_text.count(open_tag)
        closes = bbcode_text.count(close_tag)
        assert opens == closes, f"Unbalanced BBCode tag pair {open_tag} ({opens}) != {close_tag} ({closes})"

    for forbidden in ("<details", "<summary", "<img", "<table", "<tr", "<td"):
        assert forbidden not in bbcode_text, f"Raw HTML tag leaked into BBCode: {forbidden}"

    github_imgs = re.findall(r"\[img=https://raw\.githubusercontent\.com/ziyuefan/EventAlertModRemake/main/\.AI/ScreenShot/[^\]]+\]", bbcode_text)
    unique_imgs = set(re.findall(r"\[img=(https://raw\.githubusercontent\.com/ziyuefan/EventAlertModRemake/main/\.AI/ScreenShot/[^\s\]]+)", bbcode_text))
    assert len(github_imgs) >= 30, f"Expected >= 30 GitHub screenshot [img=...] tags, got {len(github_imgs)}"
    assert len(unique_imgs) == 30, f"Expected 30 unique GitHub screenshot URLs, got {len(unique_imgs)}"
    return len(github_imgs)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    root_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    readme_path = os.path.join(root_dir, "README.md")
    out_deploy = os.path.join(root_dir, "Deploy", "BAHAMUT-README.bbcode.txt")
    out_root = os.path.join(root_dir, "BAHAMUT-README.bbcode.txt")

    with open(readme_path, "r", encoding="utf-8") as f:
        md_text = f.read()

    bbcode_text = convert_readme_to_bbcode(md_text)
    img_count = validate_bbcode(bbcode_text)

    for dest in (out_deploy, out_root):
        with open(dest, "w", encoding="utf-8", newline="\r\n") as f:
            f.write(bbcode_text)
        print(f"[OK] Generated: {dest} ({os.path.getsize(dest):,} bytes)")

    print(f"[SUCCESS] Bahamut BBCode tag balance & {img_count} GitHub Raw image checks passed!")


if __name__ == "__main__":
    main()
