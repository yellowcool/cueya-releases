#!/bin/bash
# cueya Beta · macOS Apple Silicon
# 仅在最后一行调用安装函数，避免管道下载中断时执行半份安装流程。
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 022
repo=yellowcool/cueya-releases
releases="https://github.com/$repo/releases"
tmp=''
stage=''

fail() { printf 'cueya：%s\n' "$*" >&2; exit 1; }
cleanup() {
    if [[ -n "$stage" ]]; then /bin/rm -r -- "$stage" || :; fi
    if [[ -n "$tmp" ]]; then /bin/rm -r -- "$tmp" || :; fi
}
fetch() {
    /usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' \
        --connect-timeout 10 --max-time "$3" --retry 2 -o "$2" "$1"
}

# GitHub 的 latest 不包含预发布版本。按标签里的数字比较，beta.10 高于 beta.9。
select_beta() {
    /usr/bin/osascript -l JavaScript - "$tmp"/page-*.json <<'JXA'
ObjC.import('Foundation')
function run(paths) {
    var best = null, more = false
    function newer(a, b) {
        for (var i = 1; i <= 4; i++) {
            if (+a[i] !== +b[i]) return +a[i] > +b[i]
        }
        return false
    }
    paths.forEach(function(path, i) {
        var raw = $.NSString.stringWithContentsOfFileEncodingError(path, 4, null)
        var page = JSON.parse(ObjC.unwrap(raw))
        if (!Array.isArray(page)) throw new Error('无法识别 GitHub 版本列表')
        if (i === paths.length - 1) more = page.length === 100
        page.forEach(function(r) {
            if (r.draft !== false || r.prerelease !== true || !r.published_at) return
            var v = /^v(\d+)\.(\d+)\.(\d+)-beta\.(\d+)$/.exec(r.tag_name)
            if (v && (!best || newer(v, best.v))) best = {v:v, assets:r.assets}
        })
    })
    if (more) return 'NEXT'
    if (!best) return 'EMPTY'
    var version = best.v.slice(1,4).join('.')
    var name = 'cueya-' + version + '-arm64.zip'
    var files = best.assets.filter(function(a) {return a.name === name})
    if (files.length !== 1 || files[0].state !== 'uploaded' ||
        !/^sha256:[a-f0-9]{64}$/.test(files[0].digest || '')) return 'INCOMPLETE'
    return [best.v[0], version, name, files[0].digest.slice(7)].join(' ')
}
JXA
}

get_beta() {
    local page=1 json result
    while :; do
        printf -v json '%s/page-%06d.json' "$tmp" "$page"
        if ! fetch "https://api.github.com/repos/$repo/releases?per_page=100&page=$page" "$json" 30 2>"$tmp/error"; then
            # 未发布首包时，即使 API 限流，也可通过空的公开发布订阅确认。
            if [[ "$page" == 1 ]] && fetch "$releases.atom" "$tmp/feed" 15 2>/dev/null &&
                grep -Fq "$releases</id>" "$tmp/feed" && grep -Fq '</feed>' "$tmp/feed" &&
                ! grep -q '<entry' "$tmp/feed"; then
                fail "尚未发布首个 Beta 安装包。发布后请重新运行同一条命令。"
            fi
            cat "$tmp/error" >&2
            fail "暂时无法查询版本，可能是网络异常或 GitHub 限流。请稍后重试，或查看 $releases"
        fi
        result=$(select_beta) || fail "版本列表解析失败，请稍后重试。"
        case "$result" in
            NEXT) page=$((page+1)) ;;
            EMPTY) fail "尚无可安装的 Beta 版本。发布后请重新运行同一条命令。" ;;
            INCOMPLETE) fail "最新 Beta 缺少匹配的 ZIP 或 SHA-256 校验值，已停止安装。" ;;
            *) read -r tag version filename digest <<< "$result"; return ;;
        esac
    done
}

