# uv

## uv とは
Python の **バージョン管理・ライブラリ管理・実行** をまとめて行うツール。

| uv | Spring（Java）で言うと |
|---|---|
| uv そのもの | Maven / Gradle |
| `pyproject.toml` | `pom.xml` / `build.gradle` |
| `uv.lock` | Gradle の lockfile |
| `uv python install` | SDKMAN で JDK を入れる |
| `.venv/` | `~/.m2` の中身（プロジェクト専用版） |
| `uv run main.py` | `mvn spring-boot:run` |

## インストール場所
uv 本体と Python はパソコンに 1 つ（全プロジェクトで共有）、プロジェクト固有のものだけ `backend/` に置く。

| もの | 置き場所 | 単位 |
|---|---|---|
| uv 本体 | `~/.local/bin/uv` | パソコンに 1 つ |
| `uv python install` で入れた Python | `~/.local/share/uv/python/` | パソコンに 1 つ（複数バージョン可） |
| ライブラリのキャッシュ | `~/.cache/uv/` | パソコンに 1 つ |
| `pyproject.toml` / `uv.lock` / `.venv/` | `playlog/backend/` | プロジェクトごと |

- OS に入っている Python（3.10）には触れない
- uv のインストールはどのフォルダで実行してもよい。`uv init` だけは作りたい場所の親フォルダで実行する

## このプロジェクトでやったこと
```bash
# 1. uv をインストール（sudo 不要）
curl -LsSf https://astral.sh/uv/install.sh | sh
source $HOME/.local/bin/env      # 今のターミナルで uv を使えるようにする
uv --version                     # → uv 0.13.12

# 2. プロジェクト用の Python を入れる
uv python install 3.13

# 3. backend の土台を作る（リポジトリ直下で実行）
cd ~/practice/playlog
uv init --app --no-package --python 3.13 backend
cd backend
uv run main.py                   # → Hello from backend!
```

## 作られるファイル
| ファイル | 役割 | Git |
|---|---|---|
| `pyproject.toml` | プロジェクト名・Python のバージョン・使うライブラリ | コミットする |
| `uv.lock` | ライブラリの正確なバージョンを固定（自動生成、手で編集しない） | コミットする |
| `.python-version` | このフォルダで使う Python のバージョン | コミットする |
| `main.py` | お試し用のコード | コミットする |
| `README.md` | 説明（空） | コミットする |
| `.venv/` | ライブラリの実体（`uv run` / `uv sync` で自動作成） | **コミットしない** |

## よく使うコマンド
| コマンド | 意味 |
|---|---|
| `uv add fastapi` | ライブラリを追加（`pyproject.toml` と `uv.lock` を更新し `.venv` に入れる） |
| `uv add --dev pytest ruff` | 開発時だけ使うライブラリを追加（本番には入れない。Maven の `test` スコープに近い） |
| `uv remove fastapi` | ライブラリを削除 |
| `uv sync` | `uv.lock` のとおりに `.venv` を作り直す（clone 直後や他の環境で使う） |
| `uv run <コマンド>` | `.venv` を最新にしてから実行（例: `uv run pytest`） |
| `uv lock` | `uv.lock` だけを更新 |
| `uv python pin 3.13` | `.python-version` を書き換える |

## ハマったこと
### `uv init --app` で `main.py` が作られない
- 症状: `src/backend/__init__.py` ができ、`uv run main.py` が `Failed to spawn: main.py` で失敗。`pyproject.toml` に `[build-system]` と `[project.scripts]` が入る
- 原因: uv 0.13 では `--app` でも **標準でパッケージ型**（配布用の形）になる
  - `uv help init` に「Applications are packaged by default. Use `--no-package` to create an unpackaged application.」とある
- 対処: `backend/` を消して `--no-package` を付けて作り直す
- 教訓: ネットの記事や AI の説明は古いバージョンの前提のことがある。`uv help <コマンド>` で手元のバージョンの説明を確認する

### `.gitignore` が作られない
- 原因: すでに Git リポジトリの中で `uv init` すると、`.git` も `.gitignore` も作られない（リポジトリの外なら作られる）
- 対処: リポジトリ直下に `.gitignore` を作り、`.venv/` などを書く

## .gitignore に `.venv/` を入れる理由
- `uv.lock` があれば `uv sync` 1 回で再現できる
- 中身が OS・パソコン依存で、EC2 や GitHub Actions ではそのまま使えない
- サイズが大きい（FastAPI などを入れると数十 MB 以上）
- Spring で `target/` や `~/.m2` をコミットしないのと同じ

## ローカル・CI・EC2 で環境をそろえるには
必ずしもコンテナは必要ない。**何をそろえたいか**で手段が決まる。

| 層 | 例 | uv だけでそろうか | 手段 |
|---|---|---|---|
| Python のバージョン | 3.13 | そろう | `.python-version` |
| Python のライブラリ | FastAPI、SQLAlchemy | そろう | `uv.lock` + `uv sync` |
| OS・システムのライブラリ | Ubuntu のバージョン、libpq など | そろわない | コンテナ |
| ミドルウェア | PostgreSQL、nginx | そろわない | コンテナ |

- Spring で言うと、`pom.xml` でライブラリを固定して JDK のバージョンも合わせた状態が「uv だけ」。jar・JDK・OS をまとめて Docker イメージにしたものが「コンテナ」

このプロジェクトでの使い分け（`docs/plan.md` の流れ）:

| 環境 | アプリ（FastAPI） | PostgreSQL |
|---|---|---|
| ローカル開発 | uv で直接実行（Step 0〜5） | コンテナ（Step 0 から） |
| CI | uv で直接実行（`astral-sh/setup-uv` アクション） | サービスコンテナ |
| EC2 本番 | コンテナ（Step 6〜7） | コンテナ |

- **DB は最初からコンテナ**: 手元に直接入れるとバージョンがずれやすい。イメージのタグを指定すれば全環境で同じになる
- **アプリは開発中は uv で直接**: 書き換えてすぐ動かせて、デバッグしやすい。純粋な Python ライブラリなら `uv.lock` でほぼ同じ動きになる
- **本番はコンテナ**: EC2 に Python や uv を直接入れなくてよい。ローカルで確認したイメージをそのまま動かせる
- 発展: CI で Docker イメージをビルドしてその中でテストし、合格した同じイメージを EC2 で動かすと「テストしたもの = 本番で動くもの」になる（Step 9 の ECR + GitHub Actions）
