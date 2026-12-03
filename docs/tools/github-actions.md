# GitHub Actions

## GitHub Actions とは
GitHub 上で、push や PR をきっかけに処理（テスト・静的解析・デプロイなど）を自動実行する仕組み（CI）。
- Spring の現場で言うと Jenkins のジョブを GitHub に内蔵したもの
- 設定は `.github/workflows/*.yml` に書き、Git で管理する

## ワークフローの構造
```
ワークフロー（.yml 1 ファイル）
  └ on: いつ動くか（トリガー）
  └ jobs: 何をするか
      └ ジョブ（1 台の使い捨て仮想マシンで動く）
          └ steps: 上から順に実行するコマンド
```

| 用語 | 意味 |
|---|---|
| `on` | トリガー。`pull_request`（PR の作成・更新時）、`push`（push 時）など |
| `runs-on` | 実行するマシン。`ubuntu-latest` は GitHub が用意する Ubuntu |
| `uses` | 他の人が作った部品（アクション）を使う。例: `actions/checkout`（リポジトリを取得） |
| `run` | シェルコマンドを実行 |
| `permissions` | ワークフローに与える権限。最小限（`contents: read`）にする |

## このプロジェクトのワークフロー
`.github/workflows/backend-ci.yml`: PR と main への push で、backend の静的解析を実行する。

| ステップ | 内容 |
|---|---|
| `actions/checkout@v7` | リポジトリのコードを取得 |
| `astral-sh/setup-uv@v10.3.3` | uv をインストール（`enable-cache` でライブラリをキャッシュし 2 回目以降を速くする） |
| `uv sync --locked` | `uv.lock` のとおりにライブラリを入れる。`--locked` は lock が古ければ失敗させる |
| `uv run ruff check` | Lint（[ruff](ruff.md)） |
| `uv run ruff format --check` | 整形チェック（[ruff](ruff.md)） |
| `uv run mypy .` | 型チェック（[mypy](mypy.md)） |

- どれか 1 つでも失敗（終了コードが 0 以外）すると、ジョブが失敗になる
- 結果は PR の下の「Checks」欄と、リポジトリの Actions タブで見られる

### paths フィルタを付けない理由
`on.pull_request.paths: ['backend/**']` のようにすると、backend を変更した PR だけで動くようにできる。
ただし、このチェックを**必須**にしていると、backend を触らない PR（docs だけの変更など）ではチェックが実行されず「待機中」のままになり、マージできなくなる。
そのため今は付けていない（静的解析は数十秒で終わるので毎回動かしても困らない）。

## 必須チェック（マージ条件にする）
ルールセット `merge-rule` に「Require status checks to pass」を追加し、ジョブ名 `lint` を指定した。
- これで `lint` が成功しないと main にマージできない
- 指定するのは**ジョブ名**。ジョブ名を変えたらルールセット側も変える必要がある
- 一度もワークフローが動いていないと GitHub がチェック名を知らないので、先に PR で 1 回動かしてから設定した
- 「Require branches to be up to date」は 1 人開発なので無効にしている（有効だと main が進むたびに PR を更新して再実行が必要）

## 今後
- Step 1 で pytest を追加したら、同じワークフローに `test` ジョブを足して必須チェックにも加える
- Step 9: Docker イメージのビルド・ECR への push・デプロイの自動化

## ハマったこと
### `Unable to resolve action astral-sh/setup-uv@v10, unable to find version v10`
- 原因: アクションのバージョン指定は Git のタグ。`actions/checkout` には `v7` のような「メジャーバージョンのまとめタグ」があるが、`astral-sh/setup-uv` にはない（`v10.3.3` のような完全なタグだけ）
- 対処: `astral-sh/setup-uv@v10.3.3` のように完全なバージョンを指定
- 確認方法: `gh api repos/astral-sh/setup-uv/git/matching-refs/tags/v10 --jq '.[].ref'` で存在するタグを一覧できる