check_closed() {
    local rc
    pgrep -a -x cueya >/dev/null && fail "请先在 cueya 中按 ⌘Q 完全退出，再运行安装命令。" || rc=$?
    [[ "$rc" == 1 ]] || fail "无法确认 cueya 是否正在运行。"
}
field() { /usr/bin/plutil -extract "$2" raw -o - "$1/Contents/Info.plist"; }
check_identity() {
    [[ -d "$1" && ! -L "$1" && ! -L "$1/Contents" &&
       "$(field "$1" CFBundleIdentifier)" == dev.cueya.workbench &&
       "$(field "$1" CFBundleExecutable)" == cueya ]] || fail "无法确认应用身份，已停止安装。"
}

install_beta() {
    [[ "$(uname -s)" == Darwin && "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null)" == 1 ]] ||
        fail "当前仅支持搭载 Apple 芯片的 Mac。"
    [[ "$EUID" != 0 && "$HOME" == /* && "$HOME" != / ]] || fail "请用普通用户运行，无需 sudo。"
    tmp=$(mktemp -d /tmp/cueya-download.XXXXXXXX)
    trap cleanup EXIT
    trap 'exit 1' INT TERM HUP
    echo '正在查询 cueya Beta…'
    get_beta
    check_closed
    local dir="$HOME/Applications" target app hash min current mode=4
    if [[ -e /Applications/cueya.app || -L /Applications/cueya.app ]]; then
        [[ ! -e "$dir/cueya.app" && ! -L "$dir/cueya.app" ]] || fail "检测到两份 cueya，请先确认保留哪一份。"
        dir=/Applications
    fi
    target="$dir/cueya.app"
    if [[ -e "$target" || -L "$target" ]]; then
        check_identity "$target"
        [[ -O "$target" ]] || fail "当前用户不是已有应用的所有者，请手动检查 $target"
        mode=2
    fi
    echo "正在下载 $tag 并校验…"
    fetch "$releases/download/$tag/$filename" "$tmp/app.zip" 300 || fail "下载失败，原安装未变。"
    hash=$(shasum -a 256 "$tmp/app.zip")
    [[ "${hash%% *}" == "$digest" ]] || fail "安装包 SHA-256 校验失败，原安装未变。"
    zipinfo -1 "$tmp/app.zip" | awk '/(^|\/)\.\.(\/|$)|\\/{exit 1} !/^(cueya\.app|__MACOSX)\//{exit 1}' ||
        fail "安装包结构异常。"
    mkdir -p "$dir"
    stage=$(mktemp -d "$dir/.cueya-install.XXXXXXXX") || fail "无法写入 $dir"
    ditto -x -k "$tmp/app.zip" "$stage" || fail "解压失败，原安装未变。"
    app="$stage/cueya.app"
    check_identity "$app"
    [[ "$(field "$app" CFBundleShortVersionString)" == "$version" &&
        -x "$app/Contents/MacOS/cueya" && -x "$app/Contents/Resources/bin/cueya-team" ]] ||
        fail "版本不匹配或应用不完整。"
    file -b "$app/Contents/MacOS/cueya" | grep -q 'arm64' || fail "应用架构不匹配。"
    codesign --verify --deep --strict "$app" || fail "应用签名完整性检查失败。"
    min=$(field "$app" LSMinimumSystemVersion)
    current=$(sw_vers -productVersion)
    awk -v a="$current" -v b="$min" 'BEGIN {
        if (b !~ /^[0-9]+(\.[0-9]+)*$/) exit 1
        split(a,x,"."); split(b,y,".")
        for(i=1;i<=3;i++) if(x[i]+0!=y[i]+0) exit (x[i]+0<y[i]+0)
    }' || fail "此版本需要 macOS $min 或更高版本。"
    check_closed
    if [[ "$mode" == 2 ]]; then check_identity "$target"; fi
    # 同卷原子交换，或只在目标不存在时新建。失败时原应用保持原位。
    /usr/bin/osascript -l JavaScript - "$app" "$target" "$mode" <<'JXA' || fail "无法替换应用，原安装未变。"
ObjC.bindFunction('renamex_np', ['int', ['char *','char *','int']])
function run(args) {
    if ($.renamex_np(args[0],args[1],Number(args[2])) !== 0) throw new Error('安装目录不可写或已变化')
}
JXA
    printf '已安装 cueya %s 到 %s\n请从 Finder 打开。Beta 未经 Apple 公证。\n' "$tag" "$target"
}
install_beta
