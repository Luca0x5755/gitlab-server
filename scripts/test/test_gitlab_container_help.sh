#!/usr/bin/env bash
# shellcheck disable=SC1090,SC1091
# gitlab-container.sh 的「說明」「常見問題排查」（選單行程接縫）與 README 腳本表（ISSUE-008，PR-DKR-30、PR-DKR-32）。
# 期望值一律寫死字面值。
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$here/helpers.sh"
glc="$here/../gitlab-container.sh"
readme="$here/../../README.md"

menu="$(printf 'q\n' | bash "$glc" 2>&1)"
assert_contains "$menu" "6) 說明" "選單含「說明」"
assert_contains "$menu" "7) 常見問題排查" "選單含「常見問題排查」"
for k in "Docker 離線包" "安裝 Docker"; do
    assert_not_contains "$menu" "$k" "選單不含 Docker 本身的動作：$k（在 docker.sh）"
done

help="$(printf '6\nq\n' | bash "$glc" 2>&1)"
fix="$(printf '7\nq\n' | bash "$glc" 2>&1)"

# 整體順序：步驟名稱在「整體順序」段落內依序出現（位置遞增）。
# 從該段落起算，避免先印出的選單或開頭的注意事項搶先命中。
order="${help#*整體順序}"
pos_prev=-1
for k in "打包 GitLab 映像包" "安裝 Docker" "遷移" "移除舊 deb" "逐站升級"; do
    rest="${order#*"$k"}"
    if [ "$rest" = "$order" ]; then pos=-2; else pos=$((${#order} - ${#rest})); fi
    if [ "$pos" -gt "$pos_prev" ]; then _t_pass; else _t_fail "說明的順序：$k" "位置 $pos 未大於 $pos_prev"; fi
    pos_prev=$pos
done
for k in "18.11" "Upgrade Path Tool" "PostgreSQL 17" "2222" "git clone ssh://git@" "宿主機 sshd 的 22" "Git SSH 埠" "GitLab 容器" "掛載目錄" "GitLab 映像包" "尚未在實機試跑" "不可逆" "機外備份"; do
    assert_contains "$help" "$k" "說明含：$k"
done
for k in "update-permissions" "docker restart gitlab" "docker logs gitlab" "stat: missing operand" "磁碟空間" "不可逆" "機外備份" "尚未在實機試跑"; do
    assert_contains "$fix" "$k" "排查含：$k"
done
for k in "/srv/gitlab/compose.yaml" "GLC_COMPOSE_DIR" "手改會被覆寫" "docker-compose-v2"; do
    assert_contains "$help" "$k" "說明含：$k（ADR 0003）"
done
assert_contains "$fix" "docker compose -f /srv/gitlab/compose.yaml" "排查以 compose 檔操作容器"
for k in "docker run" "docker stop" "docker rm"; do
    assert_not_contains "$help$fix" "$k" "說明與排查不再教 $k（容器由 compose 檔管理）"
done
for k in "已驗證" "已實測" "Docker 版本" "volume" "升級包"; do
    assert_not_contains "$help$fix" "$k" "說明與排查不含：$k"
done

# 安裝 Docker 改在 docker.sh：指向它的選單，不再用本腳本已不存在的編號
assert_contains "$help" "docker.sh 選單 1" "說明指向 docker.sh 打包 Docker 離線包"
assert_contains "$help" "docker.sh 選單 2" "說明指向 docker.sh 安裝 Docker"
assert_contains "$fix" "docker.sh 選單 1" "排查指向 docker.sh 重打 Docker 離線包"
for k in "選單 8" "選單 9"; do
    assert_not_contains "$help$fix$(cat "$glc")" "$k" "不引用已不存在的$k"
done

assert_contains "$(grep '\[gitlab-container.sh\]' "$readme")" "scripts/gitlab-container.sh" "README 腳本表有 gitlab-container.sh"
for s in install.sh nginx.sh upgrade.sh; do
    assert_contains "$(grep "\[$s\]" "$readme")" "僅適用 deb" "README 的 $s 標明僅適用 deb"
done
