Status: Proposed

# GitLab 容器改由腳本產生的 compose 檔管理

## 決定

GitLab 容器不再由 `docker.sh` 直接 `docker run` 啟動，改由 **compose 檔** `/srv/gitlab/compose.yaml`（`GLC_COMPOSE_DIR` 可改）描述與啟動：

1. compose 檔是腳本的管理檔：遷移（選單 5）與逐站升級的每一站都整份重新產生，`image:` 寫死 `gitlab/gitlab-ce:<tag>`，檔頭註明手改會被覆寫。檔內 `name: gitlab` 固定專案名、`container_name: gitlab` 保留容器名。
2. 會重建容器的動作走 compose：啟動與每一站升級用 `docker compose up -d`（停止逾時寫成 `stop_grace_period: 300s`），對齊權限用 `docker compose run --rm gitlab update-permissions`。對既有容器的操作（`exec`、`inspect`、`update`、`start`）照舊用 `docker`。
3. 目前版本以 `docker inspect gitlab` 為準，compose 檔只描述下一次要起的樣子；中斷後重跑以容器為準再重生檔案。
4. 等健康沿用 `docker_wait_healthy` 輪詢，不用 `docker compose up --wait`。
5. `docker-compose-v2` 只打進 `docker.sh` 的 Docker 離線包（`docker_download_debs` 可帶額外套件），Runner 離線包不含；選單 5 前置檢查要求 `docker compose version` 可用。

## 為什麼

- 啟動參數落成伺服器上看得到的一份檔案，管理員不讀腳本也能知道容器怎麼跑，必要時可手動 `docker compose up -d`。
- 掛載目錄、埠、重啟政策只在 compose 檔定義一次，啟動、升級、對齊權限三處共用，不再由 `docker_run_args`／`docker_mount_args` 各自組裝。

## 否決的做法

- **維持 `docker run`**（2026-10-22 的決定）：離線少一個相依，但容器怎麼跑只存在於腳本裡，伺服器上看不到。
- **固定 compose 檔＋`.env` 的 `${GITLAB_TAG}`**：升級只改 `.env`，但打開 compose 檔看不到實際版本，且讓人以為 compose 檔可手改。
- **compose 檔放 `/etc/gitlab`**：可隨設定備份保存，但位在掛載目錄內、與 GitLab 設定混在一起；compose 檔可隨時重生，不需備份。
- **把 `docker-compose-v2` 加進共用下載清單**：Runner 用不到，徒增 Runner 離線包。

## 後果

- 伺服器多一個離線相依 `docker-compose-v2`（Ubuntu universe）。
- `docker_run_args`、`docker_mount_args` 與其測試換成產生 compose 檔的純函式；假 `docker` 需支援 `compose` 子命令。
- 手改 compose 檔會在下次遷移或升級時被覆寫；要長期改參數須改腳本。
- 假設伺服器尚未以 `docker run` 遷移，不提供接管既有容器的路徑。
