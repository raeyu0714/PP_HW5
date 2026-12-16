# PP_HW5 · UCX transport observation

以 [NTHU-LSALAB/UCX-lsalab pp2024](https://github.com/NTHU-LSALAB/UCX-lsalab/tree/84e459e73df4f02aecd044c44e4584d88f4b9b0e) 為基準。程式修改都在 `hw5.diff`，可直接用 `git apply` 套用。請依課程自行撰寫程式碼的規定使用。

## 在 Nova 一次跑完

在登入節點、Slurm allocation 外執行 `./nova.sh`。腳本會執行 build.sh 並安裝到 `$HOME/ucx-pp`，接著依序等待兩個 mixed 分區的工作完成，最後執行一次官方 ucx-judge。請保持連線。預設每組 OSU 跑三次，快速試跑可用 `REPEATS=1 ./nova.sh`。

| 報告項目 | 測試 |
|---|---|
| §1 | 兩個節點各一個 rank，以預設設定執行 send_recv，見 remote.log |
| §2 | TCP hello、同節點 all 收發、info log，以及 trace_ep.c 用 self 觀察輸出在哪個 UCP API 內發生 |
| §3 | 單節點兩個 ranks 比較未設 UCX_TLS、tcp、sm,self，輪替順序，保留 OSU 預設訊息大小 |
| 加分 | 兩節點各一個 rank，以 TCP 測 osu_latency 及 osu_bw |

每次結果獨立存在 `results/日期時間-識別碼/`，預設不會推到 GitHub。

- `checks.txt` 是本地檢查。官方分數請看 `judge.log`，腳本只檢查 judge 指令退出狀態。
- `raw.csv` 和 `summary.csv` 包含訊息大小、各輪讀值與中位數、最小值、最大值。latency 單位為 µs，bw 為 MB/s。
- `latency.svg` 和 `bw.svg` 可用瀏覽器開啟。只畫重複次數完整且中位數大於零的資料。
- `transports.csv` 列出觀察到的配置與 lanes。跨 rank 的輸出順序不固定。原始輸出、裝置資訊、作業記錄與 Git 版本都保留在同一目錄。
- 如果有 FAIL，先看對應的 log 和 single / multi 作業記錄。可使用 `python3 summarize.py 結果目錄 3` 重新分析，最後的數字需與執行次數相同。

## 僅編譯和評測

在本倉庫根目錄執行。首次會下載指定版本，套用 patch 並安裝到 `$HOME/ucx-pp`。請先確認該目錄沒有需要保留的其他版本。

```bash
./build.sh
module load mpi/openmpi/ucx-pp
ucx-judge
```

## Nova 範例

```bash
cd UCX-lsalab/test/mpi
salloc -n 1 mpiucx -np 1 -x UCX_TLS=tcp ./mpi_hello.out
salloc -n 2 mpiucx -np 2 -x UCX_TLS=all ./send_recv.out
```

第一組應顯示 `UCX_TLS=tcp` 以及含有 `self cfg#0 tag(tcp/…)` 的一行。第二組應能收發訊息並顯示各 rank 的設定。位址、介面、傳輸組合及各 rank 的輸出順序由執行環境決定。

## 實作與測試範圍

- UCP 在新增非內部 endpoint configuration 時沿用 `ucp_worker_print_used_tls` 的 lane 分析及字串。兩種 `UCX_PROTO_ENABLE` 設定都會輸出。重用配置時直接返回，收發路徑沒有新增列印。
- 第一行由 `ucp_config_print` 呼叫 UCS parser。專用旗標只讀取當下的 `UCX_TLS` 環境變數，未設定時印出預設值 `all`。不追蹤程式透過 API 覆寫的值。
- 第二行使用 UCX 選好的傳輸資源，表示該配置可使用的 lanes，無法據此判定單一訊息實際走過哪一條 lane。以 stdout 的鎖維持同一程序內兩行的順序。
- 在有 Open MPI UCX PML 的環境，可從倉庫根目錄執行 `./test.sh`。它會測試單行程的 self、包含清單、排除清單與兩種協定設定。完整 TCP 和跨行程測試請使用上方 Nova 指令。
