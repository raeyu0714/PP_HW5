# PP_HW5 · UCX transport observation

以 [NTHU-LSALAB/UCX-lsalab pp2024](https://github.com/NTHU-LSALAB/UCX-lsalab/tree/84e459e73df4f02aecd044c44e4584d88f4b9b0e) 為基準。程式修改都在 `hw5.diff`，可直接用 `git apply` 套用。請依課程自行撰寫程式碼的規定使用。

## Nova 編譯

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
