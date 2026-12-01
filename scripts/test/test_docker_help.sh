#!/usr/bin/env bash
# shellcheck disable=SC1090,SC1091
# docker.sh 的「說明」「常見問題排查」（選單行程接縫）與 README 腳本表（decision-log 2026-12-01）。
# 期望值一律寫死字面值。
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$here/helpers.sh"
dkr="$here/../docker.sh"
readme="$here/../../README.md"

help="$(printf '3\nq\n' | bash "$dkr" 2>&1)"
fix="$(printf '4\nq\n' | bash "$dkr" 2>&1)"

for k in "docker.io" "docker-compose-v2" "docker-offline.tar.gz" "【有網路的電腦】" "【GitLab 伺服器】" "scp" "iptables" "ufw" "gitlab-container.sh" "runner.sh"; do
    assert_contains "$help" "$k" "說明含：$k"
done
for k in "systemctl status docker" "systemctl enable --now docker" "docker compose version" "docker-compose-v2" "dpkg -i" "尚未在實機試跑"; do
    assert_contains "$fix" "$k" "排查含：$k"
done
# GitLab 容器的內容留在 gitlab-container.sh
for k in "遷移" "逐站升級" "18.11" "compose.yaml" "purge"; do
    assert_not_contains "$help$fix" "$k" "說明與排查不含 GitLab 容器的內容：$k"
done
for k in "已驗證" "已實測" "Docker 版本"; do
    assert_not_contains "$help$fix" "$k" "說明與排查不含：$k"
done

assert_contains "$(grep '\[docker.sh\]' "$readme")" "Docker 離線包" "README 的 docker.sh 列寫明 Docker 離線包"
assert_not_contains "$(grep '\[docker.sh\]' "$readme")" "逐站升級" "README 的 docker.sh 列不再列 GitLab 容器動作"
