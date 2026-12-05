# centos7-cross-build
Rocky Linux 8 上で、CentOS 7 (glibc 2.17) 向け x86_64 クロスコンパイラを crosstool-NG でビルドする Dockerfile 一式。
ビルドはすべてコンテナ内で完結します（rootless Podman 推奨、`sudo`/`--privileged` 不要）。Coverity はライセンスが必要なため含みません。

## 構成

```text
├── Dockerfile            # Rocky 8 + crosstool-NG でツールチェーンをビルド
├── Dockerfile.offline    # 準備済み資材からネットワークなしでビルド
├── crosstool-ng.config   # ct-ng defconfig 形式の設定
├── build.sh              # イメージビルド + out/toolchain へ取り出し
├── prepare-offline.ps1   # Windows + Podman のオンライン資材準備
├── prepare-offline.sh    # 資材準備コンテナで実行するスクリプト
├── prepare-vscode-server.sh # VS Code Server/VSIX のオンライン取得
├── .devcontainer/        # VS Code Dev Container 設定（online/offline）
├── offline-assets/       # ダウンロード済み資材（生成時）
├── samples/              # 動作確認用 C++ サンプルと Makefile
├── rpms/                 # CentOS 7 の RPM（任意）
└── out/                  # 生成物（ホスト側）
```

## 使い方

```bash
./build.sh                 # Docker を使う場合: ENGINE=docker ./build.sh
make -C samples check      # クロスコンパイルと確認
```

ツールチェーンは `out/toolchain/`、sysroot は `out/toolchain/x86_64-centos7-linux-gnu/sysroot` に置かれます。

Podman では中間イメージをキャッシュせず、失敗時もビルド用の中間コンテナを削除します。
ベースイメージ `rockylinux:8` や、以前のビルドで作成済みのイメージは削除しません。

### Windows + Podman Desktop

Podman Desktop で Podman machine を起動し、PowerShell でリポジトリのルートからイメージをビルドします。

```powershell
podman build --layers=false --force-rm --tag centos7-cross-toolchain:local --file Dockerfile .
```

コンパイラは Linux 用のため、Windows 上で直接実行せず、コンテナ内で使用します。サンプルのビルドと確認は次のように実行できます。

```powershell
$repo = (Get-Location).Path
podman run --rm --pids-limit=0 --volume "${repo}:/work" --workdir /work/samples `
  centos7-cross-toolchain:local make TOOLCHAIN=/opt/x86_64-centos7-linux-gnu check
```

`controller 'pids' is not available` で失敗する場合は、Podman machine の cgroup に pids コントローラがないため、上記のように `--pids-limit=0` を付けます。

サンプルの生成物はホストの `samples/` に保存されます。この方法では `out/toolchain/` へのコピーは行いません。

### ビルド済みイメージを使う

ビルド済みのツールチェーンイメージを GitHub Container Registry に公開しています（linux/amd64）。自分でビルドせずにそのまま使えます。

```powershell
podman pull --platform linux/amd64 ghcr.io/fangface-hub/centos7-cross-toolchain:latest
$repo = (Get-Location).Path
podman run --rm --pids-limit=0 --volume "${repo}:/work" --workdir /work/samples `
  ghcr.io/fangface-hub/centos7-cross-toolchain:latest make TOOLCHAIN=/opt/x86_64-centos7-linux-gnu check
```

Docker の場合は `podman` を `docker` に読み替えます（`--pids-limit=0` は不要）。

ネットワークに接続できない環境へは、接続できる環境でイメージを保存して持ち込みます。

```powershell
podman save --output centos7-cross-toolchain.tar ghcr.io/fangface-hub/centos7-cross-toolchain:latest
podman load --input centos7-cross-toolchain.tar
```

読み込み後はネットワークなし（`--network=none`、`--pull=never`）で利用できます。コンテナエンジン（Podman または Docker）は必要です。

### CentOS 7 コンテナで実行確認

生成した `samples/hello` を、実際の CentOS 7 コンテナで実行します。ネットワーク接続時に `centos:7` を取得しておけば、以降はオフラインでも実行できます。

```powershell
$repo = (Get-Location).Path
podman pull --platform linux/amd64 docker.io/library/centos:7
podman run --rm --pids-limit=0 --pull=never --network=none --volume "${repo}:/work:ro" `
  centos:7 cat /etc/redhat-release
podman run --rm --pids-limit=0 --pull=never --network=none --volume "${repo}:/work:ro" `
  centos:7 ldd --version
podman run --rm --pids-limit=0 --pull=never --network=none --volume "${repo}:/work:ro" `
  centos:7 /work/samples/hello
