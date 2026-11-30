"""Interactive product setup. Run from a generated repository with make init."""

import fcntl
import json
import os
import re
import stat
import sys
import tempfile
from pathlib import Path

from release_notes import VERSION

CONFIG = Path("Config/App.xcconfig")
README = Path("README.md")
ENVIRONMENT = Path(".codex/environments/environment.toml")
FIELDS = (
    ("APP_NAME", "产品名称", "用于应用菜单和 .app 文件名，例如「拾页 Folio」。", r"[^\W_][\w .+&'’()-]*"),
    ("APP_BUNDLE_ID", "Bundle ID", "使用自己的反向域名，例如 com.studio.folio。", r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+"),
    ("UPDATE_REPOSITORY", "更新仓库", "填写公开 GitHub 仓库 owner/repo。留空可稍后配置，输入 - 可清除。", r"(?:[A-Za-z0-9][A-Za-z0-9-]*/(?!\.{1,2}$)[A-Za-z0-9_.-]+)?"),
    ("MARKETING_VERSION", "版本号", "使用三段数字，例如 0.1.0。", VERSION),
    ("CURRENT_PROJECT_VERSION", "构建号", "填写正整数，每次发布时递增。", r"[1-9][0-9]*"),
)


def style(text, code):
    if sys.stdout.isatty() and "NO_COLOR" not in os.environ and os.environ.get("TERM") != "dumb":
        return f"\033[{code}m{text}\033[0m"
    return text


def ask(field, index, default):
    key, label, hint, pattern = field
    print(f"\n{style(f'{index}/{len(FIELDS)}', '36')}  {style(label, '1')}\n     {hint}")
    prompt = f"     {style('›', '36')} " + (f"[{default}] " if default else "")
    while True:
        value = input(prompt).strip() or default
        if key == "UPDATE_REPOSITORY" and value == "-":
            return ""
        if re.fullmatch(pattern, value):
            return value
        print(style("     请输入符合上方格式的值。", "33"))


def assignments(config):
    """Locate exact value spans, leaving comments and unrelated settings intact."""
    found = {}
    for key, *_ in FIELDS:
        pattern = (rf"^(?P<assignment>[ \t]*{key}[ \t]*=)(?P<spacing>[ \t]*)"
                   r"(?P<value>[^\r\n]*?)(?P<suffix>[ \t]*(?://[^\r\n]*)?)(?=\r?$)")
        matches = list(re.finditer(pattern, config, flags=re.MULTILINE))
        if len(matches) != 1:
            raise ValueError(f"{CONFIG} 应包含一行明确的 {key} 设置。")
        found[key] = matches[0]
    return found


def replace_values(config, matches, values):
    for key, match in sorted(matches.items(), key=lambda item: item[1].start(), reverse=True):
        value = values[key]
        if value != match["value"]:
            line = match["assignment"]
            if value:
                line += (match["spacing"] or " ") + value
            if match["suffix"].strip():
                line += " " + match["suffix"] if match["suffix"].startswith("//") else match["suffix"]
            config = config[:match.start()] + line + config[match.end():]
    return config


def personalized_files(originals, old_name, settings, config):
    name = settings["APP_NAME"]
    result = {CONFIG: config}
    if README in originals:
        heading, separator, body = originals[README].partition("\n")
        if heading.rstrip("\r") in {"# Swift macOS App Template", "# " + old_name}:
            result[README] = "# " + name + ("\r" if heading.endswith("\r") else "") + separator + body
    if ENVIRONMENT in originals:
        # Only the environment title is managed. Actions have their own name keys.
        first_table = re.search(r"^\s*\[", originals[ENVIRONMENT], flags=re.MULTILINE)
        boundary = first_table.start() if first_table else len(originals[ENVIRONMENT])
        header = originals[ENVIRONMENT][:boundary]
        for title in ("Swift macOS App", old_name):
            current = json.dumps(title, ensure_ascii=False)
            new = json.dumps(name, ensure_ascii=False)
            header, count = re.subn(rf'^(name[ \t]*=[ \t]*){re.escape(current)}(?=[ \t]*(?:#|\r?$))',
                                    lambda m: m[1] + new, header, count=1, flags=re.MULTILINE)
            if count:
                break
        result[ENVIRONMENT] = header + originals[ENVIRONMENT][boundary:]
    return result


def write_atomic(path, text):
    mode = stat.S_IMODE(path.stat().st_mode)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as temp:
        staged = Path(temp.name)
        try:
            temp.write(text.encode("utf-8"))
            temp.flush()
            os.fchmod(temp.fileno(), mode)
            os.replace(staged, path)
        finally:
            staged.unlink(missing_ok=True)


def save(root, originals, changes):
    # Lock the directory inode so replacing the config doesn't invalidate the lock.
    directory = os.open(root / CONFIG.parent, os.O_RDONLY)
    written = []
    try:
        fcntl.flock(directory, fcntl.LOCK_EX)
        for path, original in originals.items():
            if (root / path).read_bytes().decode("utf-8") != original:
                raise ValueError(f"{path} 在填写期间有修改，请重新运行 make init。")
        try:
            for path, text in changes.items():
                write_atomic(root / path, text)
                written.append(path)
        except BaseException:
            for path in reversed(written):
                write_atomic(root / path, originals[path])
            raise
    finally:
        os.close(directory)


def main(root):
    originals = {path: (root / path).read_bytes().decode("utf-8")
                 for path in (CONFIG, README, ENVIRONMENT) if path == CONFIG or (root / path).is_file()}
    matches = assignments(originals[CONFIG])
    defaults = {key: match["value"] for key, match in matches.items()}
    if defaults["APP_BUNDLE_ID"] == "com.example.swift-starter":
        defaults["APP_BUNDLE_ID"] = ""
        if defaults["APP_NAME"] == "Swift Starter":
            defaults["APP_NAME"] = ""
            if root.name != "swift-macos-app-template" and re.fullmatch(FIELDS[0][3], root.name):
                defaults["APP_NAME"] = root.name

    print("\n" + style("◆  macOS 产品初始化", "1;36"))
    print("   回车采用方括号内的值，Ctrl-C 随时退出。")
    values = {field[0]: ask(field, index, defaults[field[0]]) for index, field in enumerate(FIELDS, 1)}
    while True:
        config = replace_values(originals[CONFIG], matches, values)
        updates = personalized_files(originals, matches["APP_NAME"]["value"], values, config)
        changes = {path: text for path, text in updates.items() if text != originals[path]}
        print("\n" + style("── 配置预览 ──", "1;36"))
        for index, (key, label, *_) in enumerate(FIELDS, 1):
            print(f"   {index}  {label}  {values[key] or '关闭'}")
        if not changes:
            print("\n✓ 配置已是最新。")
            return
        print("\n   " + " · ".join(map(str, changes)))
        choice = input(style("   回车保存 · 1–5 修改一项 · n 取消  › ", "1")).strip().lower()
        if choice in ("n", "no"):
            print("已取消。")
            return
        if choice in ("", "y", "yes"):
            break
        if choice in ("1", "2", "3", "4", "5"):
            index = int(choice)
            field = FIELDS[index - 1]
            values[field[0]] = ask(field, index, values[field[0]])
    save(root, originals, changes)
    print("\n" + style("✓ 配置已保存。", "1;32") + "  运行 make setup，然后用 make run 打开应用。")


if __name__ == "__main__":
    try:
        main(Path(__file__).resolve().parents[1])
    except (EOFError, KeyboardInterrupt):
        print("\n已取消。", file=sys.stderr)
        sys.exit(1)
    except (OSError, ValueError) as error:
        sys.exit(str(error))
