#!/usr/bin/env bash
# Docker 選單腳本：打包 Docker 離線包、在【GitLab 伺服器】安裝並啟用 Docker。只有互動選單，不收參數。
# GitLab 容器（映像包、遷移、逐站升級）在 gitlab-container.sh；兩者都以本腳本裝好的 Docker 為前提。
# 頂層只定義函式，不執行任何動作；`set -euo pipefail` 與 `cd` 都在 main 內，
# 所以測試可以 source 本檔取得函式而不啟動選單。

_dkr_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "$_dkr_dir/lib/common.sh"

# ── 動作 ─────────────────────────────────────────────────────────────────────

# 【有網路的電腦】打 Docker 離線包：docker.io、docker-compose-v2（GitLab 容器由 compose 檔管理，ADR 0003）
# 與其全部相依的 .deb（解析與下載是與 runner.sh 共用的 docker_download_debs；runner.sh 不帶 compose）。
# 檔名預設 docker-offline.tar.gz，與 runner.sh 的 runner-offline.tar.gz 分開，不互相覆蓋。
docker_build_offline() {
    local tarball stage rc=0
    require_machine online
    require_cmds apt-get apt-cache tar
    tarball="$(ask_param GLC_DOCKER_TAR "Docker 離線包輸出路徑" "$(sudo_home_dir)/docker-offline.tar.gz" valid_local_path)" \
        || die "離線包路徑不合法。"
    stage="$(mktemp -d "${TMPDIR:-/tmp}/docker-offline.XXXXXX")" || die "建立暫存目錄失敗。"
    # 在 `|| rc=$?` 內 set -e 會失效，所以每步都明確檢查。
    if docker_download_debs "$stage" docker-compose-v2 && pack_offline "$stage" "$tarball"; then
        echo "✓ 已產生 Docker 離線包：$tarball（請以 scp 傳到【GitLab 伺服器】）"
    else
        rc=1
    fi
    rm -rf "$stage"
    return "$rc"
}

# 【GitLab 伺服器】解開 Docker 離線包、dpkg -i 安裝並啟用 docker 服務。
# 用 ubuntu 角色：安裝 Docker 發生在 GitLab 容器之前，不要求 /opt/gitlab。
docker_install_offline() {
    local tarball dir rc=0
    require_machine ubuntu dpkg tar systemctl
    require_root
    tarball="$(ask_param GLC_DOCKER_TAR "Docker 離線包路徑" "$(sudo_home_dir)/docker-offline.tar.gz" valid_local_path)" \
        || die "離線包路徑不合法。"
    [ -f "$tarball" ] || die "找不到離線包：$tarball"
    dir="$(mktemp -d "${TMPDIR:-/tmp}/docker-install.XXXXXX")" || die "建立暫存目錄失敗。"
    unpack_offline_tar "$tarball" "$dir" || { rm -rf "$dir"; die "離線包無法安全解開：$tarball"; }
    install_debs_in "$dir" || rc=$?
    rm -rf "$dir"
    [ "$rc" -ne 100 ] || return 0 # 使用者取消：已說明，不算失敗
    [ "$rc" -eq 0 ] || return "$rc"
    docker_enable_service
    echo "✓ 已安裝 Docker。下一步：gitlab-container.sh 選單 2 載入 GitLab 映像包。"
}

# ── 說明與排查 ───────────────────────────────────────────────────────────────
# 只描述已實作的行為。apt、dpkg、systemd 的真實動作都只用假指令測過，尚未在實機試跑；文字內如實標明。

show_help() {
    cat <<'TXT'
【說明】Docker（離線安裝）
本腳本只負責打包 Docker 離線包，並把 Docker 裝到斷網的【GitLab 伺服器】。
注意：apt、dpkg、systemd 的真實動作只用假指令測過，尚未在實機試跑。

步驟：
  1（【有網路的電腦】）打包 Docker 離線包：docker.io、docker-compose-v2 與其全部相依的 .deb，
    預設輸出 ~/docker-offline.tar.gz。有網路的電腦應與伺服器同為 Ubuntu 24.04，相依版本才會吻合。
  scp 把離線包傳到【GitLab 伺服器】。
  2（【GitLab 伺服器】，root）安裝 Docker：列出 .deb、確認後 dpkg -i，再啟用並啟動 docker 服務。

之後：
  GitLab 容器的其餘步驟改用 gitlab-container.sh；它要求 docker 與 docker compose 都可用。
  runner.sh 的離線包自帶 docker.io（不含 docker-compose-v2），與本腳本的離線包分開，不互相覆蓋。

Docker 發佈的埠會直接寫 iptables，ufw 規則擋不住；要限制來源網段請另行處理。
TXT
}

show_troubleshooting() {
    cat <<'TXT'
【常見問題排查】（以下尚未在實機試跑，指令請依實際輸出判斷）
  安裝時相依錯誤（dpkg -i 失敗）：
    離線包缺相依，或有網路的電腦與伺服器的 Ubuntu 版本不同。在【有網路的電腦】重跑選單 1 再安裝。
  安裝後 docker 服務沒有起來（出現 ⚠ 無法啟動 docker 服務）：
    systemctl status docker 看狀態、journalctl -u docker 看原因；排除後 systemctl enable --now docker。
  docker compose 不可用（docker compose version 失敗）：
    離線包缺 docker-compose-v2（例如拿 runner.sh 的離線包裝的）。重跑選單 1 打包，再執行選單 2。
  離線包無法安全解開：
    檔案損壞或傳輸不完整；重新 scp，或在【有網路的電腦】重跑選單 1。
TXT
}

# ── 選單 ─────────────────────────────────────────────────────────────────────

show_menu() {
    cat <<'TXT'
=== Docker（離線安裝）===
  1) 打包 Docker 離線包                【有網路的電腦】
  2) 安裝 Docker（含啟用服務）          【GitLab 伺服器】
  3) 說明
  4) 常見問題排查
  q) 離開
TXT
}

dispatch() {
    case "$1" in
        1) docker_build_offline ;;
        2) docker_install_offline ;;
        3) show_help ;;
        4) show_troubleshooting ;;
        *) echo "✗ 無此選項：$1" >&2 ;;
    esac
}

# ── 入口（頂層不得執行任何動作；被 source 時不啟動）──────────────────────────

main() {
    set -euo pipefail
    reject_args "$@"
    cd "$(dirname "$_dkr_dir")"
    menu_loop
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