$LASTEXITCODE
```

`/etc/redhat-release` が CentOS 7、`ldd` のバージョンが 2.17 で、`hello from centos7 cross toolchain` と表示され、終了コードが `0` であれば確認できています。
PowerShell から `sh -c` に複数のコマンドを渡すと、引数の引用符の扱いによって意図どおりに実行されない場合があるため、個別に実行します。
Podman machine のカーネルが新しくても、glibc 2.17 向けにビルドしたバイナリは動作します。

### Windows でオフラインビルド

ネットワーク接続時に Podman machine を起動し、PowerShell でリポジトリのルートから実行します。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\prepare-offline.ps1
```

Rocky Linux 8 のベースイメージ、ビルドに必要なパッケージ、crosstool-NG と設定に対応するソースを取得し、`offline-assets/rootfs.tar` にまとめます。準備にはインターネット接続と十分な空き容量が必要です。一時コンテナは削除され、ベースイメージは保持されます。ビルド用の Linux 環境は `amd64` です。

準備完了後、ネットワークを切断して以下を実行します。

```powershell
podman build --pull=never --network=none --layers=false --force-rm `
  --tag centos7-cross-toolchain:local --file Dockerfile.offline .
```

オフラインビルドは追加ダウンロードを禁止します。設定を変更した場合は、再度オンラインで資材を準備してください。成功後の使用方法は上記の Windows + Podman Desktop と同じです。`offline-assets/` は Git 管理対象外で、不要になったら削除できます。

## 自分のアプリで使う

`samples/Makefile` を参考に以下を指定します。

```makefile
CROSS_COMPILE ?= /path/to/out/toolchain/bin/x86_64-centos7-linux-gnu-
SYSROOT ?= /path/to/out/toolchain/x86_64-centos7-linux-gnu/sysroot
CFLAGS   += --sysroot=$(SYSROOT)
CXXFLAGS += --sysroot=$(SYSROOT)
LDFLAGS  += --sysroot=$(SYSROOT) -static-libstdc++ -static-libgcc
```

## 動作確認

```bash
file ./app
readelf -h ./app | grep -E 'Class|Machine|Type'
readelf -l ./app | grep interpreter     # /lib64/ld-linux-x86-64.so.2
readelf -d ./app | grep -E 'NEEDED|RPATH|RUNPATH'
objdump -T ./app | grep -oE 'GLIBC(XX)?_[0-9.]+' | sort -uV   # GLIBC_2.17 以下
```

`GLIBC_2.18` 以降が出る場合、sysroot / GCC / リンクライブラリが Rocky 8 側を向いています。

## 注意点

- glibc 2.17 は古く、新しい GCC/binutils との組み合わせにはパッチや調整が必要な場合があります。
  設定は crosstool-NG 1.25.0 の CentOS 7 サンプル（Linux 3.10 / glibc 2.17）に基づき、GCC 4.9 / binutils 2.26 を明示しています。
- zlib 1.2.12 は公式の旧版アーカイブから取得し、SHA-512 を検証します。
  crosstool-NG のビルド失敗時は詳細ログの末尾を表示します。
- C++ は CentOS 7 の libstdc++ に無い `GLIBCXX_*` を要求しないよう、`-static-libstdc++` を使うか ABI 互換構成にします。
- CentOS 7 の RPM をホストに展開しないでください。

## VS Code Dev Container

VS Code で開き「Reopen in Container」（Dev Containers 拡張）を実行すると、`Dockerfile` からツールチェーン入りコンテナが生成されます（初回はビルドに時間がかかります）。リポジトリは `/work` にマウントされ、`make -C samples check` を実行できます。コンテナ内では `TOOLCHAIN=/opt/x86_64-centos7-linux-gnu` が設定済みで、`Ctrl+Shift+B` で `samples` をビルド（`.vscode/tasks.json`）、IntelliSense はクロスコンパイラを参照します（`.vscode/c_cpp_properties.json`）。

### オフラインの Dev Container

1. オンライン環境で `./prepare-offline.ps1` と `./prepare-vscode-server.sh` を実行し、`offline-assets/` を準備する。
2. オフライン環境でツールチェーンイメージを作成する: `podman build --layers=false -t centos7-cross-toolchain:local -f Dockerfile.offline .`
3. 環境変数 `VSCODE_COMMIT`（クライアント VS Code のコミットID。`code --version` の2行目）を設定して VS Code を起動し、`.devcontainer/offline/devcontainer.json` のコンテナで開く（「Reopen in Container」で構成を選択）。

VS Code Server のコミットIDは、クライアントの VS Code と一致している必要があります。拡張機能の `.vsix` が不要な場合も `offline-assets/vsix/` ディレクトリは必要です。

## 参考

- crosstool-NG: https://crosstool-ng.github.io/docs/configuration/
- GCC `--sysroot`: https://gcc.gnu.org/onlinedocs/gcc/Directory-Options.html
- podman-build: https://docs.podman.io/en/latest/markdown/podman-build.1.html
